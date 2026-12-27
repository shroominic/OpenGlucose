import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';

import 'journal_event.dart';
import 'experiment_store.dart';
import 'journal_store_stub.dart'
    if (dart.library.io) '../persistence/health_store.dart';

/// The sample route and the real journal never share state or persistence.
class JournalController extends ChangeNotifier {
  JournalController({Future<HealthRepository> Function()? open})
    : _open = open ?? _openJournal;

  JournalController.sample({DateTime? now, List<HealthEvent>? events})
    : _open = null {
    if (events != null) {
      _events = List.unmodifiable(events);
      return;
    }
    final anchor = (now ?? DateTime.now()).toUtc();
    _events = List.unmodifiable([
      JournalKind.exercise.create(
        start: anchor.subtract(const Duration(minutes: 47)),
        end: anchor.subtract(const Duration(minutes: 22)),
      ),
      JournalKind.meal.create(
        start: anchor.subtract(const Duration(minutes: 130)),
      ),
      JournalKind.sleep.create(
        start: anchor.subtract(const Duration(hours: 10)),
        end: anchor.subtract(const Duration(minutes: 159)),
      ),
    ]);
  }

  // A different file avoids sharing sqflite's single-instance handle or
  // journal content with the optional AI provider's insight repository.
  static Future<HealthRepository> _openJournal() =>
      openHealthRepository(fileName: 'openhealth_journal.db');

  final Future<HealthRepository> Function()? _open;
  HealthRepository? _store;
  List<HealthEvent> _events = const [];
  bool _busy = false;
  bool _disposed = false;
  bool _loadFailed = false;

  List<HealthEvent> get events => _events;
  bool get isSample => _open == null || kIsWeb;
  bool get busy => _busy;
  bool get ready =>
      !_disposed && !_loadFailed && (_open == null || _store != null);
  bool get loadFailed => _loadFailed;

  Future<void> load() async {
    final open = _open;
    if (open == null || _busy || _disposed) return;
    _busy = true;
    _loadFailed = false;
    notifyListeners();
    try {
      _store ??= await open();
      if (_disposed) return;
      _events = List.unmodifiable((await _store!.queryEvents()).reversed);
    } catch (_) {
      // Never expose database errors or retry on an unprotected store.
      _loadFailed = true;
    } finally {
      _finish();
    }
  }

  String? _sampleProgress;
  Future<bool> Function(String id)? beforeChange;
  bool reminderCancelFailed = false;

  Future<void> _prepareChange(String id) async {
    final prepare = beforeChange;
    reminderCancelFailed = prepare != null && !await prepare(id);
  }

  Future<String?> readExperiments() async {
    if (!ready) throw StateError('Journal unavailable');
    if (isSample) return _sampleProgress;
    return (_store! as ExperimentStore).readExperiments();
  }

  Future<bool> save(HealthEvent event) => _write(event, null);

  Future<bool> saveExperiment(String state, {HealthEvent? entry}) =>
      _write(entry, state);

  /// Publish changes to the chart only after the corresponding write commits.
  Future<bool> _write(HealthEvent? event, String? progress) async {
    if (!ready ||
        _busy ||
        (event != null && event.source != DataSource.manual)) {
      return false;
    }
    if (progress != null &&
        event != null &&
        (event.id.trim().isEmpty || _events.any((e) => e.id == event.id))) {
      return false;
    }
    _busy = true;
    notifyListeners();
    try {
      if (progress != null) {
        if (isSample) {
          _sampleProgress = progress;
        } else {
          await (_store! as ExperimentStore).writeExperiments(progress, event);
        }
      } else {
        if (_events.any((e) => e.id == event!.id)) {
          await _prepareChange(event!.id);
        }
        await _store?.upsertEvent(event!);
      }
      if (event == null) return true;
      _events = List.unmodifiable(
        <HealthEvent>[event, ..._events.where((e) => e.id != event.id)]
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp)),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      _finish();
    }
  }

  Future<bool> delete(HealthEvent event) async {
    if (!ready ||
        _busy ||
        event.source != DataSource.manual ||
        !_events.any((e) => e.id == event.id)) {
      return false;
    }
    _busy = true;
    notifyListeners();
    try {
      await _prepareChange(event.id);
      if (_store != null) await _store!.deleteEvent(event.id);
      _events = List.unmodifiable(_events.where((e) => e.id != event.id));
      return true;
    } catch (_) {
      return false;
    } finally {
      _finish();
    }
  }

  void _finish() {
    _busy = false;
    if (_disposed) {
      unawaited(_close());
    } else {
      notifyListeners();
    }
  }

  Future<void> _close() async {
    try {
      await _store?.close();
    } catch (_) {
      // A driver error can contain sensitive SQL values.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (!_busy) unawaited(_close());
    super.dispose();
  }
}
