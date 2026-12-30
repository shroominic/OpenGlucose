import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'health_state_store.dart';

part 'health_connect_export.dart';

/// Outcome of a manual glucose export so the UI can surface a clear
/// success / failure / skipped state without throwing.
enum HealthExportStatus {
  ok,
  partial,
  notSupported,
  notAuthorized,
  noData,
  failed,
}

class HealthExportResult {
  const HealthExportResult({
    required this.status,
    this.written = 0,
    this.message,
    this.latestReadingAt,
    this.permissionRevoked = false,
  });

  final HealthExportStatus status;
  final int written;
  final String? message;

  /// True if a later batch was denied after an earlier batch succeeded.
  final bool permissionRevoked;

  /// Recorded time through which every pending reading was written.
  ///
  /// This is deliberately a contiguous watermark rather than the newest
  /// successful sample. On a partial write it never advances past a failed
  /// timestamp, so the next sync cannot skip data.
  final DateTime? latestReadingAt;

  bool get isSuccess => status == HealthExportStatus.ok;
}

/// Contract for the platform-specific glucose exporter, so the controller can
/// be unit-tested independently of HealthKit and Health Connect.
abstract class GlucoseExporter {
  bool get isSupported;
  Future<bool> requestAuthorization();
  Future<HealthExportResult> export(
    List<CgmReading> readings, {
    DateTime? since,
  });
}

typedef _ExportBatch = ({
  List<CgmReading> pending,
  Set<int> provisionalUs,
  List<({int us, int? minute})> timeline,
  DateTime? since,
});

// Use the same precision for pending rows, deferred slots and provider IDs.
int _exportTimeUs(DateTime at, {required bool healthConnect}) => healthConnect
    ? at.millisecondsSinceEpoch * 1000
    : at.microsecondsSinceEpoch;

// Only confirmed sensor glucose can be written. Keep the original mg/dL
// value, independent of the display unit and local calibration settings.
_ExportBatch _prepareExport(
  List<CgmReading> readings, {
  required DateTime now,
  required DateTime? since,
  Set<int> deferredUs = const {},
  bool healthConnect = false,
  bool trackGaps = false,
}) {
  final pending = <CgmReading>[];
  final provisionalUs = <int>{};
  final timeline = <({int us, int? minute})>[];
  final sinceUs = since == null
      ? null
      : _exportTimeUs(since, healthConnect: healthConnect);
  var retrying = false;
  for (final reading in readings) {
    final at = reading.recordedAt;
    if (at == null ||
        at.millisecondsSinceEpoch <= 0 ||
        at.isAfter(now) ||
        !reading.valueMgdl.isFinite ||
        reading.valueMgdl <= 0 ||
        (healthConnect && reading.valueMgdl > 900)) {
      continue;
    }
    final sensorGlucose = switch (reading.source) {
      CgmRecordSource.vendor ||
      CgmRecordSource.standard ||
      CgmRecordSource.broadcast => true,
      CgmRecordSource.raw || CgmRecordSource.calibration => false,
    };
    if (!sensorGlucose) continue;
    final timeUs = _exportTimeUs(at, healthConnect: healthConnect);
    // Only open gaps in newly covered time. A visible previous watermark
    // can anchor the first gap, but older snapshots cannot reopen old writes.
    if (trackGaps && (sinceUs == null || timeUs >= sinceUs)) {
      timeline.add((us: timeUs, minute: reading.sensorMinute));
    }
    final older = sinceUs != null && timeUs <= sinceUs;
    if (older && !deferredUs.contains(timeUs)) continue;
    if (reading.isDisplayProvisional) {
      provisionalUs.add(timeUs);
      continue;
    }
    if (older) retrying = true;
    pending.add(reading);
  }
  if (healthConnect) {
    // Health Connect identifies one sample per millisecond. Prefer the last
    // confirmed value at that instant, even when history arrives out of order.
    final unique = <int, CgmReading>{};
    for (final reading in pending) {
      final at = reading.recordedAt!;
      final previous = unique[at.millisecondsSinceEpoch];
      if (previous == null || !at.isBefore(previous.recordedAt!)) {
        unique[at.millisecondsSinceEpoch] = reading;
      }
    }
    pending
      ..clear()
      ..addAll(unique.values);
  }
  // An older confirmed sample is already explicitly allowlisted above.
  // Do not let the platform exporter filter it out a second time.
  return (
    pending: pending,
    provisionalUs: provisionalUs,
    timeline: timeline,
    since: retrying ? null : since,
  );
}

