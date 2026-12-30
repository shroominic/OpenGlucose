import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'health_chart_reader.dart';
import 'journal/journal_event.dart';

export 'health_chart_reader.dart';

enum HealthChartStatus {
  off,
  authorizing,
  authorizationTimeout,
  loading,
  ready,
  empty,
  unavailable,
  denied,
  failed,
  saveFailed,
}

/// Only explicit category opt-ins persist. Each successful foreground query
/// replaces one category in full, including when the store returns no rows.
class HealthChartController extends ChangeNotifier with WidgetsBindingObserver {
  HealthChartController({
    required SharedPreferences preferences,
    required bool readsAllowed,
    HealthChartReader? reader,
    DateTime Function()? clock,
  }) : _preferences = preferences,
       _allowsPersonalData = readsAllowed,
       _reader = reader ?? const NativeHealthChartReader(),
       _clock = clock ?? DateTime.now;

  final SharedPreferences _preferences;
  final bool _allowsPersonalData;
  final HealthChartReader _reader;
  final DateTime Function() _clock;
  final Map<HealthChartKind, _Category> _categories = {
    for (final kind in HealthChartKind.values) kind: _Category(kind),
  };
  bool _initialized = false;
  bool _disposed = false;
  bool _sample = false;
  bool _foreground = false;
  Timer? _timer;
  List<HealthChartEvent>? _events;
  Map<String, HealthChartEvent>? _byId;

  DataSource get source => _reader.source;
  bool get isSupported => _reader.isSupported;
  bool get readsAllowed => _allowsPersonalData && !_sample && !_disposed;
  bool get _active =>
      _initialized && readsAllowed && isSupported && _foreground;
  bool get busy => _categories.values.any((c) => c.changing || c.read != null);
  bool enabled(HealthChartKind kind) => _categories[kind]!.enabled;
  HealthChartStatus status(HealthChartKind kind) => _categories[kind]!.status;
  DateTime? lastSyncedAt(HealthChartKind kind) => _categories[kind]!.lastSync;
  List<HealthChartEvent> get events {
    if (!_active) return const [];
    return _events ??= List.unmodifiable(
      _categories.values.expand((c) => c.events),
    );
  }

  HealthChartEvent? eventById(String id) {
    if (!_active) return null;
    _byId ??= {for (final event in events) event.id: event};
    return _byId![id];
  }

  void _invalidateEvents() {
    _events = null;
    _byId = null;
  }

  // Send cancellation before the next read can start. A platform teardown
  // may already have detached the channel, so also invalidate late replies.
  Future<void> _cancel(HealthChartKind kind) async {
    try {
      await _reader.cancel(kind);
    } catch (_) {
      // The local generation guard still discards any late result.
    }
  }

  void _clear(_Category category) {
    if (category.read != null) unawaited(_cancel(category.kind));
    category.clear();
  }

  void _abandonAuthorization(_Category category) {
    // An ordinary pause may be the system sheet itself. Only an explicit
    // withdrawal, preview or teardown may cancel permission preflight.
    if (category.status != HealthChartStatus.authorizing) return;
    ++category.change;
    category.changing = false;
    category.status = HealthChartStatus.off;
    unawaited(_cancel(category.kind));
  }

  Future<bool> openSettings() async {
    if (!_active || source != DataSource.healthConnect) return false;
    try {
      return await _reader.openSettings();
    } catch (_) {
      return false;
    }
  }

  void initialize() {
    if (_initialized || _disposed || !_allowsPersonalData || !isSupported) {
      return;
    }
    _initialized = true;
    for (final category in _categories.values) {
      category.enabled = _preferences.get(category.key(source)) == true;
    }
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == AppLifecycleState.resumed;
    _updateActivity();
  }

