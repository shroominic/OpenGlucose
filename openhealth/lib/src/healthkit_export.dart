import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'health_state_store.dart';

/// Outcome of an attempted Apple Health export so the UI can surface a clear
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
  });

  final HealthExportStatus status;
  final int written;
  final String? message;

  /// Recorded time through which every pending reading was written.
  ///
  /// This is deliberately a contiguous watermark rather than the newest
  /// successful sample. On a partial write it never advances past a failed
  /// timestamp, so the next sync cannot skip data.
  final DateTime? latestReadingAt;

  bool get isSuccess => status == HealthExportStatus.ok;
}

/// Contract for the platform-specific glucose exporter, so the controller can
/// be unit-tested with a fake (the real implementation is iOS/HealthKit-only).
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
  DateTime? since,
});

// Only confirmed sensor glucose can be written. Keep the original mg/dL
// value, independent of the display unit and local calibration settings.
_ExportBatch _prepareExport(
  List<CgmReading> readings, {
  required DateTime now,
  required DateTime? since,
  Set<int> deferredUs = const {},
}) {
  final pending = <CgmReading>[];
  final provisionalUs = <int>{};
  var retrying = false;
  for (final reading in readings) {
    final at = reading.recordedAt;
    if (at == null ||
        at.millisecondsSinceEpoch <= 0 ||
        at.isAfter(now) ||
        !reading.valueMgdl.isFinite ||
        reading.valueMgdl <= 0) {
      continue;
    }
    final sensorGlucose = switch (reading.source) {
      CgmRecordSource.vendor ||
      CgmRecordSource.standard ||
      CgmRecordSource.broadcast => true,
      CgmRecordSource.raw || CgmRecordSource.calibration => false,
    };
    if (!sensorGlucose) continue;
    final older = since != null && !at.isAfter(since);
    if (older && !deferredUs.contains(at.microsecondsSinceEpoch)) continue;
    if (reading.isDisplayProvisional) {
      provisionalUs.add(at.microsecondsSinceEpoch);
      continue;
    }
    if (older) retrying = true;
    pending.add(reading);
  }
  // An older confirmed sample is already explicitly allowlisted above.
  // Do not let the platform exporter filter it out a second time.
  return (
    pending: pending,
    provisionalUs: provisionalUs,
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
      if (pending.isEmpty) {
        return const HealthExportResult(status: HealthExportStatus.noData);
      }

      final authorized = await requestAuthorization();
      if (!authorized) {
        return const HealthExportResult(
          status: HealthExportStatus.notAuthorized,
        );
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
          final recordedAt = reading.recordedAt!.toLocal();
          try {
            // HealthKit blood glucose is stored in mg/dL; the app's canonical
            // value is already mg/dL so no conversion is needed here.
            final ok = await _health.writeHealthData(
              value: reading.valueMgdl,
              type: HealthDataType.BLOOD_GLUCOSE,
              startTime: recordedAt,
              endTime: recordedAt,
              unit: HealthDataUnit.MILLIGRAM_PER_DECILITER,
            );
            if (!ok) {
              failureMessage = 'HealthKit rejected a glucose sample.';
              break;
            }
            written += 1;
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

/// Persists the user's Apple Health export opt-in and last-sync state, and owns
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
       _service = service ?? HealthKitExportService();

  static const _enabledKey = 'openHealth.healthExport.enabled';
  static const _lastSyncedKey = 'openHealth.healthExport.lastSyncedMs';
  static const _watermarkKey = 'openHealth.healthExport.watermarkMs';
  static const _progressKey = 'openHealth.healthExport.progress.v1';
  // More than 22 days at one provisional sample per minute. Keep storage
  // bounded even when a sensor never confirms its historical readings.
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
  // Wall-clock time of the last sync attempt (shown in the UI).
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

  _ExportBatch _batch(List<CgmReading> readings, DateTime now) =>
      _prepareExport(
        readings,
        now: now,
        since: _watermark,
        deferredUs: _enabled ? _deferredUs : const {},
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
      _watermark = _readRestrictedTimestamp(_watermarkKey);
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

  /// Toggles the opt-in. Enabling on iOS triggers the HealthKit auth sheet; if
  /// the user declines, the toggle stays off.
  Future<void> setEnabled({required bool enabled}) async {
    if (_busy || _progressUnavailable) {
      return;
    }
    if (!writesAllowed) {
      _enabled = false;
      _statusMessage = 'Apple Health export is unavailable in this mode.';
      notifyListeners();
      return;
    }
    if (enabled && !_service.isSupported) {
      _statusMessage = 'Apple Health is only available on iOS.';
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
        _statusMessage = 'Apple Health access was not granted.';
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
  /// A process interruption after HealthKit
  /// accepts a sample but before the watermark commits can cause that sample
  /// to be written again on retry; the UI discloses this at-least-once edge.
  Future<HealthExportResult> syncNow(List<CgmReading> readings) async {
    if (_busy) {
      return const HealthExportResult(status: HealthExportStatus.failed);
    }
    if (!writesAllowed) {
      _statusMessage = 'Apple Health export is unavailable in this mode.';
      notifyListeners();
      return const HealthExportResult(
        status: HealthExportStatus.notAuthorized,
        message: 'Apple Health writes are disabled for this mode.',
      );
    }
    if (!_service.isSupported) {
      _statusMessage = 'Apple Health is only available on iOS.';
      notifyListeners();
      return const HealthExportResult(status: HealthExportStatus.notSupported);
    }
    if (!_enabled) {
      _statusMessage = 'Turn on Apple Health export before syncing.';
      notifyListeners();
      return const HealthExportResult(
        status: HealthExportStatus.notAuthorized,
        message: 'Apple Health export is turned off.',
      );
    }

    _busy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final batch = _batch(readings, now);
      final result = await _service.export(batch.pending, since: batch.since);
      if ((result.status == HealthExportStatus.ok ||
              result.status == HealthExportStatus.partial) &&
          !_validProgress(result, batch.pending)) {
        _statusMessage = 'Export failed.';
        return const HealthExportResult(status: HealthExportStatus.failed);
      }
      switch (result.status) {
        case HealthExportStatus.ok:
          _lastSyncedAt = now;
          await _persistProgress(result.latestReadingAt, batch);
          _statusMessage = 'Synced ${result.written} reading(s).';
        case HealthExportStatus.partial:
          _lastSyncedAt = now;
          await _persistProgress(result.latestReadingAt, batch);
          _statusMessage = result.message == null
              ? 'Synced ${result.written} reading(s), then export stopped.'
              : 'Synced ${result.written} reading(s), then export stopped: '
                    '${result.message}';
        case HealthExportStatus.noData:
          // Nothing new to write counts as an up-to-date sync.
          _lastSyncedAt = now;
          await _healthStateStore.setString(
            _lastSyncedKey,
            _lastSyncedAt!.millisecondsSinceEpoch.toString(),
          );
          _statusMessage = 'Already up to date.';
        case HealthExportStatus.notAuthorized:
          await _saveOptIn(false);
          _statusMessage = 'Apple Health access was not granted.';
        case HealthExportStatus.notSupported:
          _statusMessage = 'Apple Health is only available on iOS.';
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

  Future<void> _persistProgress(DateTime? through, _ExportBatch batch) async {
    if (through != null) {
      final previous = _watermark;
      final cursor = previous != null && previous.isAfter(through)
          ? previous
          : through;
      final deferred = <int>{
        ..._deferredUs,
        for (final us in batch.provisionalUs)
          if (us < cursor.microsecondsSinceEpoch) us,
      };
      // Only complete timestamp groups can resolve a deferred slot. Keep
      // any remaining slots even when absent from this batch of history.
      for (final reading in batch.pending) {
        final at = reading.recordedAt!;
        if (!at.isAfter(through)) deferred.remove(at.microsecondsSinceEpoch);
      }
      final ordered = deferred.toList()..sort();
      if (ordered.length > _maxDeferred) {
        ordered.removeRange(0, ordered.length - _maxDeferred);
      }
      await _commitProgress(cursor, ordered);
      // Mirror for older builds only after the precise cursor and deferred
      // slots are durable together. A failed mirror cannot lose a retry.
      await _healthStateStore.setString(
        _watermarkKey,
        cursor.millisecondsSinceEpoch.toString(),
      );
    }
    await _healthStateStore.setString(
      _lastSyncedKey,
      _lastSyncedAt!.millisecondsSinceEpoch.toString(),
    );
  }

  Future<void> _commitProgress(DateTime cursor, List<int> deferred) async {
    await _healthStateStore.setString(
      _progressKey,
      jsonEncode({
        'watermarkUs': cursor.microsecondsSinceEpoch,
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