/// Exports the app's [CgmReading]s to Apple HealthKit as
/// `HKQuantityTypeIdentifierBloodGlucose` samples.
///
/// Wellness framing only: this writes blood-glucose quantity samples the user
/// has opted into; it makes no medical claims and performs no interpretation.
///
/// HealthKit is iOS-only. On every other platform the methods short-circuit so
/// the Android build is unaffected. The actual write is gated behind explicit
/// user opt-in by the caller (see [HealthExportController]).
class HealthKitExportService implements GlucoseExporter {
  HealthKitExportService({Health? health, bool Function()? supportCheck})
    : _health = health ?? Health(),
      _supportCheck = supportCheck ?? _isRunningOnIOS,
      _configured = false;

  final Health _health;
  final bool Function() _supportCheck;
  bool _configured;

  // The health plugin handles authorization. The iOS writer also sets
  // HealthKit sync metadata so a retry after a failed progress save is safe.
  static const _channel = MethodChannel('openglucose/healthkit_glucose');

  static const List<HealthDataType> _types = <HealthDataType>[
    HealthDataType.BLOOD_GLUCOSE,
  ];

  static const List<HealthDataAccess> _access = <HealthDataAccess>[
    HealthDataAccess.WRITE,
  ];

  @override
  bool get isSupported => _supportCheck();

  static bool _isRunningOnIOS() => !kIsWeb && Platform.isIOS;

  Future<void> _ensureConfigured() async {
    if (_configured || !isSupported) {
      return;
    }
    await _health.configure();
    _configured = true;
  }

  /// Triggers the HealthKit authorization sheet (idempotent — Apple only shows
  /// it once per type) and returns whether write access is granted.
  @override
  Future<bool> requestAuthorization() async {
    if (!isSupported) {
      return false;
    }
    if (await hasAuthorization()) return true;
    // iOS reports completion of the sheet even if sharing was declined.
    final completed = await _health.requestAuthorization(
      _types,
      permissions: _access,
    );
    return completed && await hasAuthorization();
  }

  Future<bool> hasAuthorization() async {
    if (!isSupported) {
      return false;
    }
    await _ensureConfigured();
    return (await _health.hasPermissions(_types, permissions: _access)) ??
        false;
  }

  /// Writes confirmed glucose samples recorded after [since] through now.
  @override
  Future<HealthExportResult> export(
    List<CgmReading> readings, {
    DateTime? since,
  }) async {
    if (!isSupported) {
      return const HealthExportResult(status: HealthExportStatus.notSupported);
    }
    try {
      final pending = _prepareExport(
        readings,
        now: DateTime.now(),
        since: since,
      ).pending;
      // Only enabling export may open the permission sheet. A revoked
      // permission matters even when the local cursor is already current.
      if (!await hasAuthorization()) {
        return const HealthExportResult(
          status: HealthExportStatus.notAuthorized,
        );
      }
      if (pending.isEmpty) {
        return const HealthExportResult(status: HealthExportStatus.noData);
      }

      pending.sort(
        (left, right) => left.recordedAt!.compareTo(right.recordedAt!),
      );

      var written = 0;
      DateTime? contiguousWatermark;
      var index = 0;
      while (index < pending.length) {
        final timestamp = pending[index].recordedAt!;
        var groupEnd = index + 1;
        while (groupEnd < pending.length &&
            pending[groupEnd].recordedAt!.isAtSameMomentAs(timestamp)) {
          groupEnd += 1;
        }

        String? failureMessage;
        for (var groupIndex = index; groupIndex < groupEnd; groupIndex += 1) {
          final reading = pending[groupIndex];
          try {
            final ok = await _channel.invokeMethod<bool>('write', {
              'timeUs': timestamp.microsecondsSinceEpoch,
              'mgdl': reading.valueMgdl,
            });
            if (ok != true) {
              failureMessage = 'HealthKit rejected a glucose sample.';
              break;
            }
            written += 1;
          } on PlatformException catch (error) {
            if (error.code == 'denied') {
              return HealthExportResult(
                status: written == 0
                    ? HealthExportStatus.notAuthorized
                    : HealthExportStatus.partial,
                permissionRevoked: true,
                written: written,
                latestReadingAt: contiguousWatermark,
              );
            }
            failureMessage = 'Apple Health could not save a glucose sample.';
            break;
          } catch (error) {
            debugPrint('HealthKit export failed (${error.runtimeType}).');
            failureMessage = 'Apple Health could not save a glucose sample.';
            break;
          }
        }

        if (failureMessage != null) {
          return HealthExportResult(
            status: written == 0
                ? HealthExportStatus.failed
                : HealthExportStatus.partial,
            written: written,
            latestReadingAt: contiguousWatermark,
            message: failureMessage,
          );
        }

        // Only advance after every reading at this timestamp has succeeded.
        // The persisted cursor has timestamp precision, so advancing midway
        // through a same-time group would silently skip its failed members.
        contiguousWatermark = timestamp;
        index = groupEnd;
      }

      return HealthExportResult(
        status: HealthExportStatus.ok,
        written: written,
        latestReadingAt: contiguousWatermark,
      );
    } catch (error) {
      debugPrint('HealthKit export failed (${error.runtimeType}).');
      return const HealthExportResult(
        status: HealthExportStatus.failed,
        message: 'Apple Health export could not be completed.',
      );
    }
  }
}