  /// The sample dashboard can be pushed over the live app. Stop reading and
  /// discard protected context even when the underlying route stays mounted.
  void setSampleMode({required bool sample}) {
    if (_disposed || _sample == sample) return;
    _sample = sample;
    if (sample) {
      // A platform sheet can outlive the preview. Its reply must never
      // enable a category, even if the user has already left the preview.
      _categories.values.forEach(_abandonAuthorization);
    }
    _updateActivity();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_disposed || _foreground == active) return;
    _foreground = active;
    _updateActivity();
  }

  void _updateActivity() {
    _updateTimer();
    if (_active) {
      unawaited(refresh());
    } else {
      _invalidateEvents();
      _categories.values.forEach(_clear);
    }
    notifyListeners();
  }

  void _updateTimer() {
    if (_active && _categories.values.any((c) => c.enabled)) {
      _timer ??= Timer.periodic(
        const Duration(minutes: 5),
        (_) => unawaited(refresh()),
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> setEnabled(HealthChartKind kind, {required bool enabled}) =>
      setSelection({kind}, enabled: enabled);

  /// Share one permission sheet across the requested types. Each preference
  /// and its revocation still have an independent lifetime.
  Future<void> setSelection(
    Set<HealthChartKind> kinds, {
    required bool enabled,
  }) async {
    if (!_initialized || !readsAllowed || kinds.isEmpty) return;
    if (kinds.length > 1 && source != DataSource.appleHealth) return;
    if (enabled && (!_active || _categories.values.any((c) => c.changing))) {
      return;
    }
    final selected = kinds.where((kind) {
      final category = _categories[kind]!;
      if (enabled) return !category.enabled;
      return category.enabled ||
          category.changing ||
          category.status != HealthChartStatus.off;
    }).toSet();
    if (selected.isEmpty) return;
    // The native sheet gets 90 seconds. Bound a missing channel reply too.
    final authorization = enabled
        ? Future.sync(
            () => _reader.authorize(selected),
          ).timeout(const Duration(seconds: 95))
        : null;
    await Future.wait([
      for (final kind in selected) _applyChoice(kind, authorization),
    ]);
  }

  Future<void> _applyChoice(
    HealthChartKind kind,
    Future<bool>? authorization,
  ) async {
    final category = _categories[kind]!;
    final enabled = authorization != null;
    if (!enabled) _abandonAuthorization(category);
    final change = ++category.change;
    category.changing = true;
    if (!enabled) {
      // Revoke immediately, including while an authorization or read is pending.
      category.enabled = false;
      _clear(category);
      _invalidateEvents();
      category.status = HealthChartStatus.off;
      _updateTimer();
    } else {
      category.status = HealthChartStatus.authorizing;
    }
    notifyListeners();

    try {
      if (enabled) {
        final completed = await authorization;
        if (_disposed || category.change != change) return;
        if (!completed || _sample) {
          category.status = !completed && source == DataSource.healthConnect
              ? HealthChartStatus.denied
              : HealthChartStatus.failed;
          return;
        }
        category.status = HealthChartStatus.loading;
      }
      final saved = await _save(category, enabled);
      if (_disposed || category.change != change) return;
      if (!saved) {
        category.status = HealthChartStatus.saveFailed;
        return;
      }
      category.enabled = enabled;
      _updateTimer();
    } catch (error) {
      if (!_disposed && category.change == change) {
        if (error is TimeoutException) unawaited(_cancel(kind));
        category.status = switch (error) {
          TimeoutException() ||
          PlatformException(
            code: 'authorization_timeout',
          ) => HealthChartStatus.authorizationTimeout,
          _ => _failure(error),
        };
      }
    } finally {
      if (!_disposed && category.change == change) {
        category.changing = false;
        notifyListeners();
      }
    }
    // iOS may still be inactive while dismissing the permission sheet.
    // The lifecycle callback will query on resume in that case.
    if (enabled) await _refresh(category);
  }

  Future<bool> _save(_Category category, bool value) {
    // A revoke while an enable is saving must be the final write.
    final key = category.key(source);
    final operation = category.write.then((_) async {
      try {
        if (await _preferences.setBool(key, value)) return true;
      } catch (_) {
        // The plugin may have updated its in-memory cache before failing.
      }
      try {
        final removed = await _preferences.remove(key);
        return !value && removed;
      } catch (_) {
        return false;
      }
    });
    category.write = operation.then<void>((_) {});
    return operation;
  }

  Future<void> refresh() async {
    await Future.wait(_categories.values.map(_refresh));
  }

  Future<void> _refresh(_Category category) async {
    if (!_active || !category.enabled) return;
    final pending = category.read;
    if (pending != null) return pending;
    final generation = category.generation;
    category.status = HealthChartStatus.loading;
    final operation = Future<void>.microtask(() => _read(category, generation));
    category.read = operation;
    notifyListeners();
    await operation;
  }

  Future<void> _read(_Category category, int generation) async {
    if (!_active || category.generation != generation) return;
    try {
      final end = _clock().toUtc();
      final start = end.subtract(const Duration(hours: 24));
      final samples = await _reader
          .read(category.kind, start: start, end: end)
          .timeout(const Duration(seconds: 30));
      if (!_active || category.generation != generation) return;
      final next = _chartEvents(category, samples, start, end, source);
      if (!listEquals(next, category.events)) {
        category.events = next;
        _invalidateEvents();
      }
      category.lastSync = end;
      category.status = category.events.isEmpty
          ? HealthChartStatus.empty
          : HealthChartStatus.ready;
    } catch (error) {
      if (!_active || category.generation != generation) return;
      if (error is TimeoutException) unawaited(_cancel(category.kind));
      category.events = const [];
      _invalidateEvents();
      category.lastSync = null;
      category.status = _failure(error);
    } finally {
      if (!_disposed && category.generation == generation) {
        category.read = null;
        notifyListeners();
      }
    }
  }

  HealthChartStatus _failure(Object error) => switch (error) {
    PlatformException(code: 'unavailable') => HealthChartStatus.unavailable,
    PlatformException(code: 'denied') when source == DataSource.healthConnect =>
      HealthChartStatus.denied,
    _ => HealthChartStatus.failed,
  };

  @override
  void dispose() {
    _disposed = true;
    _invalidateEvents();
    if (_initialized) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _categories.values.forEach(_abandonAuthorization);
    _categories.values.forEach(_clear);
    super.dispose();
  }
}

class _Category {
  _Category(this.kind);

  final HealthChartKind kind;
  String key(DataSource source) =>
      'openHealth.${source.name}Chart.v1.${kind.name}';
  bool enabled = false;
  bool changing = false;
  int change = 0;
  int generation = 0;
  HealthChartStatus status = HealthChartStatus.off;
  DateTime? lastSync;
  List<HealthChartEvent> events = const [];
  Future<void>? read;
  Future<void> write = Future.value();

  void clear() {
    ++generation;
    read = null;
    lastSync = null;
    events = const [];
    if (enabled) status = HealthChartStatus.off;
  }
}

/// Canonical ordering makes identity independent of native result order. Keep
/// multiplicity, including two identical amounts at the same meal.
int _compareSamples(HealthChartSample a, HealthChartSample b) {
  var order = a.start.compareTo(b.start);
  if (order != 0) return order;
  order = a.end.compareTo(b.end);
  if (order != 0) return order;
  order = (a.food ?? '').compareTo(b.food ?? '');
  if (order != 0) return order;
  order = (a.metric ?? '').compareTo(b.metric ?? '');
  if (order != 0) return order;
  return (a.value ?? 0).compareTo(b.value ?? 0);
}

typedef _EventKey = (DateTime, DateTime, String?);

// The native readers return asleep intervals without session identifiers.
// This groups short breaks for display only, not as measured sleep.
const _maxSleepBreak = Duration(minutes: 30);

/// Group sleep stages across brief interruptions. Identical
/// workout windows collapse, but distinct sessions can overlap or touch.
/// Quantity rows at the same time are displayed together, never summed.
List<HealthChartEvent> _chartEvents(
  _Category category,
  List<HealthChartSample> samples,
  DateTime windowStart,
  DateTime windowEnd,
  DataSource source,
) {
  final kind = category.kind;
  final ordered = samples.toList()..sort(_compareSamples);
  final grouped = <_EventKey, List<HealthChartSample>>{};
  _EventKey? lastSleep;
  for (final sample in ordered) {
    sample.validate(kind, windowStart, windowEnd);
    final start = sample.start.toUtc();
    final end = sample.end.toUtc();
    final key = (start, end, sample.food);
    if (kind.hasQuantity) {
      (grouped[key] ??= []).add(sample);
    } else if (kind == HealthChartKind.sleep) {
      final List<HealthChartSample> intervals;
      var intervalStart = start;
      if (lastSleep != null &&
          start.difference(lastSleep.$2) <= _maxSleepBreak) {
        final (sessionStart, previousEnd, _) = lastSleep;
        if (!end.isAfter(previousEnd)) continue;
        // Keep real gaps for duration and export, even within one chart band.
        intervals = grouped.remove(lastSleep)!;
        if (!start.isAfter(previousEnd)) {
          intervalStart = intervals.removeLast().start;
        }
        lastSleep = (sessionStart, end, null);
      } else {
        lastSleep = key;
        intervals = [];
      }
      intervals.add(HealthChartSample(start: intervalStart, end: end));
      grouped[lastSleep] = intervals;
    } else {
      grouped[key] = const [];
    }
  }

  // Never derive an ID from personal data. A correction or deletion retires
  // the previous opaque ID so an open detail view cannot show a stale sample.
  final previous = {
    for (final event in category.events)
      (event.timestamp, event.end, event.food): event,
  };
  return grouped.entries
      .map((entry) {
        final (start, end, food) = entry.key;
        final isSleep = kind == HealthChartKind.sleep;
        final displayed = previous[entry.key];
        if (displayed != null &&
            displayed.source == source &&
            listEquals(
              isSleep ? displayed.sleepIntervals : displayed.samples,
              entry.value,
            )) {
          return displayed;
        }
        final period = switch (kind) {
          HealthChartKind.sleep => JournalKind.sleep.create(
            start: start,
            end: end,
          ),
          HealthChartKind.workout => JournalKind.exercise.create(
            start: start,
            end: end,
          ),
          _ => null,
        };
        return HealthChartEvent(
          id: period?.id ?? newJournalEventId(),
          timestamp: start,
          end: end,
          kind: kind,
          food: food,
          sleepIntervals: isSleep ? entry.value : const [],
          samples: isSleep ? const [] : entry.value,
          type:
              period?.type ??
              (kind == HealthChartKind.nutrition
                  ? HealthEventType.meal
                  : HealthEventType.custom),
          tags: period?.tags ?? const [],
          payload: period?.payload,
          source: source,
        );
      })
      .toList(growable: false);
}
