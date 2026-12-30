import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'android_live_update_bridge.dart';
import 'app_language_controller.dart';
import 'cgm_driver_registry.dart';
import 'demo_driver.dart';
import 'display_preferences.dart';
import 'display_preferences_store.dart';
import 'health_state_store.dart';
import 'ios_live_activity_bridge.dart';
import 'live_activity_payload.dart';
import 'macos_menu_bar.dart';
import 'mock_scenarios.dart';
import 'sensor_archive.dart';
import 'sensor_driver_policy.dart';
import 'sensor_history_migration.dart';
import 'sensor_label.dart';
import 'sensor_state.dart';
import 'session_presentation.dart';

export 'cgm_driver_registry.dart' show BetaCheckResult;

enum ScanSelection { unavailable, direct, ambiguous }

enum SensorRecognition { paired, connected, previous }

enum PackageMatchFailure {
  missing,
  unavailable,
  conflict,
  duplicate,
  unpairAccepted,
  unpairUnknown,
  unpairReview,
  scanFailed,
  expired,
}

final class PackageMatchResult {
  const PackageMatchResult._matched(DiscoveredSensor this.sensor)
    : failure = null;
  const PackageMatchResult.blocked(PackageMatchFailure this.failure)
    : sensor = null;

  final DiscoveredSensor? sensor;
  final PackageMatchFailure? failure;
}

typedef LiveActivityPrivacySetter =
    Future<void> Function({required bool enabled});

void _debugAppSessionTrace(String milestone) {
  assert(() {
    // Debug-only closed milestones. No device identifiers, sensor values,
    // or native descriptions are written to process output.
    debugPrint('OGBLE ui=$milestone');
    return true;
  }(), 'debug session trace');
}