/// Persists the user's provider-specific opt-in and last-sync state, and owns
/// the export flow so the UI stays thin.
class HealthExportController extends ChangeNotifier {
  HealthExportController({
    required SharedPreferences preferences,
    HealthStateStore? healthStateStore,
    GlucoseExporter? service,
    this.writesAllowed = true,
  }) : _preferences = preferences,
       _healthStateStore =
           healthStateStore ??
           (writesAllowed
               ? throw ArgumentError.notNull('healthStateStore')
               : PreferencesHealthStateStore(preferences)),
       _service =
           service ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
               ? const HealthConnectExportService()
               : HealthKitExportService());

  bool get usesHealthConnect => _service is HealthConnectExportService;
  String get _provider => usesHealthConnect ? 'Health Connect' : 'Apple Health';
  String get _unsupported => usesHealthConnect
      ? 'Health Connect is unavailable.'
      : 'Apple Health is only available on iOS.';
  String get _accessDenied => '$_provider access was not granted.';
  String get _prefix => usesHealthConnect
      ? 'openHealth.healthConnectExport'
      : 'openHealth.healthExport';
  String get _enabledKey => '$_prefix.enabled';
  String get _lastSyncedKey => '$_prefix.lastSyncedMs';
  String get _watermarkKey => '$_prefix.watermarkMs';
  String get _progressKey => '$_prefix.progress.v1';
  // More than 22 days at one missing or provisional sample per minute.
  // Keep storage bounded even if no historical readings are confirmed.
  static const _maxDeferred = 32768;

  final SharedPreferences _preferences;
  final HealthStateStore _healthStateStore;
  final GlucoseExporter _service;

  /// Immutable environment gate for builds or drivers that must never write.
  ///
  /// Consent remains a separate, user-controlled gate. Both this flag and the
  /// user's opt-in must be true before authorization or export can occur.
  final bool writesAllowed;

  bool _enabled = false;
  bool _busy = false;
  // Wall-clock time of the last durably recorded sync (shown in the UI).
  DateTime? _lastSyncedAt;
  // Recorded time of the newest reading already written (incremental cursor).
  DateTime? _watermark;
  Set<int> _deferredUs = const {};
  bool _progressUnavailable = false;
  String? _statusMessage;

  bool get isSupported => _service.isSupported;
  bool get enabled => _enabled;
  bool get busy => _busy;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get statusMessage => _statusMessage;

  _ExportBatch _batch(
    List<CgmReading> readings,
    DateTime now, {
    bool trackGaps = false,
  }) => _prepareExport(
    readings,
    now: now,
    since: _watermark,
    deferredUs: _enabled ? _deferredUs : const {},
    healthConnect: usesHealthConnect,
    trackGaps: trackGaps,
  );

  int pendingCount(List<CgmReading> readings) =>
      _batch(readings, DateTime.now()).pending.length;

  void initialize() {
    _enabled = writesAllowed && (_preferences.getBool(_enabledKey) ?? false);
    if (!writesAllowed) {
      return;
    }
    try {
      _lastSyncedAt = _readRestrictedTimestamp(_lastSyncedKey);
      if (!usesHealthConnect) {
        _watermark = _readRestrictedTimestamp(_watermarkKey);
      }
      _restoreProgress();
    } catch (_) {
      // Preserve unreadable state. Guessing progress could replay the entire
      // history. Keep the rest of the app usable with export disabled.
      _enabled = false;
      _progressUnavailable = true;
      _statusMessage = 'Export failed.';
    }
  }

  void _restoreProgress() {
    final encoded = _healthStateStore.getString(_progressKey);
    if (encoded == null) return;
    const invalid = FormatException('Restricted export progress is invalid.');
    if (encoded.length > 64 + _maxDeferred * 20) throw invalid;
    final value = jsonDecode(encoded);
    if (value is! Map<String, dynamic>) throw invalid;
    final us = value['watermarkUs'];
    final deferred = value['deferredUs'];
    if (us is! int ||
        us <= 0 ||
        deferred is! List ||
        deferred.length > _maxDeferred) {
      throw invalid;
    }
    final saved = DateTime.fromMicrosecondsSinceEpoch(us, isUtc: true);
    final times = <int>{};
    for (final time in deferred) {
      if (time is! int || time <= 0 || time >= us) throw invalid;
      times.add(time);
    }
    // A previous build may have advanced the legacy millisecond cursor.
    if (_watermark == null || saved.isAfter(_watermark!)) _watermark = saved;
    _deferredUs = times;
  }

  /// Toggles the opt-in. Enabling triggers the provider's auth sheet. If
  /// the user declines, the toggle stays off.
  Future<void> setEnabled({required bool enabled}) async {
    if (_busy || _progressUnavailable) {
      return;
    }
    if (!writesAllowed) {
      _enabled = false;
      _statusMessage = '$_provider export is unavailable in this mode.';
      notifyListeners();
      return;
    }
    if (enabled && !_service.isSupported) {
      _statusMessage = _unsupported;
      notifyListeners();
      return;
    }

    _busy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final granted = enabled && await _service.requestAuthorization();
      await _saveOptIn(granted);
      if (enabled && !granted) {
        _statusMessage = _accessDenied;
      }
    } catch (_) {
      _enabled = false;
      _statusMessage = 'Export failed.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _saveOptIn(bool granted) async {
    if (granted && !_enabled && _deferredUs.isNotEmpty) {
      // A crash after opting out may have interrupted the cleanup. Finish
      // it before saving any new consent, so old retries cannot reappear.
      await _commitProgress(_watermark!, const []);
    }
    _enabled = false;
    if (!await _preferences.setBool(_enabledKey, granted)) {
      throw StateError('Unable to save export preference.');
    }
    if (!granted && _deferredUs.isNotEmpty) {
      await _commitProgress(_watermark!, const []);
    }
    _enabled = granted;
  }

  /// Writes new readings and confirmations of deferred timestamps.
  /// The provider can receive the same sample again if the app stops before
  /// progress commits. Each native writer supplies a stable retry identity.
  Future<HealthExportResult> syncNow(List<CgmReading> readings) async {
    if (_busy) {
      return const HealthExportResult(status: HealthExportStatus.failed);
    }
    if (!writesAllowed) {
      _statusMessage = '$_provider export is unavailable in this mode.';
      notifyListeners();
      return HealthExportResult(
        status: HealthExportStatus.notAuthorized,
        message: '$_provider writes are disabled for this mode.',
      );
    }
    if (!_service.isSupported) {
      _statusMessage = _unsupported;
      notifyListeners();
      return const HealthExportResult(status: HealthExportStatus.notSupported);
    }
    if (!_enabled) {
      _statusMessage = 'Turn on $_provider export before syncing.';
      notifyListeners();
      return HealthExportResult(
        status: HealthExportStatus.notAuthorized,
        message: '$_provider export is turned off.',
      );
    }

    _busy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final batch = _batch(readings, now, trackGaps: true);
      final result = await _service.export(batch.pending, since: batch.since);
      if ((result.status == HealthExportStatus.ok ||
              result.status == HealthExportStatus.partial) &&
          !_validProgress(result, batch.pending)) {
        _statusMessage = 'Export failed.';
        return const HealthExportResult(status: HealthExportStatus.failed);
      }
      switch (result.status) {
        case HealthExportStatus.ok:
          await _persistProgress(result.latestReadingAt, batch, now);
          _statusMessage = 'Synced ${result.written} reading(s).';
        case HealthExportStatus.partial:
          if (result.permissionRevoked) {
            try {
              await _persistProgress(result.latestReadingAt, batch, now);
            } finally {
              await _saveOptIn(false);
            }
            _statusMessage = _accessDenied;
            break;
          }
          await _persistProgress(result.latestReadingAt, batch, now);
          _statusMessage = result.message == null
              ? 'Synced ${result.written} reading(s), then export stopped.'
              : 'Synced ${result.written} reading(s), then export stopped: '
                    '${result.message}';
        case HealthExportStatus.noData:
          // Nothing new to write counts as an up-to-date sync.
          await _persistProgress(null, batch, now);
          _statusMessage = 'Already up to date.';
        case HealthExportStatus.notAuthorized:
          await _saveOptIn(false);
          _statusMessage = _accessDenied;
        case HealthExportStatus.notSupported:
          _statusMessage = _unsupported;
        case HealthExportStatus.failed:
          _statusMessage = result.message ?? 'Export failed.';
      }
      return result;
    } catch (_) {
      _statusMessage = 'Export failed.';
      return const HealthExportResult(status: HealthExportStatus.failed);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // A cursor must name an eligible timestamp and include every sample
  // through that timestamp. A partial write can stop inside the first group.
  bool _validProgress(HealthExportResult result, List<CgmReading> pending) {
    if (result.written <= 0 || result.written > pending.length) return false;
    final cursor = result.latestReadingAt;
    if (cursor == null) return result.status == HealthExportStatus.partial;
    var found = false;
    var throughCursor = 0;
    for (final reading in pending) {
      final at = reading.recordedAt!;
      if (at.isAtSameMomentAs(cursor)) found = true;
      if (!at.isAfter(cursor)) throughCursor += 1;
    }
    return found &&
        throughCursor <= result.written &&
        (result.status == HealthExportStatus.partial ||
            throughCursor == pending.length);
  }

  Future<void> _persistProgress(
    DateTime? through,
    _ExportBatch batch,
    DateTime now,
  ) async {
    if (through != null) {
      final previous = _watermark;
      final cursor = previous != null && previous.isAfter(through)
          ? previous
          : through;
      final cursorUs = _exportTimeUs(cursor, healthConnect: usesHealthConnect);
      final deferred = <int>{
        ..._deferredUs,
        for (final us in batch.provisionalUs)
          if (us < cursorUs) us,
      };
      // Only complete timestamp groups can resolve a deferred slot. Keep
      // any remaining slots even when absent from this batch of history.
      for (final reading in batch.pending) {
        final at = reading.recordedAt!;
        if (!at.isAfter(through)) {
          deferred.remove(_exportTimeUs(at, healthConnect: usesHealthConnect));
        }
      }
      _deferGaps(batch.timeline, cursorUs, deferred);
      final ordered = deferred.toList()..sort();
      if (ordered.length > _maxDeferred) {
        ordered.removeRange(0, ordered.length - _maxDeferred);
      }
      await _commitProgress(cursor, ordered);
      // Mirror for older builds only after the precise cursor and deferred
      // slots are durable together. A failed mirror cannot lose a retry.
      if (!usesHealthConnect) {
        await _healthStateStore.setString(
          _watermarkKey,
          cursor.millisecondsSinceEpoch.toString(),
        );
      }
    }
    await _healthStateStore.setString(
      _lastSyncedKey,
      now.millisecondsSinceEpoch.toString(),
    );
    _lastSyncedAt = now;
  }

  // A live sample can arrive before the intervening history page. Remember
  // only whole-minute slots bounded by visible samples in this sync. Each
  // retry still requires a real, confirmed reading at the exact timestamp.
  void _deferGaps(
    List<({int us, int? minute})> timeline,
    int cursorUs,
    Set<int> deferred,
  ) {
    const step = Duration.microsecondsPerMinute;
    var remaining = _maxDeferred;
    timeline.sort((a, b) => b.us.compareTo(a.us));
    for (var i = 1; i < timeline.length; i++) {
      final end = timeline[i - 1];
      final start = timeline[i];
      final span = end.us - start.us;
      if (end.us > cursorUs || span <= step || span % step != 0) continue;
      // A reset or clock shift is not evidence of an intervening sample.
      if (start.minute != null &&
          end.minute != null &&
          end.minute! - start.minute! != span ~/ step) {
        continue;
      }
      for (var us = end.us - step; us > start.us; us -= step) {
        // Bound expansion even for corrupt dates. The caller keeps the
        // newest slots across all batches so a full list can still roll.
        if (remaining-- == 0) return;
        deferred.add(us);
      }
    }
  }

  Future<void> _commitProgress(DateTime cursor, List<int> deferred) async {
    await _healthStateStore.setString(
      _progressKey,
      jsonEncode({
        'watermarkUs': _exportTimeUs(cursor, healthConnect: usesHealthConnect),
        'deferredUs': deferred,
      }),
    );
    _watermark = cursor;
    _deferredUs = deferred.toSet();
  }

  DateTime? _readRestrictedTimestamp(String key) {
    final encoded = _healthStateStore.getString(key);
    if (encoded == null) {
      return null;
    }
    final milliseconds = int.tryParse(encoded);
    if (milliseconds == null || milliseconds < 0) {
      throw const FormatException('Restricted export timestamp is invalid.');
    }
    return DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }
}