class CgmAppController extends ChangeNotifier {
  CgmAppController({
    required SharedPreferences preferences,
    required CgmDriver driver,
    HealthStateStore? healthStateStore,
    Duration reconnectDelay = const Duration(seconds: 3),
    AppLanguage initialAppLanguage = AppLanguage.english,
    @visibleForTesting LiveActivityPrivacySetter? liveActivityPrivacySetter,
    @visibleForTesting Future<void> Function()? liveActivityPrivacyRefresh,
  }) : _preferences = preferences,
       _healthStateStore =
           healthStateStore ?? PreferencesHealthStateStore(preferences),
       _reconnectDelay = reconnectDelay,
       _appLanguage = initialAppLanguage,
       _liveActivityPrivacySetter = liveActivityPrivacySetter,
       _liveActivityPrivacyRefresh = liveActivityPrivacyRefresh,
       _driver = driver {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      _macosMenuBar = MacosMenuBar();
      addListener(_updateMacosMenuBar);
      _updateMacosMenuBar();
    }
  }

  static const _lastSensorKey = 'openHealth.lastSensor';
  static const _sensorArchiveKey = 'openHealth.sensorArchive';
  static const _bondTransferOutcomeUnknown = 'outcome-unknown';
  static const _bondTransferSensorAccepted = 'sensor-accepted';
  static const _scanTimeout = Duration(seconds: 6);
  static const _historyPersistDebounce = Duration(milliseconds: 900);
  static const _restoredConnectDelay = Duration(milliseconds: 700);
  static const _maxReconnectAttempts = 4;
  static const _menuBarRecoveryInterval = Duration(minutes: 5);
  static const _liveRefreshGrace = Duration(minutes: 1);
  static const _historyCatchUpThreshold = Duration(minutes: 5);
  static const _resumeOffsetMetadataKey = 'resumeOffset';
  static const _resumeCountMetadataKey = 'resumeCount';
  static const _resumeHistoryMetadataKey = 'resumeHistory';
  static const _faultBoundaryField = 'faultBoundaryV1';
  static const _resumeOriginKey = 'resumeOriginUtcMs';

  final SharedPreferences _preferences;
  final HealthStateStore _healthStateStore;
  final Duration _reconnectDelay;
  final CgmDriver _driver;
  MacosMenuBar? _macosMenuBar;
  final LiveActivityPrivacySetter? _liveActivityPrivacySetter;
  final Future<void> Function()? _liveActivityPrivacyRefresh;
  final _sensorsById = <(String, String), DiscoveredSensor>{};
  final List<CgmLogEntry> _logs = <CgmLogEntry>[];

  CgmSession? _session;
  int? _restoredThroughMinute;
  DateTime? _restoredThroughTime;
  StreamSubscription<CgmSessionSnapshot>? _snapshotSubscription;
  StreamSubscription<CgmLogEntry>? _logSubscription;
  Timer? _historyPersistTimer;
  Timer? _reconnectTimer;
  Timer? _stabilityTimer;
  int _reconnectAttempts = 0;
  bool _reconnectPaused = false;
  CgmSessionSnapshot? _snapshot;
  DiscoveredSensor? _selectedSensor;
  List<CgmReading> _persistedHistory = const <CgmReading>[];
  List<ArchivedSensorSession> _archivedSensors =
      const <ArchivedSensorSession>[];
  DisplayPreferences _displayPreferences = const DisplayPreferences();
  bool _sensitiveLiveActivityContentEnabled = false;
  AppLanguage _appLanguage;
  bool _liveActivityPrivacyUpdateInFlight = false;
  bool _scanning = false;
  bool _checkingBetaSensor = false;
  BleFailure? _scanFailure;
  bool _scanFailed = false;
  Completer<void>? _scanDone;
  bool _completedScan = false;
  int _scanGeneration = 0;
  int? _registryScan;
  bool _disposed = false;
  int _disconnectGeneration = 0;
  int _disconnectsInProgress = 0;
  bool _connectInProgress = false;
  bool _freshnessInFlight = false;
  bool _bondTransferInFlight = false;
  CgmBondTransferSession? _inspectedBondTransferSession;
  (String, String)? _inspectedBondTransferIdentity;
  CgmBondTransferPlan? _inspectedBondTransferPlan;
  bool _retiringExpiredSensor = false;
  bool _clearingActivationRequiredSensor = false;
  bool _allowSessionActivation = false;
  bool _selectionPersisted = false;
  Future<void>? _selectionPromotion;
  (String, String, String)? _backgroundIdentity;
  CgmSessionInfo? _verifiedInfo;
  String? _savedSessionDescription;
  String? _faultBoundary;

  SensorDriverPolicy? _policy(String driverId) {
    final driver = _driver;
    if (driver is CgmDriverRegistry) return driver.policyFor(driverId);
    if (driver.driverId != driverId) return null;
    return driverId == 'aidex' || driverId == 'demo-aidex'
        ? SensorDriverPolicy.aidex
        : const SensorDriverPolicy();
  }

  // Native background services currently understand only the AiDEX protocol.
  bool get supportsNativeLiveUpdates =>
      !isMockDriver &&
      (_selectedSensor?.driverId ?? 'aidex') == 'aidex' &&
      _policy('aidex') != null;
  String? _lastError;
  final Map<String, String> _persistenceErrors = <String, String>{};

  List<DiscoveredSensor> get sensors {
    final registry = _driver;
    final values = _sensorsById.values
        .where(
          (sensor) =>
              registry is! CgmDriverRegistry ||
              !registry.hasConflictingEvidence(sensor.deviceId),
        )
        .toList(growable: false);
    int strength(int value) => value >= 0 || value <= -127 ? -128 : value;
    int rank(DiscoveredSensor s) => unavailableNow(s)
        ? 2
        : recognition(s) == null
        ? 1
        : 0;
    values.sort((left, right) {
      final order = rank(left).compareTo(rank(right));
      return order != 0
          ? order
          : strength(right.rssi).compareTo(strength(left.rssi));
    });
    return values;
  }

  bool get scanning => _scanning;

  bool get hasCompletedScan => _completedScan;

  /// Changes whenever a new search or connection invalidates earlier results.
  int get scanGeneration => _scanGeneration;

  /// A package search must never displace a connection or another check.
  bool get canStartPackageScan =>
      !_disposed &&
      !_scanning &&
      !_checkingBetaSensor &&
      !_connectInProgress &&
      _session == null &&
      _selectedSensor == null &&
      _disconnectsInProgress == 0 &&
      !_bondTransferInFlight;

  bool get scanHasConflicts {
    final driver = _driver;
    return hasCompletedScan &&
        driver is CgmDriverRegistry &&
        driver.hasConflicts;
  }

  bool get checkingBetaSensor => _checkingBetaSensor;

  String? _serialFor(DiscoveredSensor sensor) =>
      _policy(sensor.driverId)?.labelIdentity?.call(sensor)?.serial;

  String? scanFamilyName(DiscoveredSensor sensor) =>
      _policy(sensor.driverId)?.labelIdentity?.call(sensor)?.family;

  String? scanSerial(DiscoveredSensor sensor) => _serialFor(sensor);

  bool unavailableNow(DiscoveredSensor sensor) {
    final registry = _driver;
    return registry is CgmDriverRegistry &&
        registry.isUnavailable(sensor.deviceId);
  }

  /// Positive local evidence only. A missing OS record says nothing about
  /// pairing on another phone. Never connect to a remembered address alone.
  SensorRecognition? recognition(DiscoveredSensor sensor) {
    final registry = _driver;
    if (!_completedScan ||
        registry is! CgmDriverRegistry ||
        registry.scanNumber != _registryScan ||
        !registry.scanIsRecent ||
        !identical(_sensorsById[(sensor.driverId, sensor.deviceId)], sensor) ||
        registry.hasConflicts ||
        _hasConflictingTransferIdentity(sensor) ||
        sensorHasInterruptedTransfer(sensor)) {
      return null;
    }
    if (registry.isPairedHere(sensor.deviceId)) return SensorRecognition.paired;
    if (registry.isConnectedHere(sensor.deviceId)) {
      return SensorRecognition.connected;
    }
    if (_serialFor(sensor) != null &&
        _archivedSensors.any(
          (past) =>
              past.driverId == sensor.driverId &&
              past.storageKey == sensor.storageKey &&
              past.deviceId == sensor.deviceId &&
              past.reason == SensorArchiveReason.disconnected,
        )) {
      return SensorRecognition.previous;
    }
    return null;
  }

  String? serialSuffix(DiscoveredSensor sensor) {
    final serial = _serialFor(sensor);
    return serial == null || serial.length <= 4
        ? null
        : serial.substring(serial.length - 4);
  }

  bool _canSelect(DiscoveredSensor sensor) {
    final registry = _driver;
    return canStartPackageScan &&
        _completedScan &&
        sensor.capabilities.supportsDirectBle &&
        _policy(sensor.driverId) != null &&
        identical(_sensorsById[(sensor.driverId, sensor.deviceId)], sensor) &&
        (registry is! CgmDriverRegistry ||
            (_registryScan == registry.scanNumber &&
                registry.permitsSession(sensor.deviceId)));
  }

  ScanSelection scanSelection(DiscoveredSensor sensor) {
    if (!_canSelect(sensor)) return ScanSelection.unavailable;
    if (unavailableNow(sensor) && !sensorHasInterruptedTransfer(sensor)) {
      return ScanSelection.unavailable;
    }
    final registry = _driver;
    // A discarded peripheral may have claimed another result's serial.
    // Only a clean scan can authorize a new live session.
    if ((registry is CgmDriverRegistry && registry.hasConflicts) ||
        _hasConflictingTransferIdentity(sensor)) {
      return ScanSelection.ambiguous;
    }
    if (_sensorsById.length == 1) return ScanSelection.direct;
    final suffix = serialSuffix(sensor);
    // A local pairing can identify a nameless live candidate after a
    // reinstall. Require an explicit tap and never activate on this path.
    if (suffix == null && _isOnlyLocalPeer(sensor)) return ScanSelection.direct;
    if (suffix != null &&
        recognition(sensor) != null &&
        !_sensorsById.values.any(
          (other) =>
              !identical(sensor, other) &&
              serialSuffix(other) == suffix &&
              recognition(other) != null,
        )) {
      // Require a unique local match even when two cards have the same
      // visible ending. A duplicated full identity is always ambiguous.
      final serial = _serialFor(sensor)!;
      if (registry is CgmDriverRegistry &&
          !registry.suffixSeenElsewhere(sensor.deviceId, serial)) {
        return ScanSelection.direct;
      }
    }
    if (suffix == null ||
        (registry is CgmDriverRegistry &&
            registry.suffixSeenElsewhere(sensor.deviceId, suffix)) ||
        _sensorsById.values.any(
          (other) =>
              !identical(other, sensor) &&
              other.metadata['serial']?.trim().toUpperCase().endsWith(suffix) ==
                  true,
        )) {
      return ScanSelection.ambiguous;
    }
    return ScanSelection.direct;
  }

  bool _isOnlyLocalPeer(DiscoveredSensor sensor) =>
      sensor.displayName == sensor.deviceId &&
      sensor.storageKey == sensor.deviceId &&
      sensor.metadata['serial'] == null &&
      (recognition(sensor) == SensorRecognition.paired ||
          recognition(sensor) == SensorRecognition.connected) &&
      !_sensorsById.values.any(
        (other) =>
            !identical(sensor, other) &&
            _canSelect(other) &&
            !unavailableNow(other) &&
            recognition(other) != null,
      );

  /// Only a complete, freshly scanned identity can disambiguate equal endings.
  /// Keep the label transient and return no sensor for a blocked selection.
  PackageMatchResult resolvePackage(SensorLabel label) {
    const blocked = PackageMatchResult.blocked;
    final registry = _driver;
    if (_scanFailed) return blocked(PackageMatchFailure.scanFailed);
    if (!_completedScan ||
        !canStartPackageScan ||
        (registry is CgmDriverRegistry &&
            (_registryScan != registry.scanNumber || !registry.scanIsRecent))) {
      return blocked(PackageMatchFailure.expired);
    }
    if (scanHasConflicts) return blocked(PackageMatchFailure.conflict);

    DiscoveredSensor? match;
    for (final sensor in _sensorsById.values) {
      final identity = _policy(sensor.driverId)?.labelIdentity?.call(sensor);
      if (identity == null ||
          !label.matches(identity.serial, identity.family)) {
        continue;
      }
      if (!_canSelect(sensor)) return blocked(PackageMatchFailure.expired);
      if (_hasConflictingTransferIdentity(sensor)) {
        return blocked(PackageMatchFailure.unpairReview);
      }
      if (sensorHasInterruptedTransfer(sensor)) {
        return blocked(
          canAcknowledgeInterruptedSensorTransfer(sensor)
              ? PackageMatchFailure.unpairAccepted
              : PackageMatchFailure.unpairUnknown,
        );
      }
      if (unavailableNow(sensor)) {
        return blocked(PackageMatchFailure.unavailable);
      }
      if (match != null ||
          (registry is CgmDriverRegistry &&
              registry.suffixSeenElsewhere(sensor.deviceId, identity.serial)) ||
          _sensorsById.values.any(
            (other) =>
                !identical(other, sensor) &&
                other.metadata['serial']?.trim().toUpperCase() ==
                    identity.serial,
          )) {
        return blocked(PackageMatchFailure.duplicate);
      }
      match = sensor;
    }
    if (match == null) return blocked(PackageMatchFailure.missing);
    return PackageMatchResult._matched(match);
  }

  DiscoveredSensor? matchPackage(SensorLabel label) =>
      resolvePackage(label).sensor;

  /// This guard is only for new selections. Saved reconnects already have
  /// a verified identity and must never select a nearby replacement.
  Future<bool> connectScannedSensor(
    DiscoveredSensor sensor, {
    SensorLabel? label,
  }) async {
    final registry = _driver;
    final allowed = label == null
        ? scanSelection(sensor) == ScanSelection.direct
        : identical(matchPackage(label), sensor);
    if (!allowed || (registry is CgmDriverRegistry && !registry.scanIsRecent)) {
      return false;
    }
    if (unavailableNow(sensor) || sensorHasInterruptedTransfer(sensor)) {
      return false;
    }
    final reconnectOnly =
        _serialFor(sensor) == null && _isOnlyLocalPeer(sensor);
    await connect(sensor, allowSessionActivation: !reconnectOnly);
    return true;
  }

  BetaSensorFamily? betaFamilyFor(DiscoveredSensor sensor) {
    final registry = _driver;
    return registry is CgmDriverRegistry
        ? registry.betaFamilyFor(sensor.driverId)
        : null;
  }

  /// A compatibility check never selects a sensor or starts a glucose session.
  Future<BetaCheckResult> checkBetaSensor(
    DiscoveredSensor sensor, {
    required Future<bool> Function() confirm,
  }) async {
    final registry = _driver;
    final generation = _disconnectGeneration;
    final key = (sensor.driverId, sensor.deviceId);
    bool available() =>
        !_disposed &&
        generation == _disconnectGeneration &&
        _selectedSensor == null &&
        _session == null &&
        !_connectInProgress &&
        _disconnectsInProgress == 0 &&
        !_bondTransferInFlight &&
        _scanFailure == null &&
        !unavailableNow(sensor) &&
        _sensorsById.containsKey(key);
    if (registry is! CgmDriverRegistry ||
        _checkingBetaSensor ||
        !identical(_sensorsById[key], sensor) ||
        !available()) {
      return BetaCheckResult.unavailable;
    }
    _checkingBetaSensor = true;
    notifyListeners();
    try {
      return await registry.checkBetaSensor(
        sensor,
        confirm: confirm,
        stillCurrent: available,
      );
    } finally {
      _checkingBetaSensor = false;
      if (!_disposed) notifyListeners();
    }
  }

  BleFailure? get scanFailure => _scanFailure;
  bool get scanFailed => _scanFailed;

  String? get scanFailureMessage => switch (_scanFailure) {
    final failure? => userMessageForBleFailure(
      failure,
      language: _appLanguage,
    ),
    null => null,
  };

  String? get lastError {
    final persistenceError = _persistenceErrors.values.join('. ');
    if (_lastError != null && persistenceError.isNotEmpty) {
      final separator = _appLanguage == AppLanguage.simplifiedChinese
          ? '。'
          : '. ';
      return '$_lastError$separator$persistenceError';
    }
    return _lastError ?? (persistenceError.isEmpty ? null : persistenceError);
  }

  DisplayPreferences get displayPreferences => _displayPreferences;

  bool get sensitiveLiveActivityContentEnabled =>
      _sensitiveLiveActivityContentEnabled;

  /// Updates the language used by native live surfaces and refreshes an
  /// already-visible notification/Live Activity. It never changes sensor,
  /// health, or display-unit preferences.
  Future<void> updateAppLanguage(AppLanguage language) async {
    if (_appLanguage == language) {
      return;
    }
    _appLanguage = language;
    if (_disposed) {
      return;
    }
    _updateMacosMenuBar();
    _startPlatformTask(
      _pushLiveActivity(),
      'Updating private lock-screen state',
    );
  }

  bool get liveActivityPrivacyUpdateInFlight =>
      _liveActivityPrivacyUpdateInFlight;

  bool get bondTransferInFlight => _bondTransferInFlight;

  // A pending handoff can be the only record of a destructive command.
  bool get canEraseLocalData =>
      !_disposed &&
      !isMockDriver &&
      !_bondTransferInFlight &&
      !transferCleanupFailed &&
      _healthStateStore is TransferRecoveryIndex &&
      !(_healthStateStore as TransferRecoveryIndex).hasPendingTransfer;

  bool get transferCleanupFailed =>
      _persistenceErrors.containsKey('Clearing sensor transfer state');

  /// A reconnect starts a new generation even for the same physical sensor.
  /// A confirmation opened during teardown cannot authorize a later session.
  int? get sensorSessionGeneration =>
      _disposed || _disconnectsInProgress != 0 || _selectedSensor == null
      ? null
      : _disconnectGeneration;

  bool get canMoveSensorToAnotherPhone =>
      !_bondTransferInFlight &&
      _commandSnapshot != null &&
      _session is CgmBondTransferSession &&
      (_selectedSensor == null ||
          _bondTransferTombstone(_selectedSensor!) == null);

  bool sensorHasInterruptedTransfer(DiscoveredSensor sensor) =>
      !isMockDriver && _bondTransferTombstone(sensor) != null;

  bool canAcknowledgeInterruptedSensorTransfer(DiscoveredSensor sensor) =>
      !isMockDriver &&
      _bondTransferTombstone(sensor) == _bondTransferSensorAccepted;

  List<ArchivedSensorSession> get archivedSensors {
    final sessions = List<ArchivedSensorSession>.of(_archivedSensors);
    sessions.sort((left, right) {
      final leftAt = left.endedAt ?? left.lastReadingAt ?? left.startedAt;
      final rightAt = right.endedAt ?? right.lastReadingAt ?? right.startedAt;
      if (leftAt == null && rightAt == null) return 0;
      if (leftAt == null) return 1;
      if (rightAt == null) return -1;
      return rightAt.compareTo(leftAt);
    });
    return List<ArchivedSensorSession>.unmodifiable(sessions);
  }

  List<CgmReading> readingsForArchivedSensor(ArchivedSensorSession session) {
    return List<CgmReading>.unmodifiable(_loadHistoryAtKey(session.historyKey));
  }

  bool get hasArchivedHistory => _archivedSensors.any((s) => s.hasReadings);

  /// The current sensor can be warming up while an older one still has
  /// useful history. Skip whole sessions outside the longest Trends window.
  List<CgmReading> readingsForTrends() {
    final cutoff = DateTime.now().subtract(AnalyticsTimeframe.last14d.duration);
    final current = _snapshot;
    final warming =
        current != null &&
        computeWarmupStatus(current)?.phase == WarmupPhase.warming;
    final readings = [
      if (!warming) ...visibleHistory,
      // Only the sample driver encodes a previous session as negative
      // minutes. Keep those points out of the current sensor's Now chart.
      if (isMockDriver && current != null)
        for (final reading in current.history)
          if ((reading.sensorMinute ?? 0) < 0 && reading.recordedAt != null)
            reading,
      for (final session in _archivedSensors)
        if (session.lastReadingAt?.isBefore(cutoff) != true)
          ...displayReadingsForArchivedSensor(session),
    ];
    readings.sort(
      (left, right) =>
          left.timelineTimestamp.compareTo(right.timelineTimestamp),
    );
    return readings;
  }

  /// Archived readings suitable for charts and wellness analytics.
  ///
  /// The raw retained history remains available through
  /// [readingsForArchivedSensor] so data export stays complete.
  List<CgmReading> displayReadingsForArchivedSensor(
    ArchivedSensorSession session,
  ) {
    return readingsAfterWarmup(
      _loadHistoryAtKey(session.historyKey),
      sessionStart: session.startedAt,
      warmupMinutes:
          session.sessionInfo?.warmupMinutes ??
          const CgmSessionInfo().warmupMinutes,
    );
  }

  /// All retained readings across previous sensors plus the active sensor.
  /// Duplicate records are collapsed so an archive hand-off cannot inflate
  /// long-range summaries.
  List<CgmReading> get allHistoricalReadings {
    final byIdentity = <(String, String, String), CgmReading>{};
    void addAll(String driver, String storage, Iterable<CgmReading> readings) {
      for (final reading in readings) {
        final recordedAt = reading.recordedAt?.toUtc().toIso8601String() ?? '';
        final key =
            '$recordedAt|${reading.sensorMinute ?? ''}|'
            '${reading.valueMgdl}|${reading.source.name}';
        byIdentity[(driver, storage, key)] = reading;
      }
    }

    for (final session in _archivedSensors) {
      addAll(
        session.driverId,
        session.storageKey,
        displayReadingsForArchivedSensor(session),
      );
    }
    final current = snapshot;
    if (current != null) {
      addAll(
        current.sensor.driverId,
        current.sensor.storageKey,
        readingsAfterWarmup(
          current.history,
          sessionStart: current.sessionInfo.sessionStart,
          warmupMinutes: current.sessionInfo.warmupMinutes,
        ),
      );
    } else {
      addAll(
        _selectedSensor?.driverId ?? '',
        _selectedSensor?.storageKey ?? '',
        readingsAfterWarmup(
          _persistedHistory,
          sessionStart: inferSensorStart(_persistedHistory),
          warmupMinutes:
              _verifiedInfo?.warmupMinutes ??
              const CgmSessionInfo().warmupMinutes,
        ),
      );
    }
    final readings = byIdentity.values.toList(growable: false)
      ..sort(
        (left, right) =>
            left.timelineTimestamp.compareTo(right.timelineTimestamp),
      );
    return List<CgmReading>.unmodifiable(readings);
  }

  CgmSessionSnapshot? get snapshot {
    final raw = _snapshot;
    if (raw == null) {
      return null;
    }
    final mergedHistory = isMockDriver
        ? raw.history
        : _mergeHistory(_persistedHistory, raw.history);
    return raw.copyWith(
      history: mergedHistory,
      latestReading:
          raw.latestReading ??
          (mergedHistory.isEmpty ? null : mergedHistory.last),
    );
  }

  CgmReading? get latestReading {
    final current = snapshot;
    if (current == null) {
      return null;
    }
    return current.latestReading ??
        (current.history.isEmpty ? null : current.history.last);
  }

  /// Latest reading suitable for user-facing values and messaging.
  ///
  /// Operational freshness and reconnect logic continue to use
  /// [latestReading], which intentionally retains the sensor's raw state.
  CgmReading? get displayLatestReading {
    final current = snapshot;
    if (current == null) {
      return null;
    }
    final latest = current.latestReading;
    if (latest != null &&
        readingsAfterWarmup(
          <CgmReading>[latest],
          sessionStart: current.sessionInfo.sessionStart,
          warmupMinutes: current.sessionInfo.warmupMinutes,
        ).isNotEmpty) {
      return latest;
    }
    final history = readingsAfterWarmup(
      current.history,
      sessionStart: current.sessionInfo.sessionStart,
      warmupMinutes: current.sessionInfo.warmupMinutes,
    );
    return history.isEmpty ? null : history.last;
  }

  // The merged app snapshot includes disk history. Only a reading from the
  // selected driver's current connection can establish a live value.
  CgmSessionSnapshot? get _readySessionSnapshot =>
      _lastError == null ? _commandSnapshot : null;

  CgmSessionSnapshot? get _commandSnapshot {
    final session = _session;
    final current = _snapshot;
    if (_disposed ||
        session == null ||
        current == null ||
        current.stage != CgmSyncStage.ready ||
        !_isSelectedSensor(session.sensor) ||
        !_isSelectedSensor(current.sensor)) {
      return null;
    }
    final live = session.currentSnapshot;
    return _isSelectedSensor(live.sensor) && live.stage == CgmSyncStage.ready
        ? live
        : null;
  }

  CgmReading? get dashboardReading {
    final live = _readySessionSnapshot;
    if (live == null) return null;
    final candidate = live.latestReading;
    final reading = candidate != null && isConfirmedGlucose(candidate)
        ? candidate
        : live.history.reversed.where(isConfirmedGlucose).firstOrNull;
    if (reading == null) return null;
    final deadline = currentReadingDeadline(
      snapshot: live,
      reading: reading,
      preferences: _displayPreferences,
      now: DateTime.now(),
      restoredThroughMinute: _restoredThroughMinute,
      restoredThroughTime: _restoredThroughTime,
    );
    return deadline == null ? null : reading;
  }

  // This is independent of the driver's resume optimization. A short cache
  // or a recent reading that has not reached disk can also be replayed.
  void _markPreviousReadings(Iterable<CgmReading> history) {
    for (final reading in history) {
      final minute = reading.sensorMinute;
      if (minute != null && minute > (_restoredThroughMinute ?? -1)) {
        _restoredThroughMinute = minute;
      }
      final at = reading.recordedAt;
      if (at != null &&
          (_restoredThroughTime == null || at.isAfter(_restoredThroughTime!))) {
        _restoredThroughTime = at;
      }
    }
  }

  List<CgmReading> get visibleHistory {
    final current = snapshot;
    if (current == null) {
      return const <CgmReading>[];
    }
    final history = readingsAfterWarmup(
      current.history,
      sessionStart: current.sessionInfo.sessionStart,
      warmupMinutes: current.sessionInfo.warmupMinutes,
    );
    final crop = _displayPreferences.cropFirstSamples;
    if (crop <= 0 || crop >= history.length) {
      return history;
    }
    return history.skip(crop).toList(growable: false);
  }

  List<CgmLogEntry> get logs => List<CgmLogEntry>.unmodifiable(_logs.reversed);

  Future<void> initialize() async {
    if (!isMockDriver) {
      try {
        await _healthStateStore.initialize();
      } catch (_) {
        throw const SensorHistoryRecoveryRequired();
      }
    }
    _displayPreferences = DisplayPreferencesStore(_preferences).load();

    if (!isMockDriver) {
      await _restoreLiveActivityPrivacyPreference();
    }

    if (isMockDriver) {
      return;
    }

    try {
      await _restoreSensorState();
    } catch (_) {
      // A failed read or interrupted expiry hand-off must not be treated
      // as a fresh installation. Keep the original data for a safe retry.
      throw const SensorHistoryRecoveryRequired();
    }
  }

  Future<void> _restoreSensorState() async {
    _archivedSensors = await restoreSensorArchive(_healthStateStore);

    final restoredSensor = _loadPersistedSensor();
    if (restoredSensor == null) return;
    final policy = _policy(restoredSensor.driverId);
    if (policy == null) {
      await _clearPlatformBackgroundState();
      return;
    }
    _verifiedInfo = _loadStoredInfo();
    if (restoredSensor.driverId == 'aidex') {
      final saved =
          jsonDecode(_healthStateStore.getString(_lastSensorKey)!)
              as Map<String, Object?>;
      if (saved.containsKey(_faultBoundaryField)) {
        _faultBoundary = validatedFaultBoundary(saved[_faultBoundaryField]);
        if (_faultBoundary == null) throw const SensorHistoryRecoveryRequired();
      }
    }

    _selectedSensor = restoredSensor;
    _selectionPersisted = true;
    _persistedHistory = _loadHistoryAtKey(restoredSensor.historyKey);
    final interruptedTransfer = _bondTransferTombstone(restoredSensor);
    if (interruptedTransfer != null) {
      _snapshot = CgmSessionSnapshot(
        stage: CgmSyncStage.error,
        statusText: 'Sensor transfer needs attention',
        sessionInfo: _verifiedInfo ?? const CgmSessionInfo(),
        sensor: restoredSensor,
        capabilities: restoredSensor.capabilities,
        lastAdvertisement: restoredSensor.advertisement,
        history: _persistedHistory,
        latestReading: _persistedHistory.isEmpty
            ? null
            : _persistedHistory.last,
        metadata: <String, String>{
          'deviceId': restoredSensor.deviceId,
          ...restoredSensor.metadata,
          cgmBondTransferStateMetadataKey: interruptedTransfer,
          cgmBondTransferDiagnosticMetadataKey: 'cgm.bond-transfer.interrupted',
        },
        lastError: interruptedBondTransferText(
          interruptedTransfer,
          language: _appLanguage,
        ),
      );
      _lastError = interruptedBondTransferText(
        interruptedTransfer,
        language: _appLanguage,
      );
      notifyListeners();
      return;
    }
    final inferredStart =
        _verifiedInfo?.sessionStart ?? inferSensorStart(_persistedHistory);
    if (_persistedSensorHasExpired(
      sensor: restoredSensor,
      history: _persistedHistory,
      inferredStart: inferredStart,
    )) {
      await _archiveSensor(
        sensor: restoredSensor,
        history: _persistedHistory,
        original: _healthStateStore.getString(
          restoredSensor.historyKey,
        ),
        reason: SensorArchiveReason.expired,
        startedAt: inferredStart,
      );
      await _healthStateStore.remove(_lastSensorKey);
      await _healthStateStore.remove(restoredSensor.historyKey);
      _selectionPersisted = false;
      _verifiedInfo = null;
      _faultBoundary = null;
      _selectedSensor = null;
      _persistedHistory = const <CgmReading>[];
      await _clearPlatformBackgroundState();
      notifyListeners();
      return;
    }
    _snapshot = CgmSessionSnapshot(
      stage: policy.automaticReconnect
          ? CgmSyncStage.connecting
          : CgmSyncStage.disconnected,
      statusText: policy.automaticReconnect ? 'Reconnecting' : 'Disconnected',
      sensor: restoredSensor,
      capabilities: restoredSensor.capabilities,
      lastAdvertisement: restoredSensor.advertisement,
      history: _persistedHistory,
      latestReading: _persistedHistory.isEmpty ? null : _persistedHistory.last,
      sessionInfo: (_verifiedInfo ?? const CgmSessionInfo()).copyWith(
        sessionStart: inferredStart,
      ),
      metadata: <String, String>{
        'deviceId': restoredSensor.deviceId,
        ...restoredSensor.metadata,
      },
    );
    _startPlatformTask(
      _pushLiveActivity(),
      'Updating private lock-screen state',
    );
    if (!supportsNativeLiveUpdates) await _clearPlatformBackgroundState();
    if (!policy.automaticReconnect) {
      _reconnectPaused = true;
      notifyListeners();
      return;
    }
    _reconnectTimer = Timer(_restoredConnectDelay, () {
      _reconnectTimer = null;
      if (_disposed || _session != null || !_isSelectedSensor(restoredSensor)) {
        return;
      }
      unawaited(connect(restoredSensor, allowSessionActivation: false));
    });
    notifyListeners();
  }

  Future<void> scan() async {
    if (_disposed || _checkingBetaSensor) {
      return;
    }
    _invalidateScan();
    final done = _scanDone = Completer<void>();
    StreamSubscription<DiscoveredSensor>? subscription;
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    // Some radios stop without a final scan event. Use an absolute deadline
    // so neither a silent stream nor repeated advertisements can extend it.
    final deadline = Timer(_scanTimeout, finish);
    _scanning = true;
    _scanFailure = null;
    _lastError = null;
    notifyListeners();

    try {
      if (done.isCompleted) return;
      final registry = _driver;
      final stream = registry is CgmDriverRegistry
          ? registry.scan(
              timeout: _scanTimeout,
              onConflict: (deviceId) {
                if (done.isCompleted) return;
                _sensorsById.removeWhere((key, _) => key.$2 == deviceId);
                notifyListeners();
              },
            )
          : registry.scan(timeout: _scanTimeout);
      subscription = stream.listen(
        (sensor) {
          if (done.isCompleted) return;
          if (_policy(sensor.driverId) == null &&
              betaFamilyFor(sensor) == null) {
            return;
          }
          final key = (sensor.driverId, sensor.deviceId);
          final previous = _sensorsById[key];
          // Some radios alternate the named response and a nameless packet.
          // Carry the validated identity only within this scan and driver.
          if (previous != null &&
              _serialFor(previous) != null &&
              sensor.metadata['serial'] == null &&
              sensor.displayName == sensor.deviceId &&
              sensor.storageKey == sensor.deviceId) {
            _sensorsById[key] = DiscoveredSensor(
              driverId: previous.driverId,
              deviceId: previous.deviceId,
              displayName: previous.displayName,
              storageKey: previous.storageKey,
              capabilities: previous.capabilities,
              metadata: previous.metadata,
              notes: previous.notes,
              rssi: sensor.rssi,
              advertisement: sensor.advertisement,
            );
          } else {
            _sensorsById[key] = sensor;
          }
          notifyListeners();
        },
        onDone: finish,
        onError: (Object error, StackTrace stack) {
          if (!done.isCompleted) done.completeError(error, stack);
        },
      );
      final number = registry is CgmDriverRegistry ? registry.scanNumber : null;
      await done.future;
      if (_scanDone == done &&
          registry is CgmDriverRegistry &&
          registry.scanNumber == number &&
          _sensorsById.isNotEmpty) {
        await registry.refreshLocalConnections();
      }
      if (_scanDone == done) {
        _completedScan = true;
        _registryScan = number;
      }
    } catch (error) {
      if (_scanDone != done) return;
      _scanFailed = true;
      _sensorsById.removeWhere((_, sensor) => betaFamilyFor(sensor) != null);
      if (error is BleFailure) {
        _scanFailure = error;
        _lastError = userMessageForBleFailure(error, language: _appLanguage);
      } else {
        _scanFailure = null;
        _lastError = safeOperationFailureText(
          'Sensor scan',
          language: _appLanguage,
        );
      }
    } finally {
      deadline.cancel();
      // Never let native cancellation block completion or a later scan.
      if (subscription != null) Future.sync(subscription.cancel).ignore();
      if (_scanDone == done) {
        _scanDone = null;
        _scanning = false;
        notifyListeners();
      }
    }
  }

  Future<void> connect(
    DiscoveredSensor sensor, {
    bool allowSessionActivation = true,
  }) => _connect(sensor, allowSessionActivation: allowSessionActivation);

  Future<void> _connect(
    DiscoveredSensor sensor, {
    required bool allowSessionActivation,
    bool automatic = false,
  }) async {
    final registry = _driver;
    if (_checkingBetaSensor ||
        betaFamilyFor(sensor) != null ||
        (registry is CgmDriverRegistry &&
            !registry.permitsSession(sensor.deviceId))) {
      return;
    }
    _invalidateScan();
    if (_disposed ||
        _connectInProgress ||
        _disconnectsInProgress > 0 ||
        _bondTransferInFlight) {
      return;
    }
    int? generation;
    _connectInProgress = true;
    _cancelReconnect();
    if (!automatic) _resetReconnectBudget();
    try {
      final policy = _policy(sensor.driverId);
      if (policy == null ||
          sensor.storageKey.trim().isEmpty ||
          sensor.deviceId.trim().isEmpty) {
        _lastError = safeOperationFailureText(
          'Connection',
          language: _appLanguage,
        );
        notifyListeners();
        return;
      }
      if (_hasConflictingTransferIdentity(sensor)) {
        _lastError = interruptedBondTransferText(null, language: _appLanguage);
        notifyListeners();
        return;
      }
      if (!isMockDriver && _bondTransferTombstone(sensor) != null) {
        _lastError = interruptedBondTransferText(
          _bondTransferTombstone(sensor),
          language: _appLanguage,
        );
        notifyListeners();
        return;
      }
      _clearInspectedBondTransfer();
      final hasVerifiedSelection = _selectionPersisted || _verifiedInfo != null;
      final resumeVerifiedSelection =
          hasVerifiedSelection && sensor.sameStoredSensor(_selectedSensor);
      final replacing =
          !isMockDriver &&
          !resumeVerifiedSelection &&
          _selectedSensor != null &&
          hasVerifiedSelection;
      if (isMockDriver || !sensor.sameStoredSensor(_selectedSensor)) {
        _restoredThroughMinute = null;
        _restoredThroughTime = null;
      } else {
        _markPreviousReadings(_persistedHistory);
        _markPreviousReadings([?_snapshot?.latestReading]);
      }
      // Disconnect invalidates earlier attempts before asynchronous teardown.
      // A later user disconnect must also cancel this pending attachment.
      final teardown = disconnect(
        clearSelection: replacing,
        archiveReason: SensorArchiveReason.replaced,
      );
      generation = _disconnectGeneration;
      await teardown;
      if (_disposed ||
          generation != _disconnectGeneration ||
          (replacing && _selectedSensor != null)) {
        return;
      }
      if (!isMockDriver && !resumeVerifiedSelection) {
        try {
          await _protectPreviousHistory(sensor);
          _clearPersistenceFailure('Clearing the selected sensor');
        } catch (error) {
          _recordPersistenceFailure('Clearing the selected sensor', error);
          notifyListeners();
          return;
        }
        if (_disposed || generation != _disconnectGeneration) return;
      }
      if (!resumeVerifiedSelection) {
        _verifiedInfo = null;
        _faultBoundary = null;
      }
      _allowSessionActivation =
          allowSessionActivation &&
          policy.allowActivation &&
          !resumeVerifiedSelection;
      _selectedSensor = sensor;
      _selectionPersisted = resumeVerifiedSelection && _selectionPersisted;
      if (isMockDriver || !resumeVerifiedSelection) {
        _persistedHistory = const <CgmReading>[];
      }
      _markPreviousReadings(_persistedHistory);
      _snapshot = CgmSessionSnapshot(
        stage: CgmSyncStage.connecting,
        statusText: 'Connecting',
        sessionInfo: _verifiedInfo ?? const CgmSessionInfo(),
        sensor: sensor,
        capabilities: sensor.capabilities,
        lastAdvertisement: sensor.advertisement,
        history: _persistedHistory,
        latestReading: _persistedHistory.isEmpty
            ? null
            : _persistedHistory.last,
        metadata: <String, String>{
          'deviceId': sensor.deviceId,
          ...sensor.metadata,
        },
      );
      _logs.clear();
      _lastError = null;
      _startPlatformTask(
        _pushLiveActivity(),
        'Updating private lock-screen state',
      );
      notifyListeners();

      final session = await _driver.connect(
        _connectionSensorFor(
          sensor,
          _persistedHistory,
          allowSessionActivation: _allowSessionActivation,
        ),
      );
      if (_disposed || generation != _disconnectGeneration) {
        await session.disconnect();
        return;
      }
      if (!_isSelectedSensor(session.sensor) ||
          !_isSelectedSensor(session.currentSnapshot.sensor)) {
        await session.disconnect();
        throw StateError('Unexpected sensor session.');
      }
      _session = session;
      var verified = false;
      CgmSessionSnapshot reconcileSetup(CgmSessionSnapshot value) {
        if (value.stage == CgmSyncStage.ready) {
          verified = true;
          // Live-only protocols need no history command. Save confirmed,
          // timestamped values using the same normalized history format.
          final reading = value.latestReading;
          if (!value.capabilities.supportsHistory &&
              reading != null &&
              reading.recordedAt != null &&
              isConfirmedGlucose(reading)) {
            return value.copyWith(
              history: _mergeHistory(value.history, [reading]),
            );
          }
        }
        if (verified || isMockDriver) {
          return value;
        }
        // The driver can rebase restored timestamps while it reads the
        // baseline, before it knows whether this is still the same session.
        return value.copyWith(
          history: _persistedHistory,
          latestReading: _persistedHistory.lastOrNull,
          clearLatestReading: _persistedHistory.isEmpty,
          rawHistory: const [],
          sessionInfo: (_verifiedInfo ?? value.sessionInfo).copyWith(
            sessionStart:
                _verifiedInfo?.sessionStart ??
                inferSensorStart(_persistedHistory),
          ),
        );
      }

      final resumeOffset = int.tryParse(
        session.sensor.metadata[_resumeOffsetMetadataKey] ?? '',
      );
      if (resumeOffset != null &&
          resumeOffset > (_restoredThroughMinute ?? -1)) {
        _restoredThroughMinute = resumeOffset;
      }
      _snapshotSubscription = session.snapshots.listen((incoming) {
        if (!identical(_session, session) || _disposed) return;
        if (!_isSelectedSensor(incoming.sensor)) {
          _clearInspectedBondTransfer();
          // Invalidate live surfaces without merging foreign readings,
          // activating a sensor or changing the selected session.
          _startPlatformTask(
            _pushLiveActivity(),
            'Updating private lock-screen state',
          );
          notifyListeners();
          return;
        }
        final isErrorSnapshot = incoming.stage == CgmSyncStage.error;
        if (isErrorSnapshot) {
          _debugAppSessionTrace('error-snapshot-received');
        }
        if (!isMockDriver &&
            incoming.metadata['activationRequired'] == 'true') {
          // A new, unverified session may reuse minutes from the saved one.
          // Never merge its payload into history before retiring that session.
          unawaited(_clearActivationRequiredSelection());
          return;
        }
        final nextSnapshot = reconcileSetup(incoming);
        final nextHistory = isMockDriver
            ? nextSnapshot.history
            : _mergeHistory(_persistedHistory, nextSnapshot.history);
        final reconnectingStage =
            nextSnapshot.stage == CgmSyncStage.disconnected ||
            nextSnapshot.stage == CgmSyncStage.error;
        if (reconnectingStage && !isMockDriver) {
          _cancelStabilityTimer();
          _markPreviousReadings(nextHistory);
          _markPreviousReadings([
            ?_snapshot?.latestReading,
            ?nextSnapshot.latestReading,
          ]);
        }
        _snapshot = nextSnapshot.copyWith(
          history: nextHistory,
          latestReading:
              nextSnapshot.latestReading ??
              (nextHistory.isEmpty ? null : nextHistory.last),
        );
        if (nextSnapshot.lastError != null && reconnectingStage) {
          _lastError =
              primaryErrorTextForSnapshot(
                _snapshot!,
                language: _appLanguage,
              ) ??
              safeOperationFailureText('Connection', language: _appLanguage);
        } else if (!reconnectingStage) {
          _lastError = null;
        }
        if (verified &&
            !isMockDriver &&
            _selectedSensor != null &&
            nextHistory.isNotEmpty) {
          final liveOnly = !nextSnapshot.capabilities.supportsHistory;
          final changed =
              !liveOnly || !_sameHistory(_persistedHistory, nextHistory);
          _persistedHistory = nextHistory;
          if (changed && !nextSnapshot.historySync.inProgress) {
            _schedulePersistHistory(_selectedSensor!, nextHistory);
          }
        }
        if (!isMockDriver && _snapshotHasExpired(nextSnapshot)) {
          unawaited(_retireExpiredSensor());
          return;
        }
        if (nextSnapshot.stage == CgmSyncStage.activating) {
          // Starting a sensor is irreversible. Once the driver begins that
          // exchange, any automatic retry must fail closed and require a new
          // explicit scan selection rather than attempting activation again.
          _allowSessionActivation = false;
        }
        if (nextSnapshot.stage == CgmSyncStage.ready) {
          _observeReadySession(session);
          // Once the sensor has proven that an active session exists, future
          // background reconnects must never be allowed to start a new one.
          _allowSessionActivation = false;
          _promoteVerifiedSelection(sensor);
        }
        if (reconnectingStage &&
            !isMockDriver &&
            snapshotAllowsAutomaticReconnect(_snapshot!)) {
          _scheduleReconnect();
        } else {
          _cancelReconnect();
        }
        _startPlatformTask(
          _pushLiveActivity(),
          'Updating private lock-screen state',
        );
        notifyListeners();
        if (isErrorSnapshot) {
          _debugAppSessionTrace('error-snapshot-notified');
        }
      });
      // Attach to the non-replaying stream before reading currentSnapshot.
      // This closes the gap in which setup can publish a terminal state after
      // the first read but before the listener exists.
      final current = session.currentSnapshot;
      if (!_isSelectedSensor(current.sensor)) {
        await _snapshotSubscription?.cancel();
        _snapshotSubscription = null;
        _session = null;
        await session.disconnect();
        throw StateError('Unexpected initial snapshot.');
      }
      if (!isMockDriver && current.metadata['activationRequired'] == 'true') {
        // Keep the verified cache on screen and on disk even if saving the
        // archive fails. Do not promote or display the new session's data.
        await _clearActivationRequiredSelection();
        return;
      }
      _snapshot = reconcileSetup(current);
      if (verified && !isMockDriver && _snapshot!.history.isNotEmpty) {
        final merged = _mergeHistory(_persistedHistory, _snapshot!.history);
        if (!_sameHistory(merged, _persistedHistory) &&
            !_snapshot!.historySync.inProgress) {
          _schedulePersistHistory(sensor, merged);
        }
        _persistedHistory = merged;
      }
      final initialErrorSnapshot = _snapshot;
      if (initialErrorSnapshot != null &&
          (initialErrorSnapshot.stage == CgmSyncStage.error ||
              initialErrorSnapshot.stage == CgmSyncStage.disconnected)) {
        if (!isMockDriver) {
          _markPreviousReadings(initialErrorSnapshot.history);
          _markPreviousReadings([?initialErrorSnapshot.latestReading]);
        }
        _lastError = primaryErrorTextForSnapshot(
          initialErrorSnapshot,
          language: _appLanguage,
        );
        if (initialErrorSnapshot.stage == CgmSyncStage.error) {
          _debugAppSessionTrace('error-snapshot-reconciled');
        }
      }
      if (_snapshot?.stage == CgmSyncStage.ready) {
        _observeReadySession(session);
        _allowSessionActivation = false;
        _promoteVerifiedSelection(sensor);
      }
      _startPlatformTask(
        _pushLiveActivity(),
        'Updating private lock-screen state',
      );
      _logSubscription = session.logs.listen((entry) {
        if (!identical(_session, session) || _disposed) return;
        _logs.add(entry);
        if (_logs.length > 250) {
          _logs.removeRange(0, _logs.length - 250);
        }
        notifyListeners();
      });
      final initialSnapshot = _snapshot;
      if (!isMockDriver && initialSnapshot != null) {
        if (initialSnapshot.stage == CgmSyncStage.activating) {
          _allowSessionActivation = false;
        }
        if (_snapshotHasExpired(initialSnapshot)) {
          unawaited(_retireExpiredSensor());
        }
      }
      notifyListeners();
    } catch (error) {
      if (_disposed || generation != _disconnectGeneration) return;
      final failure = error is BleFailure
          ? error
          : BleFailure(
              kind: BleFailureKind.unexpected,
              operation: BleOperation.connect,
              diagnosticCode: 'app.connect.unexpected',
            );
      final safeError = _safeError('Connection', error);
      _lastError = safeError;
      _snapshot = _snapshot?.copyWith(
        stage: CgmSyncStage.error,
        statusText: 'Connection failed',
        lastError: safeError,
        metadata: {...?_snapshot?.metadata, ...failure.toMetadata()},
      );
      _startPlatformTask(
        _pushLiveActivity(),
        'Updating private lock-screen state',
      );
      notifyListeners();
    } finally {
      _connectInProgress = false;
      // A driver can finish setup before we subscribe to its stream. Retry
      // eligible terminal snapshots only after this attempt has relinquished
      // the connection, including when connect itself threw.
      final stage = _snapshot?.stage;
      if (!_disposed &&
          generation == _disconnectGeneration &&
          (stage == CgmSyncStage.error || stage == CgmSyncStage.disconnected)) {
        _scheduleReconnect();
      }
    }
  }

  Future<void> ensureFreshData({bool force = false}) async {
    if (_disposed ||
        _connectInProgress ||
        _disconnectsInProgress > 0 ||
        _bondTransferInFlight ||
        _freshnessInFlight ||
        _reconnectPaused ||
        _reconnectTimer != null) {
      return;
    }
    final sensor = _selectedSensor;
    if (sensor == null) {
      return;
    }
    final session = _session;
    final currentSnapshot = snapshot;
    if (currentSnapshot?.stage == CgmSyncStage.disconnected ||
        currentSnapshot?.stage == CgmSyncStage.error) {
      _scheduleReconnect();
      return;
    }
    if (session == null || currentSnapshot == null) {
      if (_policy(sensor.driverId)?.automaticReconnect == true) {
        await connect(sensor, allowSessionActivation: false);
      }
      return;
    }
    // Refresh only a session that completed setup. A forced foreground
    // refresh must not run against a torn-down or user-action BLE failure and
    // overwrite its terminal phase/support metadata with a syncing snapshot.
    if (_commandSnapshot == null || currentSnapshot.historySync.inProgress) {
      return;
    }

    final needsLiveRefresh = force || _needsLiveRefresh(currentSnapshot);
    final needsHistoryCatchUp = _shouldRefreshHistory(currentSnapshot, force);
    if (!needsLiveRefresh && !needsHistoryCatchUp) {
      return;
    }

    _freshnessInFlight = true;
    try {
      _lastError = null;
      if (needsLiveRefresh) {
        await session.refreshLiveData();
      }
      final refreshedSnapshot = _commandSnapshot;
      if (!_disposed &&
          identical(session, _session) &&
          refreshedSnapshot != null &&
          refreshedSnapshot.stage == CgmSyncStage.ready &&
          !refreshedSnapshot.historySync.inProgress &&
          _shouldRefreshHistory(refreshedSnapshot, force)) {
        await session.syncHistory(
          requestedStartOffset: _resumeHistoryStartOffset(refreshedSnapshot),
        );
      }
    } catch (error) {
      if (identical(session, _session)) {
        _lastError = _safeError('Refresh', error);
      }
    } finally {
      _freshnessInFlight = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool get connectionRequiresUserAction {
    final current = snapshot;
    if (current == null ||
        current.metadata.containsKey(cgmBondTransferStateMetadataKey)) {
      return false;
    }
    final manual = _policy(current.sensor.driverId)?.automaticReconnect != true;
    return _reconnectPaused ||
        (manual &&
            (current.stage == CgmSyncStage.disconnected ||
                current.stage == CgmSyncStage.error)) ||
        (snapshotHasBleFailure(current) &&
            !_canAutomaticallyReconnect(current));
  }

  Future<void> retryConnection() async {
    final sensor = _selectedSensor;
    if (sensor == null) {
      return;
    }
    _cancelReconnect();
    await connect(sensor, allowSessionActivation: _allowSessionActivation);
  }

  Future<void> chooseAnotherSensor() {
    final current = snapshot;
    final shouldArchive =
        _selectionPersisted || (current?.history.isNotEmpty ?? false);
    return disconnect(clearSelection: true, archiveWhenClearing: shouldArchive);
  }

  Future<CgmBondTransferPlan> inspectSensorTransfer() async {
    final session = _session;
    final sensor = _selectedSensor;
    if (session == null ||
        sensor == null ||
        _commandSnapshot == null ||
        _bondTransferInFlight ||
        _bondTransferTombstone(sensor) != null) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    if (session is! CgmBondTransferSession) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    final transferSession = session as CgmBondTransferSession;
    // Preflight is read-only. Its result belongs to the move dialog, not
    // the connection state used to decide whether a reading is current.
    _clearInspectedBondTransfer();
    _bondTransferInFlight = true;
    notifyListeners();
    try {
      final plan = await transferSession.inspectBondTransfer();
      if (!identical(_session, session) ||
          _commandSnapshot == null ||
          !_isSelectedSensor(sensor)) {
        throw const CgmBondTransferException(
          CgmBondTransferFailureKind.sessionNotReady,
          outcome: CgmBondTransferOutcome.notStarted,
        );
      }
      _inspectedBondTransferSession = transferSession;
      _inspectedBondTransferIdentity = (sensor.driverId, sensor.storageKey);
      _inspectedBondTransferPlan = plan;
      return plan;
    } finally {
      _bondTransferInFlight = false;
      notifyListeners();
    }
  }

  /// Dismissing a confirmation revokes its one-use plan. A stale dialog must
  /// not discard a different session's inspection.
  void cancelSensorTransferInspection(int? generation) {
    if (generation != null && generation == sensorSessionGeneration) {
      _clearInspectedBondTransfer();
    }
  }

  Future<void> moveSensorToAnotherPhone(CgmBondTransferPlan plan) async {
    final session = _session;
    final sensor = _selectedSensor;
    if (session == null ||
        sensor == null ||
        _commandSnapshot == null ||
        _bondTransferInFlight ||
        !identical(_inspectedBondTransferSession, session) ||
        _inspectedBondTransferIdentity !=
            (sensor.driverId, sensor.storageKey) ||
        _inspectedBondTransferPlan != plan ||
        _bondTransferTombstone(sensor) != null) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    if (session is! CgmBondTransferSession) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    final transferSession = session as CgmBondTransferSession;
    _clearInspectedBondTransfer();
    _bondTransferInFlight = true;
    _cancelReconnect();
    _lastError = null;
    notifyListeners();
    var tombstoneWritten = false;
    try {
      try {
        await _healthStateStore.setString(
          sensor.transferKey,
          _bondTransferOutcomeUnknown,
        );
        tombstoneWritten = true;
      } catch (error, stackTrace) {
        const failure = CgmBondTransferException(
          CgmBondTransferFailureKind.statePersistenceFailed,
          outcome: CgmBondTransferOutcome.notStarted,
        );
        Error.throwWithStackTrace(failure, stackTrace);
      }
      if (!identical(_session, session) ||
          _commandSnapshot == null ||
          !_isSelectedSensor(sensor)) {
        throw const CgmBondTransferException(
          CgmBondTransferFailureKind.sessionNotReady,
          outcome: CgmBondTransferOutcome.notStarted,
        );
      }
      await transferSession.executeBondTransfer(
        plan,
        onSensorAccepted: () => _healthStateStore.setString(
          sensor.transferKey,
          _bondTransferSensorAccepted,
        ),
      );
      // A driver returning without the durable acceptance callback must not
      // turn an unknown outcome into a successful release.
      if (_bondTransferTombstone(sensor) != _bondTransferSensorAccepted) {
        throw const CgmBondTransferException(
          CgmBondTransferFailureKind.statePersistenceFailed,
          outcome: CgmBondTransferOutcome.unknown,
        );
      }
      // The sensor accepted and the link is down. Archive now, even if the
      // user defers checking the old pairing in Apple Bluetooth settings.
      await _disconnect(finalizingTransfer: plan);
      final expectedMarker = plan.requiresManualCleanup
          ? _bondTransferSensorAccepted
          : null;
      if (_selectedSensor != null ||
          _bondTransferTombstone(sensor) != expectedMarker) {
        throw const CgmBondTransferException(
          CgmBondTransferFailureKind.statePersistenceFailed,
          outcome: CgmBondTransferOutcome.sensorAccepted,
        );
      }
    } catch (error) {
      _cancelReconnect();
      if (tombstoneWritten &&
          error is CgmBondTransferException &&
          error.outcome == CgmBondTransferOutcome.notStarted) {
        try {
          await _healthStateStore.remove(
            sensor.transferKey,
          );
        } catch (_) {
          // Retaining the fail-closed tombstone is safer than allowing a
          // second control-point attempt after uncertain durable cleanup.
        }
      }
      _lastError = _safeError('Sensor transfer', error);
      rethrow;
    } finally {
      _bondTransferInFlight = false;
      notifyListeners();
    }
  }

  Future<void> acknowledgeInterruptedSensorTransfer(
    DiscoveredSensor sensor,
  ) async {
    final transferState = _bondTransferTombstone(sensor);
    if (transferState == _bondTransferOutcomeUnknown) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sensorResponseUnknown,
        outcome: CgmBondTransferOutcome.unknown,
      );
    }
    if (isMockDriver ||
        _bondTransferInFlight ||
        transferState != _bondTransferSensorAccepted) {
      return;
    }
    if (_session != null || sensor.sameStoredSensor(_selectedSensor)) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    try {
      await _healthStateStore.remove(
        sensor.transferKey,
      );
      _clearPersistenceFailure('Clearing sensor transfer state');
      _lastError = null;
    } catch (error) {
      _recordPersistenceFailure('Clearing sensor transfer state', error);
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> acknowledgeInterruptedSelectedSensorTransfer() async {
    final sensor = _selectedSensor;
    if (sensor == null || _bondTransferInFlight) {
      return;
    }
    final transferState = _bondTransferTombstone(sensor);
    if (transferState == _bondTransferOutcomeUnknown) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sensorResponseUnknown,
        outcome: CgmBondTransferOutcome.unknown,
      );
    }
    if (transferState != _bondTransferSensorAccepted) {
      return;
    }
    await disconnect(acknowledgeInterruptedTransfer: true);
  }

  Future<void> refresh() async {
    final session = _session;
    if (session == null || _commandSnapshot == null) {
      return;
    }
    try {
      await session.refresh();
    } catch (error) {
      if (_disposed || !identical(session, _session)) return;
      _lastError = _safeError('Refresh', error);
      notifyListeners();
    }
  }

  Future<void> sync() async {
    final session = _session;
    if (session == null || _commandSnapshot == null) {
      return;
    }
    try {
      _lastError = null;
      notifyListeners();
      await session.refreshLiveData();
      final refreshedSnapshot = _commandSnapshot;
      if (_disposed ||
          !identical(session, _session) ||
          refreshedSnapshot == null ||
          refreshedSnapshot.stage != CgmSyncStage.ready ||
          !refreshedSnapshot.capabilities.supportsHistory ||
          refreshedSnapshot.historySync.inProgress ||
          (!refreshedSnapshot.historySync.retryPending &&
              _isCurrentEnough(refreshedSnapshot) &&
              !_needsHistoryCatchUp(refreshedSnapshot))) {
        return;
      }
      await session.syncHistory(
        requestedStartOffset: _resumeHistoryStartOffset(refreshedSnapshot),
      );
    } catch (error) {
      if (!_disposed && identical(session, _session)) {
        _lastError = _safeError('Sync', error);
        notifyListeners();
      }
    }
  }

  Future<void> refreshHistory() async {
    final session = _session;
    if (session == null ||
        _commandSnapshot?.capabilities.supportsHistory != true) {
      return;
    }
    try {
      await session.syncHistory();
    } catch (error) {
      if (_disposed || !identical(session, _session)) return;
      _lastError = _safeError('History refresh', error);
      notifyListeners();
    }
  }

  Future<void> refreshDiagnostics() async {
    final session = _session;
    if (session == null ||
        _commandSnapshot?.capabilities.supportsDiagnostics != true) {
      return;
    }
    try {
      await session.refreshDiagnostics();
    } catch (error) {
      if (_disposed || !identical(session, _session)) return;
      _lastError = _safeError('Diagnostics refresh', error);
      notifyListeners();
    }
  }

  Future<void> loadCalibrations() async {
    final session = _session;
    if (session == null ||
        _commandSnapshot?.capabilities.supportsCalibration != true) {
      return;
    }
    try {
      await session.fetchCalibrations();
    } catch (error) {
      if (_disposed || !identical(session, _session)) return;
      _lastError = _safeError('Calibration load', error);
      notifyListeners();
    }
  }

  Future<void> disconnect({
    bool clearSelection = true,
    SensorArchiveReason archiveReason = SensorArchiveReason.disconnected,
    bool archiveWhenClearing = true,
    bool acknowledgeInterruptedTransfer = false,
  }) => _disconnect(
    clearSelection: clearSelection,
    archiveReason: archiveReason,
    archiveWhenClearing: archiveWhenClearing,
    acknowledgeInterruptedTransfer: acknowledgeInterruptedTransfer,
  );

  Future<void> _disconnect({
    bool clearSelection = true,
    SensorArchiveReason archiveReason = SensorArchiveReason.disconnected,
    bool archiveWhenClearing = true,
    bool acknowledgeInterruptedTransfer = false,
    CgmBondTransferPlan? finalizingTransfer,
  }) async {
    if (_bondTransferInFlight && finalizingTransfer == null) {
      return;
    }
    final selectedSensor = _selectedSensor;
    final interruptedTransfer = selectedSensor == null
        ? null
        : _bondTransferTombstone(selectedSensor);
    if (clearSelection &&
        finalizingTransfer == null &&
        interruptedTransfer != null &&
        (!acknowledgeInterruptedTransfer ||
            interruptedTransfer != _bondTransferSensorAccepted)) {
      _lastError = interruptedBondTransferText(
        interruptedTransfer,
        language: _appLanguage,
      );
      notifyListeners();
      return;
    }
    _disconnectGeneration++;
    _cancelStabilityTimer();
    if (clearSelection) _resetReconnectBudget();
    _disconnectsInProgress++;
    try {
      await _disconnectSelectedSession(
        clearSelection: clearSelection,
        archiveReason: archiveReason,
        archiveWhenClearing: archiveWhenClearing,
        keepTransferMarker: finalizingTransfer?.requiresManualCleanup ?? false,
      );
    } finally {
      _disconnectsInProgress--;
    }
  }

  Future<void> _disconnectSelectedSession({
    required bool clearSelection,
    required SensorArchiveReason archiveReason,
    required bool archiveWhenClearing,
    required bool keepTransferMarker,
  }) async {
    _clearInspectedBondTransfer();
    _invalidateScan();
    _cancelReconnect();
    _historyPersistTimer?.cancel();
    _historyPersistTimer = null;
    final sensorToArchive = clearSelection ? _selectedSensor : null;
    final snapshotToArchive =
        clearSelection && !_clearingActivationRequiredSensor ? snapshot : null;
    final historyToArchive = clearSelection
        ? List<CgmReading>.of(
            snapshotToArchive?.history ?? _persistedHistory,
            growable: false,
          )
        : const <CgmReading>[];
    final snapshotSubscription = _snapshotSubscription;
    final logSubscription = _logSubscription;
    _snapshotSubscription = null;
    _logSubscription = null;
    final session = _session;
    _session = null;
    _updateMacosMenuBar();

    Object? teardownError;
    for (final operation in <Future<void> Function()>[
      if (snapshotSubscription != null) snapshotSubscription.cancel,
      if (logSubscription != null) logSubscription.cancel,
      if (session != null) session.disconnect,
    ]) {
      try {
        await operation();
      } catch (error) {
        teardownError ??= error;
      }
    }
    if (teardownError != null) {
      _recordPersistenceFailure('Disconnecting sensor session', teardownError);
    } else {
      _clearPersistenceFailure('Disconnecting sensor session');
    }

    await _selectionPromotion;
    if (clearSelection) {
      Object? selectionError;
      if (!isMockDriver) {
        try {
          if (sensorToArchive != null && archiveWhenClearing) {
            final activeKey = sensorToArchive.historyKey;
            final saved = _healthStateStore.getString(activeKey);
            final savedRows = saved == null ? null : decodeSensorHistory(saved);
            final unchanged =
                savedRows != null &&
                (_sameHistory(savedRows, historyToArchive) ||
                    _sameHistory(
                      _mergeHistory(savedRows, const []),
                      historyToArchive,
                    ));
            if (historyToArchive.isNotEmpty && !unchanged) {
              await _persistHistoryAtKey(
                sensorToArchive.historyKey,
                historyToArchive,
              );
            }
            await _archiveSensor(
              sensor: sensorToArchive,
              history: unchanged ? savedRows : historyToArchive,
              original: unchanged ? saved : null,
              reason: archiveReason,
              snapshot: snapshotToArchive,
            );
          }
          if (sensorToArchive != null) {
            final selected = _loadPersistedSensor();
            if (selected == null ||
                (selected.storageKey == sensorToArchive.storageKey &&
                    selected.driverId == sensorToArchive.driverId)) {
              await _healthStateStore.remove(_lastSensorKey);
            }
            try {
              await _healthStateStore.remove(
                sensorToArchive.historyKey,
              );
            } catch (error) {
              // The durable active pointer is already gone, so retaining an
              // orphaned mutable cache is safer than making the completed
              // archive hand-off appear to fail.
              _recordPersistenceFailure('Cleaning active history', error);
            }
          }
        } catch (error) {
          selectionError = error;
        }
      }
      if (selectionError == null || isMockDriver) {
        _selectedSensor = null;
        _snapshot = null;
        _persistedHistory = const <CgmReading>[];
        _allowSessionActivation = false;
        _selectionPersisted = false;
        _backgroundIdentity = null;
        _verifiedInfo = null;
        _savedSessionDescription = null;
        _faultBoundary = null;
      } else {
        _snapshot = _snapshot?.copyWith(
          stage: CgmSyncStage.disconnected,
          statusText: 'Disconnected — could not archive sensor',
        );
      }
      if (!isMockDriver) {
        if (selectionError != null) {
          _recordPersistenceFailure(
            'Clearing the selected sensor',
            selectionError,
          );
        } else {
          _clearPersistenceFailure('Clearing the selected sensor');
        }
        if (selectionError == null) {
          await _clearPlatformBackgroundState();
        }
        if (!keepTransferMarker &&
            _selectedSensor == null &&
            sensorToArchive != null &&
            _bondTransferTombstone(sensorToArchive) != null) {
          try {
            await _healthStateStore.remove(
              sensorToArchive.transferKey,
            );
            _clearPersistenceFailure('Clearing sensor transfer state');
          } catch (error) {
            _recordPersistenceFailure('Clearing sensor transfer state', error);
          }
        }
      }
    } else {
      // Reconnect can beat the debounce or interrupt a sync. A live-only
      // sensor cannot backfill these rows. Keep them in memory on I/O failure.
      final selected = _selectedSensor;
      if (selected != null && !isMockDriver && _persistedHistory.isNotEmpty) {
        try {
          final saved = _loadHistoryAtKey(selected.historyKey);
          if (!_sameHistory(saved, _persistedHistory)) {
            final rows = _mergeHistory(saved, _persistedHistory);
            if (rows.length < saved.length) {
              throw const SensorHistoryRecoveryRequired();
            }
            await _persistHistoryAtKey(selected.historyKey, rows);
            _persistedHistory = rows;
          }
          _clearPersistenceFailure('Saving history');
        } catch (error) {
          _recordPersistenceFailure('Saving history', error);
        }
      }
      _snapshot = _snapshot?.copyWith(
        stage: CgmSyncStage.disconnected,
        statusText: 'Disconnected',
      );
      _startPlatformTask(
        _pushLiveActivity(),
        'Updating private lock-screen state',
      );
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelStabilityTimer();
    if (_macosMenuBar != null) {
      removeListener(_updateMacosMenuBar);
      unawaited(_macosMenuBar!.setReading(null));
    }
    _invalidateScan();
    _historyPersistTimer?.cancel();
    _historyPersistTimer = null;
    _cancelReconnect();
    final session = _session;
    _session = null;
    _snapshotSubscription?.cancel().ignore();
    _logSubscription?.cancel().ignore();
    _snapshotSubscription = null;
    _logSubscription = null;
    // Dispose is synchronous. Release each resource independently so a
    // broken subscription cannot prevent GATT teardown. Keep saved state.
    if (session != null) Future.sync(session.disconnect).ignore();
    super.dispose();
  }

  void _invalidateScan() {
    _sensorsById.clear();
    _scanFailed = false;
    _completedScan = false;
    _scanGeneration++;
    _registryScan = null;
    final done = _scanDone;
    _scanDone = null;
    if (done != null && !done.isCompleted) done.complete();
    _scanning = false;
    _scanFailure = null;
  }

  void reloadDisplayPreferences() {
    _applyDisplayPreferences(DisplayPreferencesStore(_preferences).load());
  }

  Future<bool> updateDisplayPreferences(DisplayPreferences preferences) async {
    try {
      if (!await DisplayPreferencesStore(_preferences).save(preferences)) {
        return false;
      }
    } catch (_) {
      return false;
    }
    if (!_disposed) _applyDisplayPreferences(preferences);
    return true;
  }

  void _applyDisplayPreferences(DisplayPreferences preferences) {
    _displayPreferences = preferences;
    _startPlatformTask(
      _pushLiveActivity(),
      'Updating private lock-screen state',
    );
    notifyListeners();
  }

  Future<bool> updateSensitiveLiveActivityContent({
    required bool enabled,
  }) async {
    if (_liveActivityPrivacyUpdateInFlight) {
      return false;
    }
    if (_sensitiveLiveActivityContentEnabled == enabled) {
      return true;
    }
    _liveActivityPrivacyUpdateInFlight = true;
    notifyListeners();
    var nativePreferenceChanged = false;
    try {
      await _setSensitiveLiveActivityContentOnPlatform(enabled);
      nativePreferenceChanged = true;
      await (_liveActivityPrivacyRefresh?.call() ?? _pushLiveActivity());
      _sensitiveLiveActivityContentEnabled = enabled;
      _clearPersistenceFailure('Updating lock-screen privacy');
      return true;
    } catch (error) {
      if (!enabled) {
        // Native implementations remove sensitive surfaces even when
        // persisting withdrawal fails. Mirror that fail-closed state in the
        // UI so a failed write can never make consent appear to remain on.
        _sensitiveLiveActivityContentEnabled = false;
      }
      if (nativePreferenceChanged) {
        if (enabled) {
          // Enabling is transactional: publishing failure rolls native
          // consent back before Flutter reports failure to the user.
          try {
            await _setSensitiveLiveActivityContentOnPlatform(false);
          } catch (_) {
            // Both native setters independently fail closed. Preserve the
            // original publish error for the user-facing diagnostic.
          }
        }
        // Withdrawal remains effective even if recreating a redacted surface
        // fails. For enable failures, this mirrors the rollback above.
        _sensitiveLiveActivityContentEnabled = false;
      }
      _recordPersistenceFailure('Updating lock-screen privacy', error);
      return false;
    } finally {
      _liveActivityPrivacyUpdateInFlight = false;
      notifyListeners();
    }
  }

  Future<void> _setSensitiveLiveActivityContentOnPlatform(bool enabled) async {
    final override = _liveActivityPrivacySetter;
    if (override != null) {
      await override(enabled: enabled);
      return;
    }
    await AndroidLiveUpdateBridge.setSensitiveContentEnabled(enabled: enabled);
    await IosLiveActivityBridge.setSensitiveContentEnabled(enabled: enabled);
  }

  Future<void> _restoreLiveActivityPrivacyPreference() async {
    try {
      final androidEnabled =
          await AndroidLiveUpdateBridge.sensitiveContentEnabled();
      final iosEnabled = await IosLiveActivityBridge.sensitiveContentEnabled();
      _sensitiveLiveActivityContentEnabled = androidEnabled || iosEnabled;
      _clearPersistenceFailure('Reading lock-screen privacy');
    } catch (error) {
      // Consent is fail-closed. A bridge/read failure must never opt the user
      // into exposing glucose on a lock-screen surface.
      _sensitiveLiveActivityContentEnabled = false;
      _recordPersistenceFailure('Reading lock-screen privacy', error);
    }
  }

  /// Whether the active driver is the OG_DEMO mock driver, i.e. the Developer
  /// scenario switcher should be shown.
  bool get isMockDriver => _driver is DemoCgmDriver;

  /// The mock scenario currently driving the demo session, or null when not in
  /// demo mode.
  MockScenario? get mockScenario {
    final driver = _driver;
    return driver is DemoCgmDriver ? driver.scenario : null;
  }

  /// Switches the live mock scenario without a rebuild. No-op outside OG_DEMO.
  /// The demo session emits a fresh snapshot through the existing stream, so
  /// the dashboard updates automatically.
  void applyMockScenario(MockScenario scenario) {
    final driver = _driver;
    if (driver is! DemoCgmDriver) {
      return;
    }
    final session = driver.applyScenario(scenario);
    if (session == null) {
      // Not connected yet; the new scenario becomes the default for the next
      // connect. Trigger a (re)connect to surface it immediately.
      unawaited(connect(_selectedSensor ?? driver.scenarioSensor));
      return;
    }
    _snapshot = session.currentSnapshot;
    final snapshot = _snapshot;
    _lastError = snapshot == null
        ? null
        : primaryErrorTextForSnapshot(snapshot, language: _appLanguage);
    unawaited(_pushLiveActivity());
    notifyListeners();
  }

  Future<bool> clearPersistedHistory() async {
    if (isMockDriver) {
      return false;
    }
    final sensor = _selectedSensor;
    if (sensor == null) {
      return false;
    }
    _historyPersistTimer?.cancel();
    _historyPersistTimer = null;
    try {
      await _healthStateStore.remove(sensor.historyKey);
    } catch (error) {
      _recordPersistenceFailure('Clearing stored history', error);
      notifyListeners();
      return false;
    }
    _persistedHistory = const <CgmReading>[];
    _clearPersistenceFailure('Clearing stored history');
    _clearPersistenceFailure('Saving history');
    notifyListeners();
    return true;
  }

  /// Ends the current session while retaining its sensor metadata and readings
  /// in the archive. Expired sessions are labelled truthfully; an in-life
  /// sensor explicitly replaced by the user is labelled as replaced.
  Future<void> replaceCurrentSensor() {
    final current = snapshot;
    final reason = current != null && _snapshotHasExpired(current)
        ? SensorArchiveReason.expired
        : SensorArchiveReason.replaced;
    return disconnect(archiveReason: reason);
  }

  /// A nameless advertisement may identify the same peripheral by its radio
  /// ID alone. A previous pairing under another storage key can veto a new
  /// connection, but the radio ID alone can never authorize clearing it.
  bool _hasConflictingTransferIdentity(DiscoveredSensor candidate) {
    if (isMockDriver || candidate.deviceId.isEmpty) return false;
    final peer = candidate.deviceId.toUpperCase();
    bool conflicts(String driver, String device, String key) =>
        driver == candidate.driverId &&
        key != candidate.storageKey &&
        device.toUpperCase() == peer &&
        (_healthStateStore
                .getString(sensorTransferKey(driver, key))
                ?.isNotEmpty ??
            false);
    final selected = _selectedSensor;
    if (selected != null &&
        conflicts(selected.driverId, selected.deviceId, selected.storageKey)) {
      return true;
    }
    return _archivedSensors.any(
      (entry) => conflicts(entry.driverId, entry.deviceId, entry.storageKey),
    );
  }

  String? _bondTransferTombstone(DiscoveredSensor sensor) {
    if (isMockDriver) {
      return null;
    }
    final value = _healthStateStore.getString(
      sensor.transferKey,
    );
    if (value == null || value.isEmpty) {
      return null;
    }
    return value == _bondTransferSensorAccepted
        ? _bondTransferSensorAccepted
        : _bondTransferOutcomeUnknown;
  }

  void _clearInspectedBondTransfer() {
    _inspectedBondTransferSession = null;
    _inspectedBondTransferIdentity = null;
    _inspectedBondTransferPlan = null;
  }

  /// Old releases could leave a history file after removing the selection.
  /// Protect it before a newly scanned sensor can reuse the same slot.
  Future<void> _protectPreviousHistory(DiscoveredSensor next) async {
    final previous = _loadPersistedSensor();
    final candidates = [
      if (previous != null) previous,
      if (!next.sameStoredSensor(previous)) next,
    ];
    for (final sensor in candidates) {
      final key = sensor.historyKey;
      final saved = _healthStateStore.getString(key);
      if (saved == null) continue;
      final history = decodeSensorHistory(saved);
      if (history.isEmpty) continue;
      if (!_archivedSensors.any(
        (session) =>
            session.driverId == sensor.driverId &&
            session.storageKey == sensor.storageKey &&
            _healthStateStore.getString(session.historyKey) == saved,
      )) {
        await _archiveSensor(
          sensor: sensor,
          history: history,
          original: saved,
          reason: SensorArchiveReason.disconnected,
        );
      }
      // Only remove the mutable copy after the archive and index are durable.
      if (sensor.sameStoredSensor(previous)) {
        await _healthStateStore.remove(_lastSensorKey);
      }
      await _healthStateStore.remove(key);
    }
  }

  Future<void> _persistSensorArchive() async {
    final encoded = jsonEncode(
      _archivedSensors.map((s) => s.toJson()).toList(),
    );
    await _healthStateStore.setString(_sensorArchiveKey, encoded);
    if (_healthStateStore.getString(_sensorArchiveKey) != encoded) {
      throw const SensorHistoryRecoveryRequired();
    }
  }

  Future<void> _archiveSensor({
    required DiscoveredSensor sensor,
    required List<CgmReading> history,
    required SensorArchiveReason reason,
    String? original,
    CgmSessionSnapshot? snapshot,
    DateTime? startedAt,
  }) async {
    final sessionInfo =
        snapshot?.sessionInfo ??
        (sensor.sameStoredSensor(_selectedSensor) ? _verifiedInfo : null) ??
        (sensor.sameStoredSensor(_loadPersistedSensor())
            ? _loadStoredInfo()
            : null);
    final start =
        sessionInfo?.sessionStart ?? startedAt ?? inferSensorStart(history);
    final incomingLastReadingAt = latestReadingTime(history);
    final now = DateTime.now();
    final lifetime = sensorLifetime(
      sessionInfo ?? const CgmSessionInfo(),
      sensor.driverId,
    );
    final naturalEnd = lifetime == null ? null : start?.add(lifetime);
    final endedAt =
        reason == SensorArchiveReason.expired &&
            naturalEnd != null &&
            naturalEnd.isBefore(now)
        ? naturalEnd
        : now;
    final identityTime = start ?? incomingLastReadingAt ?? endedAt;
    final archiveId = sensor.archiveId(identityTime);
    ArchivedSensorSession? existingEntry;
    for (final entry in _archivedSensors) {
      if (entry.id == archiveId) {
        if (entry.driverId != sensor.driverId ||
            entry.storageKey != sensor.storageKey) {
          throw const SensorHistoryRecoveryRequired();
        }
        existingEntry = entry;
        break;
      }
    }
    final archiveHistoryKey =
        existingEntry?.historyKey ?? 'openHealth.history.archive.$archiveId';
    final existing = _healthStateStore.getString(archiveHistoryKey);
    final existingHistory = existing == null
        ? const <CgmReading>[]
        : decodeSensorHistory(existing);
    if (existingHistory.length < (existingEntry?.readingCount ?? 0) ||
        _archivedSensors.any(
          (entry) =>
              entry.id != archiveId && entry.historyKey == archiveHistoryKey,
        )) {
      throw const SensorHistoryRecoveryRequired();
    }
    // After interruption we can safely finish an identical orphaned write,
    // but we cannot infer ownership of a different, unindexed file.
    if (existingEntry == null &&
        existing != null &&
        existing != (original ?? _encodeHistory(history))) {
      throw const SensorHistoryRecoveryRequired();
    }
    final List<CgmReading> archivedHistory;
    final String bytes;
    if (existingHistory.isEmpty) {
      archivedHistory = history;
      bytes = original ?? _encodeHistory(history);
    } else if (history.isEmpty || _sameHistory(existingHistory, history)) {
      archivedHistory = existingHistory;
      bytes = existing!;
    } else {
      archivedHistory = _mergeHistory(existingHistory, history);
      if (archivedHistory.length < existingHistory.length) {
        throw const SensorHistoryRecoveryRequired();
      }
      bytes = _encodeHistory(archivedHistory);
    }
    final lastReadingAt =
        latestReadingTime(archivedHistory) ??
        existingEntry?.lastReadingAt ??
        incomingLastReadingAt;
    if (archivedHistory.isNotEmpty && bytes != existing) {
      await _healthStateStore.setString(archiveHistoryKey, bytes);
      if (_healthStateStore.getString(archiveHistoryKey) != bytes) {
        throw const SensorHistoryRecoveryRequired();
      }
    }
    final entry = ArchivedSensorSession(
      id: archiveId,
      historyKey: archiveHistoryKey,
      storageKey: sensor.storageKey,
      driverId: sensor.driverId,
      deviceId: sensor.deviceId,
      displayName: sensor.displayName,
      serial: _firstNonEmpty(<String?>[
        sessionInfo?.serial,
        sensor.metadata['serial'],
        existingEntry?.serial,
      ]),
      model: _firstNonEmpty(<String?>[
        sessionInfo?.model,
        sensor.metadata['model'],
        existingEntry?.model,
      ]),
      firmware: _firstNonEmpty(<String?>[
        sessionInfo?.firmware,
        sensor.metadata['firmware'],
        existingEntry?.firmware,
      ]),
      sessionInfo: sessionInfo ?? existingEntry?.sessionInfo,
      reason: existingEntry?.reason ?? reason,
      readingCount: archivedHistory.length,
      startedAt: start ?? existingEntry?.startedAt,
      endedAt: existingEntry?.endedAt ?? endedAt,
      lastReadingAt: lastReadingAt,
    );
    final previousArchive = _archivedSensors;
    _archivedSensors = <ArchivedSensorSession>[
      for (final existing in _archivedSensors)
        if (existing.id != archiveId) existing,
      entry,
    ];
    try {
      await _persistSensorArchive();
    } catch (_) {
      _archivedSensors = previousArchive;
      rethrow;
    }
  }

  bool _persistedSensorHasExpired({
    required DiscoveredSensor sensor,
    required List<CgmReading> history,
    required DateTime? inferredStart,
    DateTime? now,
  }) {
    final lifetime = sensorLifetime(
      _verifiedInfo ?? const CgmSessionInfo(),
      sensor.driverId,
    );
    if (lifetime == null) return false;
    final reference = now ?? DateTime.now();
    if (inferredStart != null &&
        !inferredStart.add(lifetime).isAfter(reference)) {
      return true;
    }
    final lastReadingAt = latestReadingTime(history);
    return lastReadingAt != null &&
        !lastReadingAt.add(lifetime).isAfter(reference);
  }

  bool _snapshotHasExpired(CgmSessionSnapshot value) {
    return computeSensorLifecycle(
      value,
      latestReading:
          value.latestReading ??
          (value.history.isEmpty ? null : value.history.last),
    ).isExpired;
  }

  Future<void> _retireExpiredSensor() async {
    if (_retiringExpiredSensor || _selectedSensor == null) {
      return;
    }
    _retiringExpiredSensor = true;
    try {
      await disconnect(archiveReason: SensorArchiveReason.expired);
    } finally {
      _retiringExpiredSensor = false;
    }
  }

  void _promoteVerifiedSelection(DiscoveredSensor sensor) {
    if (isMockDriver || !_isSelectedSensor(sensor)) return;
    _verifiedInfo = _snapshot!.sessionInfo;
    if (sensor.driverId == 'aidex') {
      final proposed = _snapshot!.metadata[_faultBoundaryField];
      _faultBoundary = proposed == null
          ? null
          : validatedFaultBoundary(proposed) ?? _faultBoundary;
    }
    if (_selectionPromotion != null) return;
    final identity = (sensor.driverId, sensor.storageKey, sensor.deviceId);
    String description() =>
        jsonEncode([storedSessionInfo(_verifiedInfo!), _faultBoundary]);
    bool needsSave() =>
        !_selectionPersisted ||
        _backgroundIdentity != identity ||
        _savedSessionDescription != description();
    if (!needsSave()) return;
    _selectionPromotion = () async {
      try {
        // Metadata can change while a write is pending. Drain the most recent
        // verified description, and only advance the marker after success.
        do {
          final written = description();
          await _persistSelectedSensor(sensor, _verifiedInfo!, _faultBoundary);
          if (!_isSelectedSensor(sensor)) return;
          _savedSessionDescription = written;
          _selectionPersisted = true;
          if (_backgroundIdentity != identity) {
            await _setBackgroundSensorBridges(sensor);
            _backgroundIdentity = identity;
          }
        } while (!_disposed && _isSelectedSensor(sensor) && needsSave());
        _clearPersistenceFailure('Saving verified sensor selection');
      } catch (error) {
        _recordPersistenceFailure('Saving verified sensor selection', error);
      } finally {
        _selectionPromotion = null;
        if (!_disposed) notifyListeners();
      }
    }();
  }

  Future<void> _clearActivationRequiredSelection() async {
    if (_clearingActivationRequiredSensor || _selectedSensor == null) {
      return;
    }
    _clearingActivationRequiredSensor = true;
    try {
      await disconnect(
        clearSelection: true,
        archiveWhenClearing:
            (_selectionPersisted || _verifiedInfo != null) &&
            _persistedHistory.isNotEmpty,
      );
    } finally {
      _clearingActivationRequiredSensor = false;
    }
  }

  String _firstNonEmpty(Iterable<String?> values) {
    for (final value in values) {
      if (value != null && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }

  List<CgmReading> _loadHistoryAtKey(String key) {
    if (isMockDriver) {
      return const <CgmReading>[];
    }
    final raw = _healthStateStore.getString(key);
    return raw == null ? const <CgmReading>[] : decodeSensorHistory(raw);
  }

  Future<void> _persistHistoryAtKey(
    String key,
    List<CgmReading> history,
  ) async {
    if (isMockDriver) {
      return;
    }
    await _healthStateStore.setString(key, _encodeHistory(history));
  }

  String _encodeHistory(List<CgmReading> rows) => jsonEncode(
    rows.map((reading) => reading.toJson()).toList(growable: false),
  );

  bool _sameHistory(List<CgmReading> left, List<CgmReading> right) =>
      left.length == right.length &&
      left.asMap().entries.every(
        (entry) => mapEquals(entry.value.toJson(), right[entry.key].toJson()),
      );

  void _updateMacosMenuBar() {
    final menuBar = _macosMenuBar;
    if (menuBar == null) return;
    final live = isMockDriver ? null : _readySessionSnapshot;
    final reading = live != null
        ? currentMacosMenuBarReading(
            snapshot: live,
            preferences: _displayPreferences,
            language: _appLanguage,
            restoredThroughMinute: _restoredThroughMinute,
            restoredThroughTime: _restoredThroughTime,
            now: DateTime.now(),
          )
        : null;
    unawaited(menuBar.setReading(reading));
  }

  bool _isSelectedSensor(DiscoveredSensor sensor) {
    final selected = _selectedSensor;
    return selected != null &&
        selected.driverId == sensor.driverId &&
        selected.storageKey == sensor.storageKey &&
        selected.deviceId == sensor.deviceId;
  }

  Future<void> _pushLiveActivity() async {
    if (isMockDriver) {
      await IosLiveActivityBridge.end();
      await AndroidLiveUpdateBridge.end();
      return;
    }
    final snapshot = this.snapshot;
    if (snapshot == null || !supportsNativeLiveUpdates) {
      await IosLiveActivityBridge.end();
      await AndroidLiveUpdateBridge.end();
      return;
    }
    final latest = dashboardReading;
    if (shouldPublishLiveActivity(snapshot: snapshot, latestReading: latest)) {
      final payload = buildLiveActivityPayload(
        snapshot: snapshot,
        latestReading: latest,
        preferences: _displayPreferences,
        language: _appLanguage,
      );
      await IosLiveActivityBridge.upsert(payload);
      await AndroidLiveUpdateBridge.upsert(payload);
    } else {
      await IosLiveActivityBridge.end();
      await AndroidLiveUpdateBridge.end();
    }
  }

  Future<void> _setBackgroundSensorBridges(DiscoveredSensor sensor) async {
    if (isMockDriver) {
      return;
    }
    if (!supportsNativeLiveUpdates) {
      await _clearPlatformBackgroundState();
      return;
    }
    await IosLiveActivityBridge.setBackgroundSensor(
      sensorName: sensor.displayName,
      serial: sensor.metadata['serial'],
    );
    await AndroidLiveUpdateBridge.setBackgroundSensor(
      sensorName: sensor.displayName,
      serial: sensor.metadata['serial'],
    );
  }

  void _schedulePersistHistory(
    DiscoveredSensor sensor,
    List<CgmReading> history,
  ) {
    if (isMockDriver) {
      return;
    }
    final snapshot = _historyForPersistence(history);
    _historyPersistTimer?.cancel();
    void save() {
      unawaited(
        _persistHistoryAtKey(sensor.historyKey, snapshot)
            .then((_) {
              if (_disposed) return;
              if (_persistenceErrors.containsKey('Saving history')) {
                _clearPersistenceFailure('Saving history');
                notifyListeners();
              }
            })
            .catchError((Object error, StackTrace _) {
              if (_disposed) return;
              _recordPersistenceFailure('Saving history', error);
              notifyListeners();
            }),
      );
    }

    // A driver without backfill cannot recover a sample lost on close.
    if (_snapshot?.capabilities.supportsHistory == false) {
      save();
    } else {
      _historyPersistTimer = Timer(_historyPersistDebounce, save);
    }
  }

  void _recordPersistenceFailure(String context, Object error) {
    final message = _safeError(context, error);
    _persistenceErrors[context] = message;
    _logs.add(
      CgmLogEntry(
        timestamp: DateTime.now(),
        level: CgmLogLevel.error,
        message: message,
      ),
    );
    if (_logs.length > 250) {
      _logs.removeRange(0, _logs.length - 250);
    }
  }

  void _clearPersistenceFailure(String context) {
    _persistenceErrors.remove(context);
  }

  String _safeError(String context, Object error) {
    if (error is CgmBondTransferException) {
      return userMessageForBondTransferFailure(
        error,
        language: _appLanguage,
      );
    }
    return userMessageForBleError(error, language: _appLanguage) ??
        safeOperationFailureText(context, language: _appLanguage);
  }

  void _startPlatformTask(Future<void> task, String context) {
    unawaited(() async {
      try {
        await task;
        if (_disposed) return;
        if (_persistenceErrors.containsKey(context)) {
          _clearPersistenceFailure(context);
          notifyListeners();
        }
      } catch (error) {
        if (_disposed) return;
        _recordPersistenceFailure(context, error);
        notifyListeners();
      }
    }());
  }

  Future<void> _clearPlatformBackgroundState() async {
    final operations = <Future<void> Function()>[
      IosLiveActivityBridge.clearBackgroundSensor,
      IosLiveActivityBridge.end,
      AndroidLiveUpdateBridge.clearBackgroundSensor,
      AndroidLiveUpdateBridge.end,
    ];
    Object? firstError;
    for (final operation in operations) {
      try {
        await operation();
      } catch (error) {
        firstError ??= error;
      }
    }
    if (firstError != null) {
      _recordPersistenceFailure(
        'Clearing private background state',
        firstError,
      );
    } else {
      _clearPersistenceFailure('Clearing private background state');
    }
  }

  List<CgmReading> _historyForPersistence(List<CgmReading> history) {
    return List<CgmReading>.from(history, growable: false);
  }

  List<CgmReading> _mergeHistory(
    Iterable<CgmReading> persisted,
    Iterable<CgmReading> incoming,
  ) {
    final readingsByKey = <String, CgmReading>{};
    void add(Iterable<CgmReading> readings) {
      for (final reading in readings) {
        final timestamp = reading.recordedAt?.toUtc().toIso8601String() ?? '';
        final minute = reading.sensorMinute;
        final key = minute == null
            ? 'time|$timestamp|${reading.source.name}'
            : 'minute|$minute|${reading.source.name}';
        readingsByKey[key] = reading;
      }
    }

    add(persisted);
    add(incoming);
    final merged = readingsByKey.values.toList(growable: false)
      ..sort((left, right) {
        final leftAt = left.recordedAt;
        final rightAt = right.recordedAt;
        if (leftAt != null && rightAt != null) {
          return leftAt.compareTo(rightAt);
        }
        if (leftAt != null) return 1;
        if (rightAt != null) return -1;
        return (left.sensorMinute ?? -1).compareTo(right.sensorMinute ?? -1);
      });
    return merged;
  }

  DiscoveredSensor? _loadPersistedSensor() {
    final raw = _healthStateStore.getString(_lastSensorKey);
    if (raw == null) return null;
    try {
      final sensor = DiscoveredSensor.fromJson(
        jsonDecode(raw) as Map<String, Object?>,
      );
      if (sensor.storageKey.isEmpty || sensor.driverId.isEmpty) {
        throw const SensorHistoryRecoveryRequired();
      }
      return sensor;
    } catch (_) {
      throw const SensorHistoryRecoveryRequired();
    }
  }

  CgmSessionInfo? _loadStoredInfo() {
    final raw = _healthStateStore.getString(_lastSensorKey);
    if (raw == null) return null;
    return restoreSessionInfo(
      (jsonDecode(raw) as Map<String, Object?>)['sessionInfo'],
    );
  }

  Future<void> _persistSelectedSensor(
    DiscoveredSensor sensor,
    CgmSessionInfo info,
    String? faultBoundary,
  ) async {
    await _healthStateStore.setString(
      _lastSensorKey,
      jsonEncode({
        ...sensor.toJson(),
        'metadata': _discoveryMetadata(sensor),
        'sessionInfo': storedSessionInfo(info),
        _faultBoundaryField: ?faultBoundary,
      }),
    );
  }

  Duration _cadence(CgmSessionSnapshot snapshot) =>
      Duration(minutes: snapshot.sessionInfo.sampleIntervalMinutes ?? 1);

  bool _usesMinuteCursor(DiscoveredSensor sensor) =>
      _policy(sensor.driverId)?.historyResume == HistoryResume.sensorMinute;

  bool _needsLiveRefresh(CgmSessionSnapshot snapshot) {
    final latest = latestReading;
    if (latest == null) {
      return true;
    }
    final recordedAt = latest.recordedAt;
    if (recordedAt != null &&
        DateTime.now().difference(recordedAt) >=
            _cadence(snapshot) + _liveRefreshGrace) {
      return true;
    }
    final latestMinute = latest.sensorMinute;
    final elapsedMinutes = snapshot.sessionInfo.elapsedMinutes;
    if (latestMinute != null &&
        elapsedMinutes != null &&
        elapsedMinutes - latestMinute > _cadence(snapshot).inMinutes) {
      return true;
    }
    return recordedAt == null && latestMinute == null;
  }

  bool _shouldRefreshHistory(CgmSessionSnapshot snapshot, bool force) {
    if (!snapshot.capabilities.supportsHistory ||
        snapshot.historySync.retryPending) {
      return false;
    }
    // A foreground check can force a live poll, but should not immediately
    // repeat an empty or stale history pass. Keep explicit sync independent.
    final last = snapshot.historySync.lastSyncAt;
    if (last != null && _usesMinuteCursor(snapshot.sensor)) {
      final elapsed = DateTime.now().difference(last);
      if (!elapsed.isNegative && elapsed < _cadence(snapshot)) return false;
    }
    return force || _needsHistoryCatchUp(snapshot);
  }

  bool _needsHistoryCatchUp(CgmSessionSnapshot snapshot) {
    if (!snapshot.capabilities.supportsHistory) {
      return false;
    }
    final latest = latestReading;
    if (latest == null) {
      return snapshot.history.isEmpty;
    }
    final latestMinute = latest.sensorMinute;
    final latestStoredOffset = snapshot.historySync.latestStoredOffset;
    if (_usesMinuteCursor(snapshot.sensor) && latestMinute != null) {
      if (latestStoredOffset == null && snapshot.history.isEmpty) {
        return true;
      }
      if (latestStoredOffset != null && latestMinute > latestStoredOffset + 1) {
        return true;
      }
    }
    final recordedAt = latest.recordedAt;
    if (recordedAt != null &&
        DateTime.now().difference(recordedAt) >= _historyCatchUpThreshold &&
        DateTime.now().difference(recordedAt) > _cadence(snapshot)) {
      return true;
    }
    return false;
  }

  bool _isCurrentEnough(CgmSessionSnapshot snapshot) {
    final now = DateTime.now();
    final latest = latestReading;
    final recordedAt = latest?.recordedAt;
    if (recordedAt != null &&
        now.difference(recordedAt).abs() <= _cadence(snapshot)) {
      return true;
    }
    final lastSyncAt = snapshot.historySync.lastSyncAt;
    if (lastSyncAt != null &&
        now.difference(lastSyncAt).abs() <= _cadence(snapshot)) {
      return true;
    }
    return false;
  }

  int? _resumeHistoryStartOffset(CgmSessionSnapshot snapshot) {
    if (!_usesMinuteCursor(snapshot.sensor)) return null;
    final latestStoredOffset = snapshot.historySync.latestStoredOffset;
    return latestStoredOffset == null ? null : latestStoredOffset + 1;
  }

  void _scheduleReconnect() {
    if (_disposed ||
        isMockDriver ||
        _disconnectsInProgress > 0 ||
        _retiringExpiredSensor ||
        _clearingActivationRequiredSensor ||
        _bondTransferInFlight) {
      return;
    }
    final sensor = _selectedSensor;
    if (sensor == null || _connectInProgress || _reconnectTimer != null) {
      return;
    }
    final currentSnapshot = snapshot;
    if (currentSnapshot == null ||
        !_canAutomaticallyReconnect(currentSnapshot)) {
      return;
    }
    final exhausted = _reconnectAttempts >= _maxReconnectAttempts;
    if (exhausted) {
      // Polls and duplicate disconnect events must not restart the budget.
      // Keep the selection and expose Try again without permitting activation.
      _reconnectPaused = true;
      final failure =
          BleFailure.fromMetadata(currentSnapshot.metadata) ??
          BleFailure(
            kind: BleFailureKind.deviceDisconnected,
            operation: BleOperation.connect,
            diagnosticCode: 'app.reconnect.exhausted',
          );
      _lastError = userMessageForBleFailure(failure, language: _appLanguage);
      _snapshot = currentSnapshot.copyWith(
        stage: CgmSyncStage.error,
        statusText: 'Disconnected',
        lastError: _lastError,
        metadata: {...currentSnapshot.metadata, ...failure.toMetadata()},
      );
      // The Mac menu bar has no foreground-resume event when its window
      // stays closed. Probe a previously verified sensor at a low rate.
      if (_macosMenuBar == null || !_selectionPersisted) {
        notifyListeners();
        return;
      }
    }
    final showReconnecting =
        !exhausted &&
        (currentSnapshot.latestReading != null ||
            currentSnapshot.history.isNotEmpty) &&
        (currentSnapshot.stage == CgmSyncStage.disconnected ||
            currentSnapshot.stage == CgmSyncStage.error);
    if (showReconnecting) {
      _snapshot = currentSnapshot.copyWith(
        stage: CgmSyncStage.connecting,
        statusText: 'Reconnecting',
        clearLastError: true,
      );
    }
    final delay = exhausted
        ? _menuBarRecoveryInterval
        : _reconnectDelay * (1 << _reconnectAttempts);
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      if (_disposed || !_isSelectedSensor(sensor)) {
        return;
      }
      final nextSnapshot = snapshot;
      if (nextSnapshot != null && !_canAutomaticallyReconnect(nextSnapshot)) {
        return;
      }
      if (nextSnapshot != null &&
          nextSnapshot.stage != CgmSyncStage.disconnected &&
          nextSnapshot.stage != CgmSyncStage.error &&
          nextSnapshot.stage != CgmSyncStage.connecting) {
        return;
      }
      if (!exhausted) _reconnectAttempts++;
      _reconnectPaused = false;
      unawaited(
        _connect(sensor, allowSessionActivation: false, automatic: true),
      );
    });
    if (showReconnecting || exhausted) notifyListeners();
  }

  void _observeReadySession(CgmSession session) {
    _reconnectPaused = false;
    if (_reconnectAttempts == 0) return;
    // A successful handshake can be followed immediately by a link loss
    // during the first sync. Only a stable connection earns a fresh budget.
    _stabilityTimer ??= Timer(const Duration(minutes: 1), () {
      _stabilityTimer = null;
      if (!_disposed && identical(session, _session)) _resetReconnectBudget();
    });
  }

  void _cancelStabilityTimer() {
    _stabilityTimer?.cancel();
    _stabilityTimer = null;
  }

  void _resetReconnectBudget() {
    _reconnectAttempts = 0;
    _reconnectPaused = false;
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  bool _canAutomaticallyReconnect(CgmSessionSnapshot currentSnapshot) {
    if (_policy(currentSnapshot.sensor.driverId)?.automaticReconnect != true ||
        !snapshotAllowsAutomaticReconnect(currentSnapshot)) {
      return false;
    }
    final verifiedOrPreviouslyUseful =
        _selectionPersisted ||
        _selectionPromotion != null ||
        currentSnapshot.latestReading != null ||
        currentSnapshot.history.isNotEmpty;
    return verifiedOrPreviouslyUseful;
  }

  Map<String, String> _discoveryMetadata(DiscoveredSensor sensor) =>
      Map.of(sensor.metadata)
        ..remove(cgmAllowSessionActivationMetadataKey)
        ..remove(_faultBoundaryField)
        ..remove(_resumeOriginKey)
        ..remove(_resumeOffsetMetadataKey)
        ..remove(_resumeCountMetadataKey)
        ..remove(_resumeHistoryMetadataKey);

  DiscoveredSensor _connectionSensorFor(
    DiscoveredSensor sensor,
    List<CgmReading> history, {
    required bool allowSessionActivation,
  }) {
    final resumableHistory =
        (_usesMinuteCursor(sensor) && sensor.capabilities.supportsHistory
                ? history
                : const <CgmReading>[])
            .where((reading) => reading.sensorMinute != null)
            .toList(growable: false);
    final latestOffset = resumableHistory.isEmpty
        ? null
        : resumableHistory.last.sensorMinute;
    final oldestOffset = resumableHistory.isEmpty
        ? null
        : resumableHistory.first.sensorMinute;
    final hasFullEnoughPrefix =
        latestOffset != null &&
        oldestOffset != null &&
        (oldestOffset <= 10 || resumableHistory.length >= 2000);

    return DiscoveredSensor(
      driverId: sensor.driverId,
      deviceId: sensor.deviceId,
      displayName: sensor.displayName,
      storageKey: sensor.storageKey,
      rssi: sensor.rssi,
      capabilities: sensor.capabilities,
      advertisement: sensor.advertisement,
      notes: sensor.notes,
      metadata: <String, String>{
        ..._discoveryMetadata(sensor),
        cgmAllowSessionActivationMetadataKey: allowSessionActivation.toString(),
        _faultBoundaryField: ?_faultBoundary,
        if (sensor.driverId == 'aidex' &&
            sensor.sameStoredSensor(_selectedSensor))
          _resumeOriginKey: ?_verifiedInfo?.sessionStart?.millisecondsSinceEpoch
              .toString(),
        if (hasFullEnoughPrefix) ...<String, String>{
          _resumeOffsetMetadataKey: latestOffset.toString(),
          _resumeCountMetadataKey: resumableHistory.length.toString(),
          _resumeHistoryMetadataKey: jsonEncode(
            resumableHistory
                .map((reading) => reading.toJson())
                .toList(growable: false),
          ),
        },
      },
    );
  }
}
