import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';

import 'aidex_protocol.dart';

/// Metadata key for the current, privacy-safe AiDEX setup phase.
///
/// Values are deliberately closed and opaque. They describe only which setup
/// operation was in progress; they never contain device or sensor data.
const String aidexSetupPhaseMetadataKey = 'cgm.aidex.setup.phase';

/// Closed failure code. Never include the observed device or version here.
const String aidexUnsupportedRevisionCode =
    'aidex.identity.unsupported-revision';

/// Metadata keys for the current privacy-safe notification setup position.
///
/// Values are from the closed sets below. They never contain UUIDs, device
/// identifiers, sensor data, or native error descriptions.
const String aidexSubscribeStepMetadataKey = 'cgm.aidex.setup.subscribe.step';
const String aidexSubscribeAttemptMetadataKey =
    'cgm.aidex.setup.subscribe.attempt';
void _debugAidexSetupTrace(String milestone) {
  assert(() {
    // Debug-only closed milestones for USB setup diagnosis. No identifier,
    // payload, native description, or sensor reading is included.
    // ignore: avoid_print
    print('OGBLE setup=$milestone');
    return true;
  }());
}

abstract final class AidexSetupPhase {
  static const String connect = 'P01';
  static const String bond = 'P02';
  static const String reconnect = 'P03';
  static const String discovery = 'P04';
  static const String subscribe = 'P05';
  static const String identity = 'P06';
  static const String vendorPair = 'P07';
  static const String baseline = 'P08';
  static const String activation = 'P09';
  static const String finalization = 'P10';

  static const Set<String> values = <String>{
    connect,
    bond,
    reconnect,
    discovery,
    subscribe,
    identity,
    vendorPair,
    baseline,
    activation,
    finalization,
  };
}

abstract final class AidexSubscribeStep {
  static const String f001 = 'N01';
  static const String f002 = 'N02';
  static const String f003 = 'N03';
  static const String specificOps = 'N04';
  static const String racp = 'N05';
  static const String measurement = 'N06';

  static const Set<String> values = <String>{
    f001,
    f002,
    f003,
    specificOps,
    racp,
    measurement,
  };
}

abstract final class AidexSubscribeAttempt {
  static const String initial = 'A01';
  static const String recovery = 'A02';

  static const Set<String> values = <String>{initial, recovery};
}

/// Pure discovery mapping for AiDEX/LinX advertisements.
///
/// The application composition layer can reuse this mapper while it owns one
/// physical scan shared by multiple vendor drivers. Keeping discovery here
/// prevents AiDEX matching rules from leaking into the app.
final class AidexDiscovery {
  const AidexDiscovery();

  static const String driverId = 'aidex';
  static const List<String> scanServiceUuids = <String>[AidexUuids.cgmService];

  /// A cached platform name alone cannot qualify a writable connection on
  /// an unfiltered scan. Require the service or a full manufacturer frame.
  static final _transmitterName = RegExp(
    r'^(?:AiDEX|AIDEX|LinX)-[A-Za-z0-9]{10}$',
  );

  DiscoveredSensor? mapWithoutServices(BleScanResult result) {
    if (result.serviceData.keys.any(_isCgmService)) {
      return mapScanResult(result);
    }
    if (result.serviceUuids.isNotEmpty ||
        result.serviceData.isNotEmpty ||
        !_transmitterName.hasMatch(result.deviceName.trim()) ||
        !result.manufacturerData.any(
          (entry) => entry.companyId == 0x0059 && entry.bytes.length >= 13,
        )) {
      return null;
    }
    return mapScanResult(result);
  }

  static bool _isCgmService(String uuid) {
    final id = uuid.trim().toUpperCase();
    return id == AidexUuids.cgmService ||
        id == '0000181F' ||
        id == '0000181F-0000-1000-8000-00805F9B34FB';
  }

  DiscoveredSensor? mapScanResult(BleScanResult result) {
    final name = result.deviceName.trim();
    final serviceMatch =
        result.serviceUuids.any(_isCgmService) ||
        result.serviceData.keys.any(_isCgmService);
    final manufacturer = result.manufacturerData
        .cast<BleManufacturerData?>()
        .firstWhere((entry) => entry?.companyId == 0x0059, orElse: () => null);
    final nameMatch =
        name.contains('AiDEX') ||
        name.contains('LinX') ||
        name.contains('AIDEX');
    if (!nameMatch && !(serviceMatch && manufacturer != null)) {
      return null;
    }

    final advertisement = manufacturer == null
        ? null
        : parseAidexManufacturerData(
            Uint8List.fromList(<int>[0x59, 0x00, ...manufacturer.bytes]),
          );
    final serial = extractAidexSerial(name);
    return DiscoveredSensor(
      driverId: driverId,
      deviceId: result.deviceId,
      displayName: name.isEmpty ? result.deviceId : name,
      storageKey: serial.isEmpty ? result.deviceId : 'serial:$serial',
      rssi: result.rssi,
      capabilities: AidexSensorDriver.capabilities,
      advertisement: advertisement,
      notes: nameMatch
          ? 'Matched by AiDEX/LinX device name.'
          : 'Matched by CGM service and manufacturer prefix 0x0059.',
      metadata: <String, String>{if (serial.isNotEmpty) 'serial': serial},
    );
  }
}

typedef _FaultBoundary = ({int? startUtcMs, int minute});
typedef _WearClock = ({int? startUtcMs, DateTime origin});
const _faultBoundaryField = 'faultBoundaryV1';

class AidexSensorDriver implements CgmDriver {
  AidexSensorDriver(
    this._transport, {
    DateTime Function()? clock,
    AidexTimingProfile timingProfile = AidexTimingProfile.production,
    this.firmwareRouter,
    this.discovery = const AidexDiscovery(),
  }) : _clock = clock ?? DateTime.now,
       _timingProfile = timingProfile;

  final BleTransport _transport;
  final DateTime Function() _clock;
  final AidexTimingProfile _timingProfile;
  final AidexDiscovery discovery;
  // Driver-local only. The application separately persists an allowlisted
  // boundary for its selected sensor, without the identity used as a map key.
  final _faults = <String, _FaultBoundary>{};
  final _wearClocks = <String, _WearClock>{};

  /// Configure a closed table when a device family needs revision-specific
  /// decoding. Without a table, retain the existing shared AiDEX/LinX codec.
  /// A configured table never falls back to that codec on a failed match.
  final CgmFirmwareRouter<AidexReadingDecoder>? firmwareRouter;

  static const CgmCapabilities capabilities = CgmCapabilities(
    supportsDirectBle: true,
    supportsVendorPairing: true,
    supportsAdvertisementGlucose: true,
    supportsHistory: true,
    supportsRawHistory: true,
    supportsCalibration: true,
    supportsDiagnostics: true,
    supportsUnsafeAdmin: true,
    supportsCommunicationInterval: true,
    supportsAutoUpdateControl: true,
  );

  @override
  String get driverId => AidexDiscovery.driverId;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) async* {
    final seen = <String, DiscoveredSensor>{};
    await for (final result in _transport.scan(
      timeout: timeout,
      allowDuplicates: allowDuplicates,
      withServices: AidexDiscovery.scanServiceUuids,
    )) {
      final candidate = discovery.mapScanResult(result);
      if (candidate == null) {
        continue;
      }
      final existing = seen[candidate.deviceId];
      if (allowDuplicates ||
          existing == null ||
          existing.rssi != candidate.rssi ||
          existing.advertisement?.payloadHex !=
              candidate.advertisement?.payloadHex) {
        seen[candidate.deviceId] = candidate;
        yield candidate;
      }
    }
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    final session = AidexSession._(
      sensor: sensor,
      transport: _transport,
      clock: _clock,
      timingProfile: _timingProfile,
      firmwareRouter: firmwareRouter,
      faults: _faults,
      wearClocks: _wearClocks,
    );
    unawaited(session.initialize());
    return session;
  }
}

class AidexSession implements CgmSession, CgmBondTransferSession {
  // AiDEX-X sensors require a 60-minute warmup before reporting glucose. The
  // protocol does not expose this duration via any characteristic; elapsed-
  // since-start IS sensor-reported (2AA9 byte 0-1 -> sessionInfo.elapsedMinutes
  // + _reconcileSessionStartToElapsedClock), but the warmup length itself is a
  // sensor-model constant the driver owns.
  static const int _aidexWarmupMinutes = 60;
  static const Duration _liveRefreshInterval = Duration(minutes: 1);
  static const Duration _liveStaleThreshold = Duration(minutes: 3);
  static const Duration _sessionStartTolerance = Duration(minutes: 45);
  static const Duration _sessionStartDriftCorrectionThreshold = Duration(
    minutes: 15,
  );
  static const Duration _sessionStartDriftCorrectionLimit = Duration(hours: 2);
  static const int _historyCommandMaxAttempts = 4;
  static const Duration _historyRetryDelay = Duration(seconds: 2);
  static const Duration _historyResumeDelay = Duration(seconds: 6);

  AidexSession._({
    required this.sensor,
    required BleTransport transport,
    required DateTime Function() clock,
    required AidexTimingProfile timingProfile,
    required CgmFirmwareRouter<AidexReadingDecoder>? firmwareRouter,
    required Map<String, _FaultBoundary> faults,
    required Map<String, _WearClock> wearClocks,
  }) : _transport = transport,
       _faults = faults,
       _wearClocks = wearClocks,
       _firmwareRouter = firmwareRouter,
       _clock = clock,
       _timings = timingProfile,
       _snapshot = CgmSessionSnapshot(
         stage: CgmSyncStage.connecting,
         statusText: 'Connecting to ${sensor.displayName}',
         sensor: sensor,
         capabilities: sensor.capabilities,
         lastAdvertisement: sensor.advertisement,
         sessionInfo: const CgmSessionInfo(
           warmupMinutes: _aidexWarmupMinutes,
           expectedLifetimeMinutes: 15 * Duration.minutesPerDay,
           sampleIntervalMinutes: 1,
         ),
         metadata: <String, String>{
           'deviceId': sensor.deviceId,
           aidexSetupPhaseMetadataKey: AidexSetupPhase.connect,
         },
       ),
       _unsafeAdmin = AidexUnsafeAdmin._() {
    _unsafeAdmin.attach(this);
    _hydrateRestoredHistory();
  }

  @override
  final DiscoveredSensor sensor;

  final BleTransport _transport;
  final DateTime Function() _clock;
  final AidexTimingProfile _timings;
  final CgmFirmwareRouter<AidexReadingDecoder>? _firmwareRouter;
  AidexReadingDecoder? _decoder;

  AidexReadingDecoder get _activeDecoder =>
      _decoder ?? (throw StateError('No active sensor decoder.'));

  final StreamController<CgmSessionSnapshot> _snapshotController =
      StreamController<CgmSessionSnapshot>.broadcast();
  final StreamController<CgmLogEntry> _logController =
      StreamController<CgmLogEntry>.broadcast();
  final StreamController<List<int>> _f001Notifications =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> _f002Notifications =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> _f003Notifications =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> _specificOpsNotifications =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> _racpNotifications =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> _measurementNotifications =
      StreamController<List<int>>.broadcast();
  final Map<int, CgmReading> _historyByMinute = <int, CgmReading>{};
  // A shorter range may invalidate restored data, never a reading received
  // on this connection. Track the origin separately from the sample type.
  final Set<int> _restoredMinutes = {};
  // Last index covered by a vendor page or a consecutive live reading after it.
  // An isolated live sample can be displayed before earlier history arrives.
  int? _historyCoverageOffset;
  final Map<int, CgmReading> _rawHistoryByMinute = <int, CgmReading>{};
  final Map<String, BleCharacteristicRef> _characteristics =
      <String, BleCharacteristicRef>{};
  bool _hasUniqueSerial = false;
  final Map<String, StreamSubscription<List<int>>> _notificationSubscriptions =
      <String, StreamSubscription<List<int>>>{};
  final Map<String, String> _rawHex = <String, String>{};
  final AidexUnsafeAdmin _unsafeAdmin;

  CgmSessionSnapshot _snapshot;
  BleConnection? _connection;
  StreamSubscription<BleConnectionState>? _connectionStateSubscription;
  BleConnectionState _connectionState = BleConnectionState.disconnected;
  Completer<List<int>>? _pendingPairSeed;
  Completer<AidexVendorResponse>? _pendingVendorResponse;
  Uint8List? _sessionKey;
  Uint8List? _sessionIv;
  Uint8List? _rawVendorSeed;
  Future<void> _operationChain = Future<void>.value();
  Future<void>? _initializationFuture;
  Timer? _liveRefreshTimer;
  Timer? _historyResumeTimer;
  DateTime? _lastLivePollAt;
  DateTime? _lastFaultCheck;
  int? _lastFaultStatusMinute;
  final Map<String, _FaultBoundary> _faults;
  final Map<String, _WearClock> _wearClocks;
  bool _sameSavedWear = false;
  DateTime? _resumedOrigin;
  String? _faultIdentity;
  int? _wearStartUtcMs;
  int? _faultMinute;
  bool _awaitingFaultStatus = false;
  // Notifications can arrive before the first baseline or during a status
  // read. Do not publish or save them until the corresponding check resolves.
  Map<int, CgmReading>? _pendingMeasurements = {};
  bool _supportsMalfunctionStatus = false;
  DateTime? _autoUpdateRetryAt;
  int _autoUpdateRetriesLeft = 2;
  bool _autoUpdateSetupClosed = false;
  // A new link must confirm a reading at or after its verified baseline.
  // Later faults or rejected replies can raise this floor without moving
  // the session clock. Older readings are still useful for history.
  int? _minimumLiveMinute;
  DateTime? _lastHistorySyncWithoutProgress;
  bool _liveCatchUpQueued = false;
  bool _disconnecting = false;
  bool _discoveryRecoveryUsed = false;
  bool? _sensorPairedBeforeBond;
  String _lastF003Hex = '';

  @override
  CgmSessionSnapshot get currentSnapshot => _snapshot;

  @override
  Stream<CgmSessionSnapshot> get snapshots => _snapshotController.stream;

  @override
  Stream<CgmLogEntry> get logs => _logController.stream;

  @override
  AidexUnsafeAdmin get unsafeAdmin => _unsafeAdmin;

  @override
  Future<CgmBondTransferPlan> inspectBondTransfer() {
    return _runQueued<CgmBondTransferPlan>(
      _inspectBondTransferInternal,
      allowWhileDisconnecting: true,
    );
  }

  @override
  Future<void> executeBondTransfer(
    CgmBondTransferPlan plan, {
    required Future<void> Function() onSensorAccepted,
  }) {
    return _runQueued<void>(
      () => _executeBondTransferInternal(
        plan,
        onSensorAccepted: onSensorAccepted,
      ),
      allowWhileDisconnecting: true,
    );
  }

  Future<void> initialize() {
    return _initializationFuture ??= _runQueued<void>(_initializeInternal);
  }

  @override
  Future<void> refresh() => _runQueued<void>(_refreshInternal);

  @override
  Future<void> refreshLiveData() => _runQueued<void>(_refreshLiveDataInternal);

  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) {
    return _runQueued<void>(
      () => _syncHistoryInternal(
        includeRawHistory: includeRawHistory,
        requestedStartOffset: requestedStartOffset,
      ),
    );
  }

  Future<List<CgmReading>> fetchRawHistory({int? requestedStartOffset}) {
    return _runQueued<List<CgmReading>>(
      () =>
          _fetchRawHistoryInternal(requestedStartOffset: requestedStartOffset),
    );
  }

  Future<AidexCommunicationIntervalState> getCommunicationInterval() {
    return _runQueued<AidexCommunicationIntervalState>(
      _getCommunicationIntervalInternal,
    );
  }

  Future<AidexCommunicationIntervalState> setCommunicationInterval(
    int interval,
  ) {
    return _runQueued<AidexCommunicationIntervalState>(
      () => _setCommunicationIntervalInternal(interval),
    );
  }

  Future<bool?> getAutoUpdateStatus() {
    return _runQueued<bool?>(_getAutoUpdateStatusInternal);
  }

  Future<void> setAutoUpdateStatus(bool enabled) {
    // The user's choice wins even if a setup read is currently in flight.
    _autoUpdateSetupClosed = true;
    _autoUpdateRetryAt = null;
    return _runQueued<void>(() => _setAutoUpdateStatusInternal(enabled));
  }

  Future<void> setDynamicAdvertisementMode(int mode) {
    return _runQueued<void>(() => _setDynamicAdvertisementModeInternal(mode));
  }

  Future<List<CgmDiagnosticItem>> fetchDeviceLogs() {
    return _runQueued<List<CgmDiagnosticItem>>(_fetchDeviceLogsInternal);
  }

  Future<String> fetchErrorLogsHex() {
    return _runQueued<String>(_fetchErrorLogsHexInternal);
  }

  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() {
    return _runQueued<List<CgmCalibrationEntry>>(_fetchCalibrationsInternal);
  }

  @override
  Future<void> submitCalibration({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) {
    return _runQueued<void>(
      () => _submitCalibrationInternal(
        glucoseMgdl: glucoseMgdl,
        sensorMinute: sensorMinute,
        recordedAt: recordedAt,
      ),
    );
  }

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() {
    return _runQueued<List<CgmDiagnosticItem>>(_refreshDiagnosticsInternal);
  }

  @override
  Future<void> disconnect() async {
    _disconnecting = true;
    _interruptVendorResponse();
    _liveRefreshTimer?.cancel();
    _liveRefreshTimer = null;
    _historyResumeTimer?.cancel();
    _historyResumeTimer = null;
    await _connectionStateSubscription?.cancel();
    _connectionStateSubscription = null;
    await _operationChain.catchError((Object _) {});
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.disconnected,
        statusText: 'Disconnected',
      ),
    );
    await _clearNotificationSubscriptions();
    try {
      await _connection?.disconnect();
    } catch (error) {
      _emitLog(
        CgmLogLevel.warning,
        'BLE disconnect failed (${error.runtimeType})',
      );
    }
    _connection = null;
    _connectionState = BleConnectionState.disconnected;
    await _f001Notifications.close();
    await _f002Notifications.close();
    await _f003Notifications.close();
    await _specificOpsNotifications.close();
    await _racpNotifications.close();
    await _measurementNotifications.close();
    await _snapshotController.close();
    await _logController.close();
  }

  Future<void> _initializeInternal() async {
    try {
      _setSetupPhase(AidexSetupPhase.connect);
      _emitLog(CgmLogLevel.info, 'Connecting to AiDEX sensor');
      _connection = await _transport.connect(sensor.deviceId);
      _connectionState = BleConnectionState.connected;
      _throwIfDisconnectingDuringSetup();
      _emitLog(CgmLogLevel.debug, 'BLE link connected');

      // AiDEX establishes BLE security after the client has enumerated the
      // GATT table. This discovery does not subscribe to Service Changed, so
      // it is safe before bonding and lets Android learn the protected
      // services before createBond starts.
      _setSnapshot(
        _snapshot.copyWith(
          stage: CgmSyncStage.bonding,
          statusText: 'Discovering services',
        ),
      );
      _setSetupPhase(AidexSetupPhase.discovery);
      _emitLog(CgmLogLevel.debug, 'Discovering services');
      await _discoverServicesWithRecovery(verifyPersistedBondOnRecovery: false);
      _throwIfDisconnectingDuringSetup();

      _setSetupPhase(AidexSetupPhase.bond);
      var conn = _connection;
      if (conn == null) throw StateError('Disconnected during setup');
      final bondStateBeforeSetup = conn.supportsBondLifecycle
          ? await conn.currentBondState()
          : BleBondState.bonded;
      _throwIfDisconnectingDuringSetup();
      // F005 only helps diagnose a missing Android bond. Avoid probing a
      // protected characteristic while a retained link is re-encrypting.
      if (bondStateBeforeSetup == BleBondState.unbonded) {
        await _capturePreBondSensorPairState();
        _throwIfDisconnectingDuringSetup();
      } else {
        _sensorPairedBeforeBond = null;
      }
      var debugBmsProbeEnabled = false;
      assert(() {
        debugBmsProbeEnabled = true;
        return true;
      }(), 'debug BMS feature probe');
      if (debugBmsProbeEnabled &&
          conn.supportsBondLifecycle &&
          bondStateBeforeSetup == BleBondState.unbonded &&
          _sensorPairedBeforeBond == true) {
        await _probeDebugBmsFeature();
        _throwIfDisconnectingDuringSetup();
      }
      _setSnapshot(
        _snapshot.copyWith(
          stage: CgmSyncStage.bonding,
          statusText: 'Bonding BLE link',
        ),
      );
      conn = _connection;
      if (conn == null) throw StateError('Disconnected during setup');
      _throwIfDisconnectingDuringSetup();
      _emitLog(CgmLogLevel.debug, 'Ensuring BLE bond');
      try {
        await conn.ensureBonded();
      } on BleFailure catch (error, stackTrace) {
        if (bondStateBeforeSetup == BleBondState.unbonded &&
            _sensorPairedBeforeBond == true &&
            (error.kind == BleFailureKind.sensorPossiblyInUse ||
                error.kind == BleFailureKind.bondRejected)) {
          Error.throwWithStackTrace(
            BleFailure(
              kind: BleFailureKind.bondRejected,
              operation: BleOperation.bond,
              diagnosticCode: 'aidex.bond.sensor-paired-os-unbonded',
            ),
            stackTrace,
          );
        }
        Error.throwWithStackTrace(error, stackTrace);
      }
      _throwIfDisconnectingDuringSetup();
      conn = _connection;
      if (conn == null) throw StateError('Disconnected during setup');
      final bondStateAfterSetup = conn.supportsBondLifecycle
          ? await conn.currentBondState()
          : BleBondState.bonded;
      _throwIfDisconnectingDuringSetup();
      if (conn.supportsBondLifecycle &&
          bondStateAfterSetup != BleBondState.bonded) {
        throw BleFailure(
          kind: BleFailureKind.bondRejected,
          operation: BleOperation.bond,
          diagnosticCode: 'aidex.bond.not-completed',
        );
      }
      final establishedBondDuringSetup =
          conn.supportsBondLifecycle &&
          bondStateBeforeSetup != BleBondState.bonded &&
          bondStateAfterSetup == BleBondState.bonded;
      if (establishedBondDuringSetup) {
        _setSetupPhase(AidexSetupPhase.reconnect);
        await _refreshGattConnection(
          conn,
          closeGap: _timings.gattGap,
          postConnectSettle: Duration.zero,
          statusText: 'Refreshing Bluetooth link',
          logReason: 'after bond',
          verifyPersistedBond: true,
        );
        _setSnapshot(
          _snapshot.copyWith(
            stage: CgmSyncStage.bonding,
            statusText: 'Discovering services',
          ),
        );
        _setSetupPhase(AidexSetupPhase.discovery);
        _emitLog(CgmLogLevel.debug, 'Rediscovering services after bond');
        await _discoverServicesWithRecovery(
          verifyPersistedBondOnRecovery: true,
        );
        _throwIfDisconnectingDuringSetup();
      } else {
        _monitorConnectionState();
      }
      // A newly created bond gets a fresh GATT connection and fresh handles.
      // A bond retained from an earlier run keeps the first discovery and
      // avoids unnecessary disconnect/reconnect churn.
      await _initializeVendorNotificationsWithRecovery(
        identityRequiredBeforeVendorPair:
            _firmwareRouter != null || _requiresGattIdentityForVendorPair(),
      );
      _throwIfDisconnectingDuringSetup();
      _setSetupPhase(AidexSetupPhase.baseline);
      _emitLog(CgmLogLevel.debug, 'Refreshing baseline');
      final status = await _refreshBaseline();
      _setSetupPhase(AidexSetupPhase.activation);
      final sessionStart = parseSessionStart(
        bytesFromHex(_rawHex[AidexUuids.sessionStart] ?? ''),
      );
      final explicitActivationAllowed =
          sensor.metadata[cgmAllowSessionActivationMetadataKey] == 'true';
      final activationReady =
          explicitActivationAllowed &&
          sessionStart != null &&
          sessionStart.isAllZero &&
          status?.sessionStopped == true;
      if (activationReady) {
        _throwIfDisconnectingDuringSetup();
        _emitLog(CgmLogLevel.debug, 'Starting CGM session');
        await _startSession();
      } else if (sessionStart == null ||
          sessionStart.isAllZero ||
          status?.sessionStopped == true) {
        final stoppedExistingSession =
            status?.sessionStopped == true &&
            sessionStart != null &&
            !sessionStart.isAllZero;
        final activationRequired =
            sessionStart != null &&
            sessionStart.isAllZero &&
            status?.sessionStopped == true;
        _setSnapshot(
          _snapshot.copyWith(
            stage: CgmSyncStage.error,
            statusText: stoppedExistingSession
                ? 'Sensor session ended'
                : activationRequired
                ? 'Sensor activation required'
                : 'Could not verify sensor session',
            sessionInfo: _snapshot.sessionInfo.copyWith(
              sessionStopped: stoppedExistingSession,
            ),
            health: _snapshot.health.copyWith(
              statusText: stoppedExistingSession
                  ? 'Session stopped'
                  : activationRequired
                  ? 'Session not started'
                  : 'Session state unavailable',
              expired: stoppedExistingSession,
            ),
            metadata: <String, String>{
              ..._snapshot.metadata,
              if (activationRequired) 'activationRequired': 'true',
            },
            lastError: stoppedExistingSession
                ? 'This sensor session has ended. Connect a new sensor.'
                : activationRequired
                ? 'Choose this sensor from the scan screen to start it.'
                : 'The sensor session state could not be verified safely.',
          ),
        );
        throw StateError(
          stoppedExistingSession
              ? 'Refusing to restart a stopped sensor session'
              : activationRequired
              ? 'Sensor activation requires an explicit user connection'
              : 'Refusing activation because sensor state is malformed',
        );
      }
      _setSetupPhase(AidexSetupPhase.finalization);
      await _refreshVendorStartTimeInternal();
      await _ensureLiveUpdateConfiguration();
      final identity = _faultIdentity;
      final wear = _wearStartUtcMs;
      final origin = _snapshot.sessionInfo.sessionStart;
      if (identity != null && origin != null) {
        _wearClocks[identity] = (startUtcMs: wear, origin: origin);
      }
      final readyMetadata = <String, String>{..._snapshot.metadata}
        ..remove(aidexSetupPhaseMetadataKey)
        ..remove(aidexSubscribeStepMetadataKey)
        ..remove(aidexSubscribeAttemptMetadataKey)
        ..remove(bleFailureKindMetadataKey)
        ..remove(bleFailureOperationMetadataKey)
        ..remove(bleFailureDiagnosticCodeMetadataKey);
      _setSnapshot(
        _snapshot.copyWith(
          stage: CgmSyncStage.ready,
          statusText: 'Connected',
          metadata: readyMetadata,
        ),
      );
      _emitLog(CgmLogLevel.info, 'Aidex session connected');
      unawaited(_runInitialBackgroundSync());
      if (_warmupRemaining != null) {
        _scheduleLiveRefresh(const Duration(seconds: 1));
      }
    } catch (error, stackTrace) {
      if (!_disconnecting) {
        await _teardownFailedSetupLink();
      }
      _debugAidexSetupTrace('handle-error-start');
      _handleError(error, stackTrace, context: 'initializing session');
      _debugAidexSetupTrace('handle-error-complete');
    }
  }

  Future<void> _teardownFailedSetupLink() async {
    _debugAidexSetupTrace('teardown-start');
    try {
      await _connectionStateSubscription?.cancel();
    } catch (error) {
      _emitLog(
        CgmLogLevel.warning,
        'BLE monitor cleanup failed (${error.runtimeType})',
      );
    }
    _connectionStateSubscription = null;
    _debugAidexSetupTrace('teardown-monitor-cleared');
    try {
      await _clearNotificationSubscriptions();
    } catch (error) {
      _emitLog(
        CgmLogLevel.warning,
        'BLE notification cleanup failed (${error.runtimeType})',
      );
    }
    _debugAidexSetupTrace('teardown-listeners-cleared');
    final failedConnection = _connection;
    _connection = null;
    _connectionState = BleConnectionState.disconnected;
    _debugAidexSetupTrace('teardown-link-released');
    if (failedConnection == null) {
      _debugAidexSetupTrace('teardown-no-link');
      return;
    }
    try {
      _debugAidexSetupTrace('teardown-disconnect-start');
      await failedConnection.disconnect();
      _debugAidexSetupTrace('teardown-disconnect-complete');
    } catch (error) {
      _debugAidexSetupTrace('teardown-disconnect-failed');
      _emitLog(
        CgmLogLevel.warning,
        'BLE setup disconnect failed (${error.runtimeType})',
      );
    }
  }

  Future<void> _capturePreBondSensorPairState() async {
    _sensorPairedBeforeBond = null;
    try {
      final state = await _read(_characteristic(AidexUuids.f005));
      if (state.isNotEmpty && (state.first == 0x00 || state.first == 0x01)) {
        _sensorPairedBeforeBond = state.first == 0x01;
        _debugAidexSetupTrace(
          _sensorPairedBeforeBond! ? 'f005-paired' : 'f005-unpaired',
        );
        _emitLog(CgmLogLevel.debug, 'Read sensor pairing state');
      }
    } catch (error) {
      // This read is diagnostic only. Bonding remains authoritative, and
      // setup must never reset either side when the value is unavailable.
      _emitLog(
        CgmLogLevel.debug,
        'Sensor pairing state unavailable (${error.runtimeType})',
      );
    }
  }

  Future<void> _probeDebugBmsFeature() async {
    final featureRef =
        _characteristics[_normalizeUuid(AidexUuids.bondManagementFeature)];
    if (featureRef == null) {
      _debugAidexSetupTrace('bms-feature-unavailable');
      return;
    }
    try {
      final feature = await _read(featureRef);
      if (feature.isEmpty) {
        _debugAidexSetupTrace('bms-feature-unavailable');
        return;
      }
      // Bluetooth SIG BMS Feature octet 1 bits 2 and 3 respectively
      // advertise delete-all LE bonds and its authorization-code requirement.
      final supportsDeleteAllLe =
          feature.length >= 2 && (feature[1] & 0x04) != 0;
      final requiresAuthorizationCode =
          feature.length >= 2 && (feature[1] & 0x08) != 0;
      _debugAidexSetupTrace(
        supportsDeleteAllLe && !requiresAuthorizationCode
            ? 'bms-delete-all-le-without-authorization-code-operand-supported'
            : 'bms-delete-all-le-without-authorization-code-operand-unsupported',
      );
    } catch (_) {
      _debugAidexSetupTrace('bms-feature-read-failed');
    }
  }

  Future<void> _discoverServicesWithRecovery({
    required bool verifyPersistedBondOnRecovery,
  }) async {
    final discoveryConnection = _connection;
    if (discoveryConnection == null) {
      throw StateError('Disconnected before service discovery');
    }

    try {
      await _discoverServices();
      return;
    } on BleFailure catch (error, stackTrace) {
      if (!_isRecoverableDiscoveryFailure(error)) {
        rethrow;
      }
      if (_discoveryRecoveryUsed) {
        _throwDiscoveryRecoveryExhausted(error, stackTrace);
      }
      _discoveryRecoveryUsed = true;
    }

    // The first discovery future is terminal before recovery starts. This is
    // important for transports that serialize BLE plugin operations.
    _throwIfDisconnectingDuringSetup();
    _setSetupPhase(AidexSetupPhase.reconnect);
    await _refreshGattConnection(
      discoveryConnection,
      closeGap: _timings.discoveryRecoveryCloseGap,
      postConnectSettle: _timings.discoveryRecoveryPostConnectSettle,
      statusText: 'Recovering Bluetooth setup',
      logReason: 'for service discovery recovery',
      verifyPersistedBond: verifyPersistedBondOnRecovery,
    );
    _throwIfDisconnectingDuringSetup();

    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.bonding,
        statusText: 'Discovering services',
      ),
    );
    _setSetupPhase(AidexSetupPhase.discovery);
    _emitLog(CgmLogLevel.debug, 'Retrying service discovery');
    _throwIfDisconnectingDuringSetup();
    // One retry only. Any second failure is final and remains in phase P04.
    try {
      await _discoverServices();
    } on BleFailure catch (error, stackTrace) {
      if (!_isRecoverableDiscoveryFailure(error)) {
        rethrow;
      }
      _throwDiscoveryRecoveryExhausted(error, stackTrace);
    }
  }

  Never _throwDiscoveryRecoveryExhausted(
    BleFailure error,
    StackTrace stackTrace,
  ) {
    Error.throwWithStackTrace(
      BleFailure(
        kind: BleFailureKind.unexpected,
        operation: BleOperation.discoverServices,
        diagnosticCode: 'aidex.discovery.${error.kind.name}.recovery-exhausted',
      ),
      stackTrace,
    );
  }

  bool _isRecoverableDiscoveryFailure(BleFailure failure) {
    return failure.operation == BleOperation.discoverServices &&
        (failure.kind == BleFailureKind.operationTimedOut ||
            failure.kind == BleFailureKind.deviceDisconnected);
  }

  Future<void> _initializeVendorNotificationsWithRecovery({
    required bool identityRequiredBeforeVendorPair,
  }) async {
    var attempt = AidexSubscribeAttempt.initial;
    var recoveryUsed = false;

    while (true) {
      final attemptConnection = _connection;
      if (attemptConnection == null) {
        throw StateError('Disconnected before notification setup');
      }

      try {
        if (_firmwareRouter != null) {
          // An unsupported revision must not start any vendor exchange, even
          // a notification subscription. Re-evaluate after GATT recovery.
          await _selectDecoderForLink();
          _throwIfDisconnectingDuringSetup();
        }
        await _subscribeBeforeVendorPair(attempt);
        _throwIfDisconnectingDuringSetup();
        if (identityRequiredBeforeVendorPair && _decoder == null) {
          await _selectDecoderForLink();
          _throwIfDisconnectingDuringSetup();
        }
        _setSetupPhase(AidexSetupPhase.vendorPair);
        _emitLog(CgmLogLevel.debug, 'Running vendor pair handshake');
        await _pairVendor();
        _throwIfDisconnectingDuringSetup();
        if (!identityRequiredBeforeVendorPair) {
          await _selectDecoderForLink();
          _throwIfDisconnectingDuringSetup();
        }
        await _subscribeAfterVendorPair(attempt);
        return;
      } on BleFailure catch (error, stackTrace) {
        await _clearNotificationSubscriptions();
        if (!_isRecoverableSubscriptionFailure(error)) {
          Error.throwWithStackTrace(error, stackTrace);
        }
        if (recoveryUsed) {
          Error.throwWithStackTrace(
            BleFailure(
              kind: BleFailureKind.unexpected,
              operation: BleOperation.subscribe,
              diagnosticCode:
                  'aidex.subscribe.${error.kind.name}.recovery-exhausted',
            ),
            stackTrace,
          );
        }

        // A fresh GATT link has a fresh F002 token. Discard the old
        // connection-scoped vendor session and authenticate the replacement
        // link before replaying post-authentication subscriptions.
        recoveryUsed = true;
        _clearVendorSessionState();
        _throwIfDisconnectingDuringSetup();
        _setSetupPhase(AidexSetupPhase.reconnect);
        await _refreshGattConnection(
          attemptConnection,
          closeGap: _timings.subscriptionRecoveryCloseGap,
          postConnectSettle: _timings.subscriptionRecoveryPostConnectSettle,
          statusText: 'Recovering Bluetooth setup',
          logReason: 'for notification recovery',
          verifyPersistedBond: true,
        );
        _throwIfDisconnectingDuringSetup();

        _setSnapshot(
          _snapshot.copyWith(
            stage: CgmSyncStage.bonding,
            statusText: 'Discovering services',
          ),
        );
        _setSetupPhase(AidexSetupPhase.discovery);
        _emitLog(CgmLogLevel.debug, 'Rediscovering services after recovery');
        await _discoverServices();
        _throwIfDisconnectingDuringSetup();
        attempt = AidexSubscribeAttempt.recovery;
      } catch (error, stackTrace) {
        await _clearNotificationSubscriptions();
        Error.throwWithStackTrace(error, stackTrace);
      }
    }
  }

  bool _isRecoverableSubscriptionFailure(BleFailure failure) {
    return failure.operation == BleOperation.subscribe &&
        (failure.kind == BleFailureKind.operationTimedOut ||
            failure.kind == BleFailureKind.deviceDisconnected);
  }

  void _clearVendorSessionState() {
    _decoder = null;
    _sessionKey = null;
    _sessionIv = null;
    _rawVendorSeed = null;
    _lastF003Hex = '';
    _rawHex
      ..remove(AidexUuids.f001)
      ..remove(AidexUuids.f002)
      ..remove(AidexUuids.f003);
    final metadata = <String, String>{..._snapshot.metadata}
      ..remove('vendorPaired');
    _setSnapshot(_snapshot.copyWith(metadata: metadata));
  }

  Future<void> _refreshGattConnection(
    BleConnection priorConnection, {
    required Duration closeGap,
    required Duration postConnectSettle,
    required String statusText,
    required String logReason,
    required bool verifyPersistedBond,
  }) async {
    _throwIfDisconnectingDuringSetup();
    final activeConnection = _connection;
    if (activeConnection != null &&
        !identical(activeConnection, priorConnection)) {
      throw StateError('BLE connection changed during GATT refresh');
    }
    _setSnapshot(
      _snapshot.copyWith(stage: CgmSyncStage.bonding, statusText: statusText),
    );
    _emitLog(CgmLogLevel.debug, 'Refreshing GATT link $logReason');

    // Android vendors can retain a stale GATT client after a bond transition
    // or failed discovery. Cancel monitoring before this intentional
    // disconnect so it cannot be reported as a user-visible link loss.
    await _connectionStateSubscription?.cancel();
    _connectionStateSubscription = null;
    _throwIfDisconnectingDuringSetup();
    await priorConnection.disconnect();
    _connection = null;
    _connectionState = BleConnectionState.disconnected;

    _throwIfDisconnectingDuringSetup();
    await Future<void>.delayed(closeGap);
    _throwIfDisconnectingDuringSetup();
    final refreshedConnection = await _transport.connect(sensor.deviceId);
    _connection = refreshedConnection;
    _connectionState = BleConnectionState.connected;
    _throwIfDisconnectingDuringSetup();

    if (verifyPersistedBond && refreshedConnection.supportsBondLifecycle) {
      final refreshedBondState = await refreshedConnection.currentBondState();
      _throwIfDisconnectingDuringSetup();
      if (refreshedBondState != BleBondState.bonded) {
        throw BleFailure(
          kind: BleFailureKind.bondRejected,
          operation: BleOperation.bond,
          diagnosticCode: 'aidex.bond.not-persisted',
        );
      }
    }

    await Future<void>.delayed(postConnectSettle);
    _throwIfDisconnectingDuringSetup();
    if (verifyPersistedBond) {
      _monitorConnectionState();
    }
    _emitLog(CgmLogLevel.debug, 'GATT link refreshed $logReason');
  }

  void _throwIfDisconnectingDuringSetup() {
    if (_disconnecting) {
      throw const _SessionSetupCancelled();
    }
  }

  Future<void> _runInitialBackgroundSync() async {
    try {
      _emitLog(CgmLogLevel.debug, 'Syncing history');
      await _runQueued<void>(
        () => _syncHistoryInternal(includeRawHistory: false),
      );
    } catch (error, stackTrace) {
      _handleHistoryError(error, stackTrace);
    }
  }

  void _handleHistoryError(Object error, StackTrace stackTrace) {
    if (_linkIsActive) {
      _handleError(error, stackTrace, context: 'syncing history');
    }
  }

  Future<void> _refreshInternal() async {
    if (await _refreshBaseline() == null) return;
    await _refreshDiagnosticsInternal();
  }

  void _scheduleLiveRefresh([Duration delay = _liveRefreshInterval]) {
    _liveRefreshTimer?.cancel();
    if (!_linkIsActive) {
      return;
    }
    _liveRefreshTimer = Timer(delay, () {
      _liveRefreshTimer = null;
      if (!_linkIsActive) {
        return;
      }
      unawaited(
        _runQueued<void>(() async {
          // A timer already queued when disconnect began must drain quietly.
          if (!_linkIsActive) return;
          try {
            await _refreshLiveDataInternal();
          } catch (error) {
            _emitLog(
              CgmLogLevel.warning,
              'Live refresh failed (${error.runtimeType})',
            );
            _queueCatchUpSyncIfStale(reason: 'Live refresh failed');
          } finally {
            _scheduleLiveRefresh();
          }
        }, allowWhileDisconnecting: true),
      );
    });
  }

  // History owns the command queue until every page has arrived. Poll on that
  // same queue before the range request and between pages / retries, so live
  // data never waits for a multi-day download. Never overlap BLE requests.
  Future<void> _pollLiveDuringHistory() async {
    final last = _lastLivePollAt;
    if (last != null) {
      final elapsed = _clock().difference(last);
      if (!elapsed.isNegative && elapsed < _liveRefreshInterval) return;
    }
    try {
      await _refreshLiveDataInternal();
    } catch (error) {
      if (!_linkIsActive) rethrow;
      _emitLog(
        CgmLogLevel.warning,
        'Live refresh failed during history (${error.runtimeType})',
      );
    }
  }

  Future<void> _refreshLiveDataInternal() async {
    if (!_linkIsActive || _sessionKey == null || _sessionIv == null) {
      return;
    }

    _lastLivePollAt = _clock();
    try {
      if (_snapshot.health.malfunction || _awaitingFaultStatus) {
        await _checkSensorFault();
        if (!_linkIsActive ||
            _snapshot.health.malfunction ||
            _awaitingFaultStatus) {
          return;
        }
      }
      final response = await _sendVendorCommand(
        AidexVendorOpcode.getBroadcastData,
      );
      _consumeBroadcast(response);
      if (_snapshot.health.liveReadingRejected) await _checkSensorFault();
    } finally {
      // Timeouts and repeated old samples can also leave live data stale.
      _queueAutoUpdateRecheck();
    }
  }

  // A rejected vendor sample is not evidence of hardware failure. Check only
  // the standard CGM Status bit on a device advertising the matching feature.
  // This read never changes the session clock, pairing or activation state.
  Future<void> _checkSensorFault() async {
    if (!_supportsMalfunctionStatus ||
        !_linkIsActive ||
        _snapshot.stage != CgmSyncStage.ready ||
        (_warmupRemaining != null && !_awaitingFaultStatus)) {
      return;
    }
    final now = _clock();
    final last = _lastFaultCheck;
    if (last != null) {
      final elapsed = now.difference(last);
      if (!elapsed.isNegative && elapsed < _liveRefreshInterval) return;
    }
    _lastFaultCheck = now;
    final connection = _connection;
    AidexCgmStatus? status;
    _pendingMeasurements = {};
    try {
      final bytes = await _read(_characteristic(AidexUuids.status));
      if (!_linkIsActive ||
          !identical(connection, _connection) ||
          _snapshot.stage != CgmSyncStage.ready) {
        return;
      }
      status = _verifiedStatus(bytes);
      final waiting = _awaitingFaultStatus;
      final health = _checkedSensorHealth(status, _snapshot.health);
      if (!identical(health, _snapshot.health)) {
        _setSnapshot(_snapshot.copyWith(health: health));
      }
      // A delayed baseline may have left this link without any clock.
      // Only its first verified in-session status may establish one now.
      if (waiting &&
          !_awaitingFaultStatus &&
          _snapshot.sessionInfo.sessionStart == null &&
          status != null) {
        _reconcileSessionStartToElapsedClock(status.timeOffsetMinutes);
      }
    } catch (error) {
      if (_linkIsActive) {
        _emitLog(
          CgmLogLevel.warning,
          'CGM status unavailable (${error.runtimeType})',
        );
      }
    } finally {
      _releaseMeasurements(status);
    }
  }

  bool _validLiveMinute(int minute) {
    final lifetime = _snapshot.sessionInfo.expectedLifetimeMinutes;
    return minute >= 0 && (lifetime == null || minute <= lifetime);
  }

  AidexCgmStatus? _verifiedStatus(List<int> bytes) {
    if (bytes.length != 7) return null;
    final status = parseCgmStatus(bytes);
    if (status == null || !status.crcValid) return null;
    // A stopped status governs activation or retirement only. It cannot
    // supply a clock, even if its counter happens to be in range.
    if (status.sessionStopped) return status;
    final minute = status.timeOffsetMinutes;
    if (!_validLiveMinute(minute) ||
        minute < (_lastFaultStatusMinute ?? 0) ||
        minute < (_snapshot.sessionInfo.elapsedMinutes ?? 0)) {
      return null;
    }
    return status;
  }

  void _restoreFaultBoundary(AidexSessionStartInfo? start) {
    final serial = _snapshot.sessionInfo.serial.trim().toUpperCase();
    final identity = serial.isEmpty ? sensor.storageKey : serial;
    _faultIdentity = identity;
    final at = start?.crcValid == true
        ? start?.absoluteStart?.millisecondsSinceEpoch
        : null;
    _wearStartUtcMs = at != null && at > 0 && at <= 253402300799999 ? at : null;
    final cached = _faults[identity];
    final saved = sensor.metadata[_faultBoundaryField];
    if (_wearStartUtcMs == null && (saved != null || cached != null)) {
      // Do not replace the selected sensor's durable boundary with an
      // unverified wear. The next connection can read the identity again.
      throw StateError('Cannot verify the previous sensor session.');
    }
    int? floor;
    // Only a different, verified wear start can distinguish a new session.
    if (cached != null &&
        (cached.startUtcMs == null || cached.startUtcMs == _wearStartUtcMs)) {
      floor = cached.minute;
    }
    if (_wearStartUtcMs != null && saved != null && saved.length <= 128) {
      try {
        final value = jsonDecode(saved);
        if (value is Map<String, dynamic> &&
            value.length == 2 &&
            value.containsKey('startUtcMs') &&
            (value['startUtcMs'] == null ||
                (value['startUtcMs'] is int &&
                    value['startUtcMs'] == _wearStartUtcMs)) &&
            value['minute'] is int &&
            _validLiveMinute(value['minute'] as int)) {
          floor = math.max(floor ?? 0, value['minute'] as int);
          _sameSavedWear = value['startUtcMs'] != null;
        }
      } on FormatException {
        // Untrusted metadata is never evidence of a clear status or a reading.
      }
    }
    if (floor == null) return;
    _lastFaultStatusMinute = floor;
    _minimumLiveMinute = floor;
    _awaitingFaultStatus = true;
    _rememberFault(floor);
  }

  void _rememberFault(int minute) {
    _faultMinute = minute;
    final identity = _faultIdentity;
    if (identity != null) {
      _faults[identity] = (startUtcMs: _wearStartUtcMs, minute: minute);
    }
  }

  CgmHealthSnapshot _checkedSensorHealth(
    AidexCgmStatus? status,
    CgmHealthSnapshot health,
  ) {
    if (_awaitingFaultStatus &&
        (!_supportsMalfunctionStatus ||
            status == null ||
            status.sessionStopped ||
            status.timeOffsetMinutes < _faultMinute!)) {
      return health.copyWith(liveReadingRejected: true);
    }
    if (!_supportsMalfunctionStatus ||
        status == null ||
        status.sessionStopped) {
      return health;
    }
    final minute = status.timeOffsetMinutes;
    _lastFaultStatusMinute = minute;
    // Bluetooth GATT Specification Supplement 3.43.4.1, status bit 3.
    final fault = (status.sessionFlags & 0x08) != 0;
    if (!fault && !health.malfunction && !_awaitingFaultStatus) return health;
    _awaitingFaultStatus = false;
    _rememberFault(minute);
    // A clear status is not a sample. Keep pre-fault readings historical
    // until the sensor also confirms a reading at or after recovery.
    _minimumLiveMinute = math.max(_minimumLiveMinute ?? 0, minute);
    if (fault == health.malfunction && health.liveReadingRejected) {
      return health;
    }
    return health.copyWith(malfunction: fault, liveReadingRejected: true);
  }

  // A diagnostic read gets the same real-time reply as a scheduled poll.
  // Apply exactly the same checks without starting background work from
  // a diagnostic request or treating an old reply as recovery.
  void _consumeBroadcast(
    AidexVendorResponse response, {
    bool scheduleCatchUp = true,
  }) {
    if (!_linkIsActive ||
        _awaitingFaultStatus ||
        _snapshot.health.malfunction ||
        _snapshot.health.expired ||
        _snapshot.sessionInfo.sessionStopped) {
      return;
    }
    final broadcast = _activeDecoder.broadcast(response.payload);
    if (broadcast.status != 0x01 || broadcast.currentQualifier == null) {
      if (scheduleCatchUp) {
        _queueCatchUpSyncIfStale(
          reason: 'Vendor broadcast incomplete or failed',
        );
      }
      return;
    }
    final liveMinute = broadcast.timeOffsetMinutes;
    if (liveMinute != null && !_validLiveMinute(liveMinute)) return;
    final latestStoredOffset = _latestStoredOffset();
    if (!broadcast.isUsableGlucose ||
        liveMinute == null ||
        broadcast.currentGlucoseMgdl == null) {
      // A complete response proves contact, not a valid measurement.
      // Keep the last verified clock and value until a usable sample arrives.
      if (liveMinute != null &&
          liveMinute >= (_snapshot.sessionInfo.elapsedMinutes ?? 0) &&
          liveMinute >= (_minimumLiveMinute ?? 0)) {
        _minimumLiveMinute = liveMinute;
        if (!_snapshot.health.liveReadingRejected) {
          _setSnapshot(
            _snapshot.copyWith(
              health: _snapshot.health.copyWith(liveReadingRejected: true),
            ),
          );
        }
      }
      if (scheduleCatchUp &&
          liveMinute != null &&
          latestStoredOffset != null &&
          liveMinute > latestStoredOffset + 1) {
        _queueCatchUpSync(
          requestedStartOffset: latestStoredOffset + 1,
          reason: 'Vendor broadcast gap detected',
        );
      }
      if (scheduleCatchUp) {
        _queueCatchUpSyncIfStale(reason: 'Vendor broadcast not usable');
      }
      return;
    }

    final reading = CgmReading(
      valueMgdl: broadcast.currentGlucoseMgdl!,
      source: CgmRecordSource.broadcast,
      sensorMinute: liveMinute,
      rawValue: broadcast.currentGlucoseRawByte,
      qualifier: broadcast.currentQualifier,
    );
    if (_holdUntilStatus([reading])) return;
    _advanceElapsed(liveMinute);
    _applyLiveReading(reading);
    if (scheduleCatchUp) {
      _queueCatchUpSyncIfStale(
        reason: 'Latest reading is stale after live refresh',
      );
    }
  }

  void _monitorConnectionState() {
    final connection = _connection;
    if (connection == null) {
      return;
    }
    _connectionState = BleConnectionState.connected;
    _connectionStateSubscription?.cancel();
    _connectionStateSubscription = connection.connectionStates.listen(
      (state) {
        if (_disconnecting || !identical(_connection, connection)) {
          return;
        }
        _connectionState = state;
        if (state == BleConnectionState.disconnected) {
          _handleUnexpectedDisconnect();
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_connection, connection)) {
          _handleError(error, stackTrace, context: 'monitoring BLE connection');
        }
      },
    );
  }

  void _handleUnexpectedDisconnect() {
    if (_disconnecting || _snapshot.stage == CgmSyncStage.disconnected) {
      return;
    }
    final existingFailure = _snapshot.stage == CgmSyncStage.error
        ? BleFailure.fromMetadata(_snapshot.metadata)
        : null;
    final failure = existingFailure ?? _linkLostFailure;
    _connection = null;
    _connectionState = BleConnectionState.disconnected;
    _interruptVendorResponse();
    _liveRefreshTimer?.cancel();
    _liveRefreshTimer = null;
    _historyResumeTimer?.cancel();
    _historyResumeTimer = null;
    _liveCatchUpQueued = false;
    _emitLog(CgmLogLevel.warning, 'BLE link disconnected unexpectedly');
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.disconnected,
        statusText: 'Connection lost',
        historySync: _snapshot.historySync.copyWith(inProgress: false),
        metadata: <String, String>{
          ..._snapshot.metadata,
          ...failure.toMetadata(),
        },
        lastError: existingFailure == null
            ? 'BLE connection lost'
            : _snapshot.lastError,
      ),
    );
  }

  void _handleMeasurementNotification(List<int> bytes) {
    if ((_pendingMeasurements == null &&
            (_awaitingFaultStatus || _snapshot.health.malfunction)) ||
        _snapshot.health.expired ||
        _snapshot.sessionInfo.sessionStopped) {
      return;
    }
    final List<CgmReading> records;
    try {
      records = _activeDecoder
          .measurements(bytes)
          .where((reading) {
            final minute = reading.sensorMinute;
            return minute != null && _validLiveMinute(minute);
          })
          .toList(growable: false);
    } on Object {
      // A stream's onError does not catch exceptions from its data callback.
      // A malformed packet cannot become a reading or select another parser.
      _emitLog(CgmLogLevel.warning, 'Ignored undecodable measurement');
      return;
    }
    if (!_holdUntilStatus(records)) _acceptMeasurements(records);
  }

  // A sample at or after the warmup boundary does not certify completion.
  // Hold it for the scheduled status read. Advancing the counter here would
  // skip that read and could publish a value before a fault was visible.
  bool _holdUntilStatus(List<CgmReading> records) {
    final crossesWarmup =
        _warmupRemaining != null &&
        records.any(
          (r) => r.sensorMinute! >= _snapshot.sessionInfo.warmupMinutes,
        );
    if (crossesWarmup) _pendingMeasurements ??= {};
    final pending = _pendingMeasurements;
    if (pending == null) return false;
    for (final record in records) {
      // Bound the temporary buffer, even on a noisy or stalled link.
      if (pending.length == 8 && !pending.containsKey(record.sensorMinute)) {
        pending.remove(pending.keys.first);
      }
      pending[record.sensorMinute!] = record;
      if (!crossesWarmup && _snapshot.stage != CgmSyncStage.ready) {
        // The baseline may need one re-read if the notification is newer.
        _advanceElapsed(record.sensorMinute);
      }
    }
    return true;
  }

  void _releaseMeasurements(AidexCgmStatus? status) {
    final pending = _pendingMeasurements;
    _pendingMeasurements = null;
    if (pending == null ||
        pending.isEmpty ||
        !_linkIsActive ||
        status == null ||
        status.sessionStopped ||
        _snapshot.health.malfunction ||
        _snapshot.health.expired ||
        _awaitingFaultStatus) {
      return;
    }
    // A status predating a packet cannot clear it. Wait for another sample.
    final verified = pending.values
        .where((r) => r.sensorMinute! <= status.timeOffsetMinutes)
        .toList(growable: false);
    if (verified.isNotEmpty) _acceptMeasurements(verified);
  }

  void _acceptMeasurements(List<CgmReading> records) {
    final liveMinute = records
        .map((record) => record.sensorMinute)
        .whereType<int>()
        .fold<int?>(null, (latest, minute) {
          if (latest == null || minute > latest) {
            return minute;
          }
          return latest;
        });
    _advanceElapsed(liveMinute);
    for (final record in records) {
      _applyLiveReading(record);
    }
    _queueCatchUpSyncIfStale(
      reason: 'Latest reading is stale after measurement update',
    );
  }

  void _advanceElapsed(int? minute) {
    // Samples can arrive late. Never roll back the sensor's status counter.
    if (minute == null ||
        minute <= (_snapshot.sessionInfo.elapsedMinutes ?? -1)) {
      return;
    }
    _setSnapshot(
      _snapshot.copyWith(
        sessionInfo: _snapshot.sessionInfo.copyWith(elapsedMinutes: minute),
      ),
    );
  }

  void _applyLiveReading(CgmReading reading) {
    final resolved = _applyAbsoluteRecordedAt(reading);
    final minute = resolved.sensorMinute;
    if (minute == null) return;
    // Keep every confirmed sample even if the backfill takes several polls.
    // Only the contiguous coverage cursor can advance the next page request.
    _historyByMinute[minute] = resolved;
    _restoredMinutes.remove(minute);
    final coverage = _historyCoverageOffset;
    if (coverage != null && minute == coverage + 1) {
      _extendHistoryCoverage(minute);
    }
    final history = _sortedHistory(_historyByMinute);
    final minimum = _minimumLiveMinute;
    final at = resolved.recordedAt;
    final age = at == null ? null : _clock().difference(at);
    final timely = age != null && !age.isNegative && age <= _liveStaleThreshold;
    if (minimum != null &&
        _isLiveSample(resolved) &&
        (_faultMinute == null || timely) &&
        minute >= minimum &&
        minute >= (_snapshot.sessionInfo.elapsedMinutes ?? 0)) {
      _minimumLiveMinute = null;
      if (_faultMinute != null) {
        _faults.remove(_faultIdentity);
        _faultMinute = null;
      }
    }
    _setSnapshot(
      _snapshot.copyWith(
        latestReading: history.last,
        history: history,
        health: _snapshot.health.copyWith(
          liveReadingRejected: _minimumLiveMinute != null,
        ),
        historySync: _snapshot.historySync.copyWith(
          storedCount: history.length,
          latestStoredOffset: history.last.sensorMinute,
        ),
        metadata: <String, String>{
          ..._snapshot.metadata,
          'historyCount': history.length.toString(),
        },
      ),
    );
  }

  Future<void> _discoverServices() async {
    final services = await _requireConnection.discoverServices();
    // A post-bond discovery must fully replace pre-bond references. Android
    // may return different characteristic handles after encryption starts.
    final refreshedCharacteristics = <String, BleCharacteristicRef>{};
    var serialCount = 0;
    var bondServiceCount = 0;
    var ambiguousBondService = false;
    const identityFields = {
      AidexUuids.manufacturerName,
      AidexUuids.modelNumber,
      AidexUuids.serialNumber,
      AidexUuids.firmwareRevision,
      AidexUuids.hardwareRevision,
      AidexUuids.softwareRevision,
    };
    for (final service in services) {
      final serviceId = _standardUuid(service.uuid);
      if (serviceId == AidexUuids.bondManagementService) bondServiceCount++;
      for (final characteristic in service.characteristics) {
        final shortId = _standardUuid(characteristic.characteristicUuid);
        if (shortId == AidexUuids.bondManagementFeature ||
            shortId == AidexUuids.bondManagementControlPoint) {
          if (serviceId != AidexUuids.bondManagementService ||
              _standardUuid(characteristic.serviceUuid) != serviceId ||
              refreshedCharacteristics.containsKey(shortId)) {
            ambiguousBondService = true;
          }
          refreshedCharacteristics[shortId] = characteristic;
          continue;
        }
        if (identityFields.contains(shortId)) {
          if (serviceId != AidexUuids.deviceInfoService ||
              _standardUuid(characteristic.serviceUuid) != serviceId) {
            continue;
          }
          if (shortId == AidexUuids.serialNumber) serialCount++;
          if (refreshedCharacteristics.containsKey(shortId) &&
              _firmwareRouter != null) {
            throw _incompatibleRevision();
          }
          refreshedCharacteristics[shortId] = characteristic;
          continue;
        }
        refreshedCharacteristics[_normalizeUuid(
          characteristic.characteristicUuid,
        )] = characteristic.copyWith(
          serviceUuid: _normalizeUuid(service.uuid),
        );
      }
    }
    // An absent or ambiguous optional service must not block ordinary sync.
    // Never choose a destructive command target by discovery order.
    if (bondServiceCount != 1 || ambiguousBondService) {
      refreshedCharacteristics
        ..remove(AidexUuids.bondManagementFeature)
        ..remove(AidexUuids.bondManagementControlPoint);
    }
    _hasUniqueSerial = serialCount == 1;
    for (final uuid in <String>[
      AidexUuids.f001,
      AidexUuids.f002,
      AidexUuids.f005,
      AidexUuids.status,
      AidexUuids.sessionStart,
      AidexUuids.sessionRunTime,
      AidexUuids.specificOps,
      AidexUuids.racp,
      AidexUuids.measurement,
    ]) {
      if (!refreshedCharacteristics.containsKey(uuid)) {
        throw StateError('Missing required Aidex characteristic $uuid.');
      }
    }
    _characteristics
      ..clear()
      ..addAll(refreshedCharacteristics);
  }

  Future<void> _subscribeBeforeVendorPair(String attempt) async {
    await _attachNotification(
      AidexUuids.f001,
      _f001Notifications,
      step: AidexSubscribeStep.f001,
      attempt: attempt,
    );
    await _attachNotification(
      AidexUuids.f002,
      _f002Notifications,
      step: AidexSubscribeStep.f002,
      attempt: attempt,
    );
  }

  Future<void> _subscribeAfterVendorPair(String attempt) async {
    if (_characteristics.containsKey(AidexUuids.f003)) {
      await _attachNotification(
        AidexUuids.f003,
        _f003Notifications,
        step: AidexSubscribeStep.f003,
        attempt: attempt,
      );
    }
    await _attachNotification(
      AidexUuids.specificOps,
      _specificOpsNotifications,
      step: AidexSubscribeStep.specificOps,
      attempt: attempt,
    );
    await _attachNotification(
      AidexUuids.racp,
      _racpNotifications,
      step: AidexSubscribeStep.racp,
      attempt: attempt,
    );
    await _attachNotification(
      AidexUuids.measurement,
      _measurementNotifications,
      step: AidexSubscribeStep.measurement,
      attempt: attempt,
    );
  }

  Future<void> _attachNotification(
    String uuid,
    StreamController<List<int>> sink, {
    required String step,
    required String attempt,
  }) async {
    _setSubscriptionProgress(step: step, attempt: attempt);
    _emitLog(CgmLogLevel.debug, 'Subscribing to notification $step');
    _throwIfNotificationLinkDisconnected();
    final ref = _characteristic(uuid);
    final conn = _requireConnection;
    final stream = conn.notifications(ref);
    _notificationSubscriptions[uuid] = stream.listen(
      (bytes) {
        if (_disconnecting || !identical(_connection, conn)) {
          return;
        }
        _rawHex[uuid] = hexOf(bytes);
        if (!sink.isClosed) {
          sink.add(bytes);
        }
        if (uuid == AidexUuids.f003) {
          _lastF003Hex = hexOf(bytes);
        } else if (uuid == AidexUuids.measurement) {
          _handleMeasurementNotification(bytes);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_connection, conn)) {
          _handleError(
            error,
            stackTrace,
            context: 'receiving BLE notifications',
          );
        }
      },
    );
    await conn.setNotify(ref, true);
    _throwIfNotificationLinkDisconnected();
    await Future<void>.delayed(_timings.gattGap);
    _throwIfNotificationLinkDisconnected();
  }

  void _throwIfNotificationLinkDisconnected() {
    _throwIfDisconnectingDuringSetup();
    if (_connection == null ||
        _connectionState != BleConnectionState.connected) {
      throw BleFailure(
        kind: BleFailureKind.deviceDisconnected,
        operation: BleOperation.subscribe,
        diagnosticCode: 'aidex.subscribe.link-disconnected',
      );
    }
  }

  Future<void> _clearNotificationSubscriptions() async {
    for (final subscription in _notificationSubscriptions.values) {
      await subscription.cancel();
    }
    _notificationSubscriptions.clear();
  }

  Future<void> _pairVendor() async {
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.pairing,
        statusText: 'Running vendor pair handshake',
      ),
    );
    final prefetchedSerial = _snapshot.sessionInfo.serial.trim().toUpperCase();
    final serial =
        sensor.metadata['serial'] ??
        (prefetchedSerial.isEmpty ? null : prefetchedSerial) ??
        extractAidexSerial(sensor.displayName);
    if (serial.isEmpty) {
      throw StateError(
        'Cannot derive Aidex serial from ${sensor.displayName}.',
      );
    }
    final crypto = deriveAidexCrypto(serial);
    _sessionIv = crypto.iv;
    // Subscribe before the write so a fast response cannot be missed. A
    // rejected write or link loss must release this listener and its timer.
    final seed = Completer<List<int>>();
    _pendingPairSeed = seed;
    seed.future.ignore(); // The write may still be pending on disconnect.
    final subscription = _f001Notifications.stream.listen((bytes) {
      if (!seed.isCompleted) seed.complete(bytes);
    });
    try {
      await _write(_characteristic(AidexUuids.f001), crypto.secret);
      _rawVendorSeed = Uint8List.fromList(
        await seed.future.timeout(_timings.vendorPairTimeout),
      );
    } finally {
      _pendingPairSeed = null;
      await subscription.cancel();
    }
    _throwIfDisconnectingDuringSetup();
    final pairResponse = await _read(_characteristic(AidexUuids.f002));
    final pairResult = processVendorPairResponse(
      Uint8List.fromList(pairResponse),
      _rawVendorSeed!,
      crypto.iv,
    );
    if (pairResult == null) {
      throw StateError('Aidex vendor pair response failed CRC8 validation.');
    }
    _sessionKey = pairResult.sessionKey;
    _setSnapshot(
      _snapshot.copyWith(
        metadata: <String, String>{
          ..._snapshot.metadata,
          'vendorPaired': 'true',
        },
      ),
    );
    _emitLog(CgmLogLevel.info, 'Vendor session key established');
  }

  Future<AidexCgmStatus?> _refreshBaseline() async {
    _pendingMeasurements ??= {};
    AidexCgmStatus? status;
    try {
      status = await _readBaseline();
      return status;
    } finally {
      _releaseMeasurements(status);
    }
  }

  Future<AidexCgmStatus?> _readBaseline() async {
    // A refresh on an established link is not a second setup. Changing
    // stage here used to leave the dashboard stuck in syncing indefinitely.
    if (_snapshot.stage != CgmSyncStage.ready) {
      _setSnapshot(
        _snapshot.copyWith(
          stage: CgmSyncStage.syncing,
          statusText: 'Reading baseline characteristics',
        ),
      );
    }
    // The current GATT link has already supplied its identity. Pin the same
    // decoder for notifications, refreshes and all pages of history.
    final manufacturer = _snapshot.sessionInfo.manufacturer;
    final model = _snapshot.sessionInfo.model;
    final serial = _snapshot.sessionInfo.serial;
    final firmware = _snapshot.sessionInfo.firmware;
    final feature = await _read(_characteristic(AidexUuids.feature));
    var statusBytes = await _read(_characteristic(AidexUuids.status));
    final sessionStartBytes = await _read(
      _characteristic(AidexUuids.sessionStart),
    );
    final sessionRunTime = await _read(
      _characteristic(AidexUuids.sessionRunTime),
    );

    var parsedStatus = _verifiedStatus(statusBytes);
    if (parsedStatus == null &&
        _snapshot.stage == CgmSyncStage.syncing &&
        _snapshot.sessionInfo.elapsedMinutes != null &&
        _linkIsActive) {
      // Notifications are already enabled. A sample can overtake the
      // baseline during the other GATT reads. Retry only status once on
      // this link, without restarting setup or accepting a lower counter.
      statusBytes = await _read(_characteristic(AidexUuids.status));
      if (!_linkIsActive) throw _linkLostFailure;
      parsedStatus = _verifiedStatus(statusBytes);
      // An active measurement followed by a stopped report cannot authorize
      // a new session using the previously read start characteristic.
      if (parsedStatus?.sessionStopped == true) parsedStatus = null;
    }
    if (parsedStatus == null) {
      // Preserve an established clock, including its original timestamps.
      // On a new link no trustworthy activation or time decision is possible.
      if (_snapshot.stage == CgmSyncStage.ready) return null;
      throw StateError('Cannot verify the sensor status.');
    }
    // CGM Feature bit 6 advertises sensor malfunction detection.
    _supportsMalfunctionStatus =
        feature.length >= 4 && (feature.first & 0x40) != 0;

    _rawHex[AidexUuids.manufacturerName] = hexOf(utf8.encode(manufacturer));
    _rawHex[AidexUuids.modelNumber] = hexOf(utf8.encode(model));
    _rawHex[AidexUuids.serialNumber] = hexOf(utf8.encode(serial));
    _rawHex[AidexUuids.softwareRevision] = hexOf(utf8.encode(firmware));
    _rawHex[AidexUuids.feature] = hexOf(feature);
    _rawHex[AidexUuids.status] = hexOf(statusBytes);
    _rawHex[AidexUuids.sessionStart] = hexOf(sessionStartBytes);
    _rawHex[AidexUuids.sessionRunTime] = hexOf(sessionRunTime);

    final parsedSessionStart = parseSessionStart(sessionStartBytes);
    if (_snapshot.stage != CgmSyncStage.ready) {
      _restoreFaultBoundary(
        sessionStartBytes.length == 11 ? parsedSessionStart : null,
      );
      _resumedOrigin = _previousWearOrigin();
    }
    final beforeFault =
        _awaitingFaultStatus && parsedStatus.timeOffsetMinutes < _faultMinute!;
    final minute = parsedStatus.sessionStopped || beforeFault
        ? null
        : parsedStatus.timeOffsetMinutes;
    // Brand-new AiDEX sensors expose an all-zero session start together with
    // the stopped bit until the explicit Start Session exchange completes.
    // That is an activation-ready state, not an expired session. Avoid
    // publishing a terminal snapshot during this narrow initialization phase;
    // the controller would otherwise correctly archive it before activation.
    final activationRequired =
        parsedStatus.sessionStopped &&
        parsedSessionStart != null &&
        parsedSessionStart.isAllZero;
    final activationPending =
        activationRequired &&
        sensor.metadata[cgmAllowSessionActivationMetadataKey] == 'true';
    final stoppedExistingSession =
        parsedStatus.sessionStopped &&
        parsedSessionStart != null &&
        !parsedSessionStart.isAllZero;
    final sessionStopped = stoppedExistingSession;
    final sessionInfo = _snapshot.sessionInfo.copyWith(
      manufacturer: manufacturer,
      model: model,
      serial: serial,
      firmware: firmware,
      sessionStart: _snapshot.sessionInfo.sessionStart,
      sessionStartPayloadHex: hexOf(sessionStartBytes),
      elapsedMinutes: minute,
      sessionStopped: sessionStopped,
    );
    final health = _snapshot.health.copyWith(
      warningFlagsHex:
          '0x${parsedStatus.warningFlags.toRadixString(16).padLeft(2, '0')}',
      statusText: activationPending
          ? 'Awaiting activation'
          : activationRequired
          ? 'Activation required'
          : sessionStopped
          ? 'Session stopped'
          : parsedStatus.sessionStopped
          ? 'Session state unavailable'
          : 'Session active',
      expired: sessionStopped,
    );
    if (minute != null && _snapshot.stage != CgmSyncStage.ready) {
      _minimumLiveMinute = math.max(_minimumLiveMinute ?? 0, minute);
    }
    _setSnapshot(
      _snapshot.copyWith(
        sessionInfo: sessionInfo,
        health: _checkedSensorHealth(parsedStatus, health),
        metadata: <String, String>{
          ..._snapshot.metadata,
          'featureHex': hexOf(feature),
          'sessionRunTimeHex': hexOf(sessionRunTime),
        },
      ),
    );
    // Even a verified, increasing counter can lag the wall clock. Once
    // ready, keep the link's time origin fixed for every existing sample.
    if (_resumedOrigin != null && _snapshot.stage != CgmSyncStage.ready) {
      _applySessionStart(_resumedOrigin!, source: 'previous wear clock');
    } else if (minute != null && _snapshot.stage != CgmSyncStage.ready) {
      final gattStart = parsedSessionStart?.absoluteStart;
      if (gattStart != null) {
        _adoptSessionStartIfPlausible(gattStart, source: 'gatt');
      }
      _reconcileSessionStartToElapsedClock(minute);
    }
    return parsedStatus;
  }

  bool get _needsAutoUpdateRecheck =>
      _snapshot.stage == CgmSyncStage.ready &&
      !_snapshot.health.malfunction &&
      !_snapshot.sessionInfo.sessionStopped &&
      _warmupRemaining == null &&
      (_snapshot.health.liveReadingRejected ||
          !_isLiveSample(_snapshot.latestReading) ||
          _liveDataIsStale() ||
          _restoredMinutes.contains(_snapshot.latestReading?.sensorMinute));

  void _queueAutoUpdateRecheck() {
    final due = _autoUpdateRetryAt;
    if (due == null ||
        !_linkIsActive ||
        _clock().isBefore(due) ||
        !_needsAutoUpdateRecheck) {
      return;
    }
    // Drain the current poll and any ongoing history pages first. Only one
    // recheck can be queued, even when several polls arrive during a sync.
    _autoUpdateRetryAt = null;
    _autoUpdateRetriesLeft--;
    unawaited(
      _runQueued<void>(
        () => _ensureLiveUpdateConfiguration(recheck: true),
        allowWhileDisconnecting: true,
      ),
    );
  }

  Future<void> _ensureLiveUpdateConfiguration({bool recheck = false}) async {
    bool eligible() =>
        _linkIsActive &&
        !_snapshot.health.malfunction &&
        !_autoUpdateSetupClosed &&
        _snapshot.capabilities.supportsAutoUpdateControl &&
        (!recheck || _needsAutoUpdateRecheck);
    if (!eligible()) return;
    try {
      final enabled = await _getAutoUpdateStatusInternal();
      if (!eligible()) return;
      if (enabled == null) {
        _emitLog(CgmLogLevel.warning, 'Vendor auto-update status unavailable');
        return;
      }
      // Only an inconclusive read is retryable. A write can take effect even
      // if its response or verification is lost. Never resend it automatically.
      _autoUpdateSetupClosed = true;
      if (enabled) {
        _emitLog(CgmLogLevel.debug, 'Vendor auto-update already enabled');
        return;
      }
      await _setAutoUpdateStatusInternal(true);
      if (!_linkIsActive) return;
      if (await _getAutoUpdateStatusInternal() != true) {
        _emitLog(CgmLogLevel.warning, 'Could not verify vendor auto-update');
        return;
      }
      _emitLog(CgmLogLevel.info, 'Enabled vendor auto-update');
    } catch (error) {
      _emitLog(
        CgmLogLevel.warning,
        'Could not ensure vendor auto-update is enabled '
        '(${error.runtimeType})',
      );
    } finally {
      if (_autoUpdateRetriesLeft > 0 && eligible()) {
        _autoUpdateRetryAt = _clock().add(_liveRefreshInterval);
      }
    }
  }

  BleFailure _incompatibleRevision() => BleFailure(
    kind: BleFailureKind.unexpected,
    operation: BleOperation.read,
    diagnosticCode: aidexUnsupportedRevisionCode,
  );

  Future<String?> _readOptionalRevision(String uuid) async {
    final ref = _characteristics[uuid];
    if (ref == null) return null;
    // A present but unreadable firmware must never qualify as software-only.
    if (!ref.properties.read) {
      if (_firmwareRouter != null) throw _incompatibleRevision();
      return null;
    }
    try {
      return await _readIdentityText(uuid);
    } on Object {
      if (_firmwareRouter != null ||
          _disconnecting ||
          _connectionState != BleConnectionState.connected) {
        rethrow;
      }
      // Optional descriptors are display-only on the existing shared codec.
      return null;
    }
  }

  Future<String> _readIdentityText(String uuid) async {
    _throwIfDisconnectingDuringSetup();
    final ref = _characteristics[uuid];
    if (ref == null || !ref.properties.read) throw _incompatibleRevision();
    final bytes = await _read(ref);
    final end = bytes.indexOf(0);
    if (bytes.length > 128 ||
        (end >= 0 && bytes.skip(end).any((byte) => byte != 0))) {
      throw _incompatibleRevision();
    }
    final String text;
    try {
      text = utf8.decode(end < 0 ? bytes : bytes.take(end).toList());
    } on FormatException {
      throw _incompatibleRevision();
    }
    if (text.isEmpty ||
        text.trim() != text ||
        RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(text)) {
      throw _incompatibleRevision();
    }
    return text;
  }

  Future<void> _selectDecoderForLink() async {
    _setSetupPhase(AidexSetupPhase.identity);
    final router = _firmwareRouter;
    final readName = router == null ? _readUtf8 : _readIdentityText;
    final manufacturer = await readName(AidexUuids.manufacturerName);
    final model = await readName(AidexUuids.modelNumber);
    final serial = await _readUtf8(AidexUuids.serialNumber);
    final software = router == null
        ? parseFirmwareRevision(
            await _read(_characteristic(AidexUuids.softwareRevision)),
          )
        : await _readOptionalRevision(AidexUuids.softwareRevision) ?? '';
    final firmware = await _readOptionalRevision(AidexUuids.firmwareRevision);
    final hardware = await _readOptionalRevision(AidexUuids.hardwareRevision);
    _throwIfDisconnectingDuringSetup();
    final variant = CgmSensorVariant(
      protocolFamily: AidexDiscovery.driverId,
      source: CgmSensorVariantSource.deviceInformation,
      manufacturer: manufacturer.isEmpty ? null : manufacturer,
      model: model.isEmpty ? null : model,
      firmwareRevision: firmware,
      hardwareRevision: hardware,
      softwareRevision: software.isEmpty ? null : software,
    );
    _decoder = router == null
        ? const AidexReadingDecoder()
        : router.select(variant);
    if (_decoder == null) throw _incompatibleRevision();

    _rawHex[AidexUuids.manufacturerName] = hexOf(utf8.encode(manufacturer));
    _rawHex[AidexUuids.modelNumber] = hexOf(utf8.encode(model));
    _rawHex[AidexUuids.serialNumber] = hexOf(utf8.encode(serial));
    _rawHex[AidexUuids.softwareRevision] = hexOf(utf8.encode(software));

    _setSnapshot(
      _snapshot.copyWith(
        sessionInfo: _snapshot.sessionInfo.copyWith(
          manufacturer: manufacturer,
          model: model,
          serial: serial,
          // Preserve the legacy 2A28 display field on old archives.
          firmware: software,
          sensorVariant: variant,
        ),
        metadata: <String, String>{
          ..._snapshot.metadata,
          'serial': serial,
          'model': model,
          'firmware': software,
        },
      ),
    );
  }

  bool _requiresGattIdentityForVendorPair() {
    final metadataSerial = sensor.metadata['serial']?.trim() ?? '';
    if (metadataSerial.isNotEmpty) {
      return false;
    }
    final snapshotSerial = _snapshot.sessionInfo.serial.trim();
    if (snapshotSerial.isNotEmpty) {
      return false;
    }
    return extractAidexSerial(sensor.displayName).isEmpty;
  }

  void _requireBondTransferLink(BleConnection connection) {
    if (!_linkIsActive ||
        !identical(connection, _connection) ||
        _snapshot.stage != CgmSyncStage.ready) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    if (_sessionKey == null ||
        _sessionIv == null ||
        sensor.deviceId.isEmpty ||
        connection.deviceId.toUpperCase() != sensor.deviceId.toUpperCase()) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.linkNotAuthenticated,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
  }

  Future<void> _verifySensorBondReleaseIdentity() async {
    // On a host without OS bond inspection, require a fresh, unambiguous
    // Device Information serial matching the selected and authenticated peer.
    // A successful connection or a cached Bluetooth name alone is insufficient.
    const failure = CgmBondTransferException(
      CgmBondTransferFailureKind.linkNotAuthenticated,
      outcome: CgmBondTransferOutcome.notStarted,
    );
    final serial = extractAidexSerial(sensor.displayName);
    if (!_hasUniqueSerial ||
        !AidexDiscovery._transmitterName.hasMatch(sensor.displayName.trim()) ||
        sensor.metadata['serial'] != serial ||
        sensor.storageKey != 'serial:$serial' ||
        _snapshot.sessionInfo.serial.toUpperCase() != serial) {
      throw failure;
    }
    final String observed;
    try {
      observed = await _readIdentityText(AidexUuids.serialNumber);
    } catch (_, stackTrace) {
      Error.throwWithStackTrace(failure, stackTrace);
    }
    if (observed.toUpperCase() != serial) throw failure;
  }

  Future<void> _verifyLocalBond(BleConnection connection) async {
    BleBondState bondState;
    try {
      bondState = await connection.currentBondState();
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        const CgmBondTransferException(
          CgmBondTransferFailureKind.bondStateUnavailable,
          outcome: CgmBondTransferOutcome.notStarted,
        ),
        stackTrace,
      );
    }
    if (bondState != BleBondState.bonded) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondMissing,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
  }

  Future<
    ({
      BleConnection connection,
      BleCharacteristicRef controlPoint,
      CgmBondTransferPlan plan,
    })
  >
  _inspectBondTransferContext() async {
    final connection = _connection;
    if (connection == null) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.sessionNotReady,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    _requireBondTransferLink(connection);
    final manual = !connection.supportsBondLifecycle;
    if (manual &&
        (connection is! BleSensorBondRelease ||
            !connection.supportsSensorBondRelease)) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.unsupportedPlatform,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }
    final controlPoint =
        _characteristics[AidexUuids.bondManagementControlPoint];
    final featureRef = _characteristics[AidexUuids.bondManagementFeature];
    if (controlPoint == null ||
        featureRef == null ||
        !controlPoint.properties.write ||
        !featureRef.properties.read) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.serviceUnavailable,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }

    if (manual) {
      await _verifySensorBondReleaseIdentity();
    } else {
      await _verifyLocalBond(connection);
    }
    _requireBondTransferLink(connection);
    List<int> feature;
    try {
      feature = await _read(featureRef);
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        const CgmBondTransferException(
          CgmBondTransferFailureKind.featureUnavailable,
          outcome: CgmBondTransferOutcome.notStarted,
        ),
        stackTrace,
      );
    }
    _requireBondTransferLink(connection);
    final scope = parseAidexBondTransferFeature(feature).scope;
    final plan = CgmBondTransferPlan(scope, requiresManualCleanup: manual);
    return (connection: connection, controlPoint: controlPoint, plan: plan);
  }

  Future<CgmBondTransferPlan> _inspectBondTransferInternal() async {
    final context = await _inspectBondTransferContext();
    _emitLog(
      CgmLogLevel.info,
      context.plan.removesAllLeBonds
          ? 'Sensor transfer supports all-LE bond deletion'
          : 'Sensor transfer supports requesting-device LE bond deletion',
    );
    return context.plan;
  }

  Future<void> _executeBondTransferInternal(
    CgmBondTransferPlan expectedPlan, {
    required Future<void> Function() onSensorAccepted,
  }) async {
    final context = await _inspectBondTransferContext();
    _requireBondTransferLink(context.connection);
    if (context.plan != expectedPlan) {
      throw const CgmBondTransferException(
        CgmBondTransferFailureKind.featureChanged,
        outcome: CgmBondTransferOutcome.notStarted,
      );
    }

    _liveRefreshTimer?.cancel();
    _liveRefreshTimer = null;
    _historyResumeTimer?.cancel();
    _historyResumeTimer = null;
    _liveCatchUpQueued = false;
    _disconnecting = true;
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.bonding,
        statusText: 'Preparing sensor transfer',
        clearLastError: true,
        metadata: <String, String>{
          ..._snapshot.metadata,
          cgmBondTransferStateMetadataKey: 'requesting',
        }..remove(cgmBondTransferDiagnosticMetadataKey),
      ),
    );

    try {
      // Bluetooth BMS requires Write with Response. This irreversible write is
      // issued once; any missing response has an unknown outcome and is never
      // retried automatically.
      await _write(context.controlPoint, <int>[
        aidexBondTransferOpcode(expectedPlan),
      ], withoutResponse: false);
    } catch (error, stackTrace) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.sensorResponseUnknown,
        outcome: CgmBondTransferOutcome.unknown,
      );
      await _stopBondTransferLink(context.connection);
      _setBondTransferFailure(failure);
      Error.throwWithStackTrace(failure, stackTrace);
    }

    try {
      await onSensorAccepted();
    } catch (error, stackTrace) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.statePersistenceFailed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      );
      await _stopBondTransferLink(context.connection);
      _setBondTransferFailure(failure);
      Error.throwWithStackTrace(failure, stackTrace);
    }

    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.bonding,
        statusText: 'Disconnecting sensor',
        metadata: <String, String>{
          ..._snapshot.metadata,
          cgmBondTransferStateMetadataKey: 'sensor-accepted',
        },
      ),
    );
    await _cancelBondTransferListeners();

    try {
      // The BMS deletion takes effect only after the LE transport is inactive.
      await context.connection.disconnect();
    } catch (error, stackTrace) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.disconnectUnconfirmed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      );
      _setBondTransferFailure(failure);
      Error.throwWithStackTrace(failure, stackTrace);
    }
    _connection = null;
    _connectionState = BleConnectionState.disconnected;

    if (!expectedPlan.requiresManualCleanup) {
      await _removeAndVerifyLocalBond(context.connection);
    }
    _sessionKey = null;
    _sessionIv = null;
    _rawVendorSeed = null;
    _sensorPairedBeforeBond = false;
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.disconnected,
        statusText: expectedPlan.requiresManualCleanup
            ? 'Sensor disconnected. Check Bluetooth settings.'
            : 'Ready to pair with another device',
        clearLastError: true,
        metadata: <String, String>{
          ..._snapshot.metadata,
          cgmBondTransferStateMetadataKey: expectedPlan.requiresManualCleanup
              ? 'sensor-accepted'
              : 'complete',
        }..remove(cgmBondTransferDiagnosticMetadataKey),
      ),
    );
  }

  Future<void> _removeAndVerifyLocalBond(BleConnection connection) async {
    try {
      // The CGM profile permits local deletion only after the sensor accepted
      // its procedure and the requested transport is no longer active.
      await connection.removeBond();
    } catch (error, stackTrace) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondRemovalFailed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      );
      _setBondTransferFailure(failure);
      Error.throwWithStackTrace(failure, stackTrace);
    }

    BleBondState localBondState;
    try {
      localBondState = await connection.currentBondState();
    } catch (error, stackTrace) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondRemovalUnconfirmed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      );
      _setBondTransferFailure(failure);
      Error.throwWithStackTrace(failure, stackTrace);
    }
    if (localBondState != BleBondState.unbonded) {
      final failure = const CgmBondTransferException(
        CgmBondTransferFailureKind.localBondRemovalUnconfirmed,
        outcome: CgmBondTransferOutcome.sensorAccepted,
      );
      _setBondTransferFailure(failure);
      throw failure;
    }
  }

  Future<void> _cancelBondTransferListeners() async {
    try {
      await _connectionStateSubscription?.cancel();
    } catch (_) {
      _emitLog(CgmLogLevel.warning, 'Sensor transfer monitor cleanup failed');
    }
    _connectionStateSubscription = null;
    try {
      await _clearNotificationSubscriptions();
    } catch (_) {
      _emitLog(
        CgmLogLevel.warning,
        'Sensor transfer notification cleanup failed',
      );
    }
  }

  Future<void> _stopBondTransferLink(BleConnection connection) async {
    await _cancelBondTransferListeners();
    try {
      await connection.disconnect();
      if (identical(_connection, connection)) {
        _connection = null;
      }
      _connectionState = BleConnectionState.disconnected;
    } catch (_) {
      // The sensor-side outcome is already unknown. Keep the local bond and
      // report that terminal outcome instead of obscuring it with cleanup.
      _emitLog(
        CgmLogLevel.warning,
        'Sensor transfer cleanup disconnect failed',
      );
    }
  }

  void _setBondTransferFailure(CgmBondTransferException failure) {
    _emitLog(CgmLogLevel.error, failure.diagnosticCode);
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.error,
        statusText: 'Sensor transfer stopped',
        lastError: failure.userMessage,
        metadata: <String, String>{
          ..._snapshot.metadata,
          cgmBondTransferStateMetadataKey: switch (failure.outcome) {
            CgmBondTransferOutcome.notStarted => 'not-started',
            CgmBondTransferOutcome.unknown => 'unknown',
            CgmBondTransferOutcome.sensorAccepted => 'sensor-accepted',
          },
          cgmBondTransferDiagnosticMetadataKey: failure.diagnosticCode,
        },
      ),
    );
  }

  Future<void> _startSession() async {
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.activating,
        statusText: 'Starting sensor session',
      ),
    );
    final responseFuture = _specificOpsNotifications.stream.first.timeout(
      _timings.vendorCommandTimeout,
    );
    await _write(
      _characteristic(AidexUuids.specificOps),
      buildSpecificOpsRequest(0x1A),
    );
    final response = await responseFuture;
    if (response.length < 3 || response[0] != 0x1C || response[1] != 0x1A) {
      throw StateError('Unexpected Start Session response ${hexOf(response)}');
    }
    final status = response[2];
    if (status != 0x01 && status != 0x03) {
      throw StateError(
        'Start Session rejected with status 0x${status.toRadixString(16)}',
      );
    }
    await Future<void>.delayed(_timings.postStartSession);
    await _write(
      _characteristic(AidexUuids.sessionStart),
      buildAidexSessionStartPayload(_clock()),
    );
    await Future<void>.delayed(_timings.postSessionStartWrite);
    await _refreshBaseline();
  }

  Future<void> _syncHistoryInternal({
    required bool includeRawHistory,
    int? requestedStartOffset,
  }) async {
    if (!_linkIsActive) {
      throw _linkLostFailure;
    }
    final warmupRemaining = _warmupRemaining;
    if (warmupRemaining != null) {
      _liveCatchUpQueued = false;
      // Foreground refreshes must not keep postponing the status check.
      if (_historyResumeTimer != null) return;
      _emitLog(
        CgmLogLevel.debug,
        'Deferring Aidex history sync during sensor warmup',
      );
      _scheduleHistoryResume(
        startOffset: _normalizeResumeOffset(requestedStartOffset),
        reason: 'Aidex warmup in progress',
        delay: _warmupResumeDelay(warmupRemaining),
      );
      return;
    }
    _historyResumeTimer?.cancel();
    _historyResumeTimer = null;
    // A caller may be resuming from the highest saved minute. That minute
    // can be ahead of a gap and change again before a range retry completes.
    final saved = _latestStoredOffset();
    final resume = saved != null && requestedStartOffset == saved + 1
        ? null
        : requestedStartOffset;
    try {
      await _downloadHistory(
        requestedStartOffset: resume,
        includeRawHistory: includeRawHistory,
        rawStartOffset: requestedStartOffset,
      );
    } catch (_) {
      _liveCatchUpQueued = false;
      if (_snapshot.historySync.inProgress) {
        _setSnapshot(
          _snapshot.copyWith(
            historySync: _snapshot.historySync.copyWith(inProgress: false),
          ),
        );
      }
      if (_linkIsActive) _scheduleLiveRefresh();
      rethrow;
    }
  }

  Future<void> _downloadHistory({
    required int? requestedStartOffset,
    required bool includeRawHistory,
    required int? rawStartOffset,
  }) async {
    final shouldPreserveReadyStage = _snapshot.stage == CgmSyncStage.ready;
    _lastHistorySyncWithoutProgress = null;
    _setSnapshot(
      _snapshot.copyWith(
        stage: shouldPreserveReadyStage
            ? CgmSyncStage.ready
            : CgmSyncStage.syncing,
        statusText: 'Syncing Aidex history',
        // The previous page bounds do not describe this range check.
        historySync: CgmHistorySyncState(
          inProgress: true,
          storedCount: _historyByMinute.length,
          latestStoredOffset: _latestStoredOffset(),
          totalAvailable: _snapshot.historySync.totalAvailable,
          lastSyncAt: _snapshot.historySync.lastSyncAt,
        ),
      ),
    );
    AidexVendorResponse rangeResponse;
    try {
      rangeResponse = await _sendVendorCommandWithRetry(
        AidexVendorOpcode.getHistoryRange,
        context: 'Aidex history range',
      );
    } on TimeoutException catch (error) {
      final resumeFrom = _normalizeResumeOffset(requestedStartOffset);
      _pauseHistorySync(
        totalAvailable: _snapshot.historySync.totalAvailable,
        resumeFromOffset: resumeFrom,
      );
      _scheduleHistoryResume(
        startOffset: requestedStartOffset,
        reason: 'Aidex history range timed out',
      );
      _emitLog(
        CgmLogLevel.warning,
        'Aidex history range timed out (${error.runtimeType})',
      );
      if (includeRawHistory) rethrow;
      return;
    }
    final range = parseVendorRangePayload(rangeResponse.payload);
    if (range == null || range.status != 0x01) {
      throw StateError('Could not parse Aidex history range.');
    }
    // Restored caches can contain holes between valid vendor or live samples.
    // Only the contiguous prefix of the actual available range is known.
    if (_historyCoverageOffset == null &&
        range.count > 0 &&
        _historyByMinute.containsKey(range.lowIndex)) {
      _extendHistoryCoverage(range.lowIndex);
    }
    final previousOffset = _latestStoredOffset();
    final previousCoverage = _historyCoverageOffset;
    // A stored minute can be ahead of an unread gap or behind a page of
    // unusable samples. Resume routine requests from actual covered history.
    final restoredCount = _restoredMinutes
        .where((minute) => minute <= (previousCoverage ?? -1))
        .length;
    final plan = planVendorHistorySync(
      range: range,
      storedCount: restoredCount,
      latestStoredOffset: previousCoverage,
      requestedStartOffset:
          requestedStartOffset ??
          (restoredCount == 0 && previousCoverage != null
              ? previousCoverage + 1
              : null),
    );
    if (plan.shouldResetCache) {
      _historyByMinute.removeWhere(
        (minute, _) => _restoredMinutes.contains(minute),
      );
      _historyCoverageOffset = null;
    }
    if (range.count > 0) _restoredMinutes.clear();
    _setSnapshot(
      _snapshot.copyWith(
        historySync: _snapshot.historySync.copyWith(
          inProgress: true,
          totalAvailable: plan.totalAvailable,
          startIndex: plan.startIndex,
          targetIndex: plan.targetIndex,
          storedCount: _historyByMinute.length,
        ),
      ),
    );
    if (!plan.isAlreadyCurrent) {
      var nextIndex = plan.startIndex;
      while (nextIndex <= plan.targetIndex) {
        AidexVendorResponse pageResponse;
        try {
          pageResponse = await _sendVendorCommandWithRetry(
            AidexVendorOpcode.getHistories,
            payload: littleEndian16(nextIndex),
            context: 'Aidex history page',
          );
        } on TimeoutException catch (error) {
          _pauseHistorySync(
            totalAvailable: plan.totalAvailable,
            resumeFromOffset: nextIndex,
          );
          _scheduleHistoryResume(
            startOffset: nextIndex,
            reason: 'Aidex history page timed out',
          );
          _emitLog(
            CgmLogLevel.warning,
            'Aidex history page timed out after retries '
            '(${error.runtimeType})',
          );
          if (includeRawHistory) rethrow;
          return;
        }
        final page = _activeDecoder.history(
          pageResponse.payload,
          source: CgmRecordSource.vendor,
        );
        if (page == null || page.status != 0x01) {
          throw StateError(
            'Could not parse Aidex history page at index $nextIndex.',
          );
        }
        final afterPage = page.indexEcho + page.rawPairs.length;
        if (page.indexEcho > nextIndex || afterPage <= nextIndex) {
          // A successful but empty or replayed page is not coverage. Keep
          // the cursor at the missing minute and let live polling continue.
          _pauseHistorySync(
            totalAvailable: plan.totalAvailable,
            resumeFromOffset: nextIndex,
          );
          _scheduleHistoryResume(
            startOffset: nextIndex,
            reason: 'Aidex history page did not cover the requested minute',
            delay: _liveRefreshInterval,
          );
          if (includeRawHistory) {
            await _fetchRawHistoryInternal(
              requestedStartOffset: rawStartOffset,
            );
          }
          return;
        }
        _mergeHistory(_historyByMinute, page.records);
        final partialHistory = _sortedHistory(_historyByMinute);
        nextIndex = afterPage;
        final firstUncovered = math.max(
          range.lowIndex,
          (_historyCoverageOffset ?? -1) + 1,
        );
        final lastReturned = afterPage - 1;
        if (page.indexEcho <= firstUncovered &&
            lastReturned >= firstUncovered) {
          _extendHistoryCoverage(math.min(lastReturned, plan.targetIndex));
        }
        final partialLatest = partialHistory.lastOrNull;
        _setSnapshot(
          _snapshot.copyWith(
            latestReading: partialLatest,
            clearLatestReading: partialLatest == null,
            history: partialHistory,
            historySync: _snapshot.historySync.copyWith(
              inProgress: true,
              storedCount: _historyByMinute.length,
              latestStoredOffset: _latestStoredOffset(),
            ),
            metadata: <String, String>{
              ..._snapshot.metadata,
              'historyCount': _historyByMinute.length.toString(),
            },
          ),
        );
      }
    }
    if (includeRawHistory) {
      await _fetchRawHistoryInternal(requestedStartOffset: rawStartOffset);
    }
    final latestOffset = _latestStoredOffset();
    final latest = _historyByMinute[latestOffset];
    final completedAt = _clock();
    if (latestOffset == previousOffset &&
        _historyCoverageOffset == previousCoverage) {
      _lastHistorySyncWithoutProgress = completedAt;
    }
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.ready,
        statusText: latest == null
            ? 'History synced'
            : 'Latest ${latest.valueMgdl.toStringAsFixed(0)} mg/dL',
        latestReading: latest,
        clearLatestReading: latest == null,
        history: _sortedHistory(_historyByMinute),
        historySync: _snapshot.historySync.copyWith(
          inProgress: false,
          storedCount: _historyByMinute.length,
          totalAvailable: plan.totalAvailable,
          latestStoredOffset: latestOffset,
          lastSyncAt: completedAt,
        ),
        metadata: <String, String>{
          ..._snapshot.metadata,
          'historyCount': _historyByMinute.length.toString(),
        },
      ),
    );
    if (_liveDataIsStale()) {
      await _refreshVendorStartTimeInternal();
    }
    _liveCatchUpQueued = false;
    _scheduleLiveRefresh(Duration.zero);
  }

  Future<AidexVendorResponse> _sendVendorCommandWithRetry(
    AidexVendorOpcode opcode, {
    Uint8List? payload,
    required String context,
    int maxAttempts = _historyCommandMaxAttempts,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      await _pollLiveDuringHistory();
      try {
        return await _sendVendorCommand(opcode, payload: payload);
      } on TimeoutException catch (error, stackTrace) {
        if (!_linkIsActive) {
          throw _linkLostFailure;
        }
        lastError = error;
        lastStackTrace = stackTrace;
        final isLastAttempt = attempt >= maxAttempts;
        _emitLog(
          CgmLogLevel.warning,
          '$context timed out on attempt $attempt/$maxAttempts',
        );
        if (isLastAttempt) {
          break;
        }
        await Future<void>.delayed(
          Duration(milliseconds: _historyRetryDelay.inMilliseconds * attempt),
        );
      }
    }
    Error.throwWithStackTrace(lastError!, lastStackTrace!);
  }

  Future<List<CgmReading>> _fetchRawHistoryInternal({
    int? requestedStartOffset,
  }) async {
    await _pollLiveDuringHistory();
    final rangeResponse = await _sendVendorCommand(
      AidexVendorOpcode.getHistoryRange,
    );
    final range = parseVendorRangePayload(rangeResponse.payload);
    if (range == null || range.status != 0x01) {
      throw StateError('Could not parse Aidex raw history range.');
    }
    final startIndex = math.max(
      requestedStartOffset ?? range.lowIndex,
      range.lowIndex,
    );
    final targetIndex = range.lowIndex + range.count - 1;
    var nextIndex = startIndex;
    while (nextIndex <= targetIndex) {
      await _pollLiveDuringHistory();
      final pageResponse = await _sendVendorCommand(
        AidexVendorOpcode.getRawHistories,
        payload: littleEndian16(nextIndex),
      );
      final page = _activeDecoder.history(
        pageResponse.payload,
        source: CgmRecordSource.raw,
      );
      if (page == null || page.status != 0x01) {
        throw StateError(
          'Could not parse Aidex raw history page at index $nextIndex.',
        );
      }
      final afterPage = page.indexEcho + page.rawPairs.length;
      if (page.indexEcho > nextIndex || afterPage <= nextIndex) {
        throw StateError('Incomplete Aidex raw history page.');
      }
      _mergeHistory(_rawHistoryByMinute, page.records);
      nextIndex = afterPage;
    }
    final rawHistory = _sortedHistory(_rawHistoryByMinute);
    _setSnapshot(_snapshot.copyWith(rawHistory: rawHistory));
    return rawHistory;
  }

  Future<List<CgmCalibrationEntry>> _fetchCalibrationsInternal() async {
    final rangeResponse = await _sendVendorCommand(
      AidexVendorOpcode.getCalibrationRange,
    );
    final range = parseVendorRangePayload(rangeResponse.payload);
    if (range == null || range.status != 0x01) {
      return const <CgmCalibrationEntry>[];
    }
    final entries = <CgmCalibrationEntry>[];
    for (var index = range.lowIndex; index <= range.highIndex; index++) {
      final response = await _sendVendorCommand(
        AidexVendorOpcode.getCalibration,
        payload: littleEndian16(index),
      );
      if (response.payload.length < 3) {
        continue;
      }
      entries.add(
        CgmCalibrationEntry(index: index, payloadHex: hexOf(response.payload)),
      );
    }
    _setSnapshot(_snapshot.copyWith(calibrations: entries));
    return entries;
  }

  Future<void> _submitCalibrationInternal({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) async {
    final effectiveMinute =
        sensorMinute ??
        _sensorMinuteFromRecordedAt(recordedAt) ??
        _snapshot.sessionInfo.elapsedMinutes ??
        0;
    await _sendVendorCommand(
      AidexVendorOpcode.calibration,
      payload: Uint8List.fromList(<int>[
        ...littleEndian16(glucoseMgdl),
        ...littleEndian16(effectiveMinute),
      ]),
    );
    _emitLog(CgmLogLevel.info, 'Submitted calibration to sensor');
  }

  Future<AidexCommunicationIntervalState>
  _getCommunicationIntervalInternal() async {
    final responseFuture = _specificOpsNotifications.stream.first.timeout(
      _timings.vendorCommandTimeout,
    );
    await _write(
      _characteristic(AidexUuids.specificOps),
      buildSpecificOpsRequest(0x02),
    );
    final payload = await responseFuture;
    return AidexCommunicationIntervalState(
      current: parseSpecificOpsCommunicationIntervalGet(payload),
      normalized: parseSpecificOpsCommunicationIntervalGet(payload),
      responseHex: hexOf(payload),
    );
  }

  Future<AidexCommunicationIntervalState> _setCommunicationIntervalInternal(
    int interval,
  ) async {
    final responseFuture = _specificOpsNotifications.stream.first.timeout(
      _timings.vendorCommandTimeout,
    );
    await _write(
      _characteristic(AidexUuids.specificOps),
      buildSpecificOpsRequest(0x01, payload: <int>[interval & 0xFF]),
    );
    final payload = await responseFuture;
    return parseSpecificOpsCommunicationIntervalSet(payload);
  }

  Future<bool?> _getAutoUpdateStatusInternal() async {
    final response = await _sendVendorCommand(
      AidexVendorOpcode.getAutoUpdateStatus,
    );
    if (response.payload.isEmpty) {
      return null;
    }
    if (response.payload.length >= 2) {
      if (response.payload.first != 0x01) {
        return null;
      }
    }
    final flag = response.payload.length >= 2
        ? response.payload[1]
        : response.payload.first;
    return switch (flag) {
      0 => false,
      1 => true,
      _ => null,
    };
  }

  Future<void> _setAutoUpdateStatusInternal(bool enabled) async {
    await _sendVendorCommand(
      AidexVendorOpcode.setAutoUpdateStatus,
      payload: Uint8List.fromList(<int>[enabled ? 1 : 0]),
    );
  }

  Future<void> _setDynamicAdvertisementModeInternal(int mode) async {
    await _sendVendorCommand(
      AidexVendorOpcode.setDynamicAdvMode,
      payload: Uint8List.fromList(<int>[mode & 0xFF]),
    );
  }

  Future<List<CgmDiagnosticItem>> _fetchDeviceLogsInternal() async {
    final rangeResponse = await _sendVendorCommand(
      AidexVendorOpcode.getLogRange,
    );
    final range = parseVendorRangePayload(rangeResponse.payload);
    if (range == null || range.status != 0x01) {
      return const <CgmDiagnosticItem>[];
    }
    final items = <CgmDiagnosticItem>[];
    for (var index = range.lowIndex; index <= range.highIndex; index++) {
      final response = await _sendVendorCommand(
        AidexVendorOpcode.getLogs,
        payload: littleEndian16(index),
      );
      items.add(
        CgmDiagnosticItem(
          key: 'log-$index',
          title: 'Diagnostic Log $index',
          rawHex: hexOf(response.payload),
        ),
      );
    }
    return items;
  }

  Future<String> _fetchErrorLogsHexInternal() async {
    final response = await _sendVendorCommand(AidexVendorOpcode.getErrorLogs);
    return hexOf(response.payload);
  }

  Future<List<CgmDiagnosticItem>> _refreshDiagnosticsInternal() async {
    final diagnostics = <CgmDiagnosticItem>[];
    final pairState = await _read(_characteristic(AidexUuids.f005));
    final vendorDeviceInfo = await _sendVendorCommand(
      AidexVendorOpcode.getDeviceInfo,
    );
    final vendorBroadcast = await _sendVendorCommand(
      AidexVendorOpcode.getBroadcastData,
    );
    if (_snapshot.stage == CgmSyncStage.ready && _warmupRemaining == null) {
      _consumeBroadcast(vendorBroadcast, scheduleCatchUp: false);
    }
    final vendorStartTime = await _sendVendorCommand(
      AidexVendorOpcode.getStartTime,
    );
    final vendorSensorCheck = await _sendVendorCommand(
      AidexVendorOpcode.getSensorCheck,
      payload: Uint8List.fromList(const <int>[0x00]),
    );
    final vendorAutoUpdate = await _sendVendorCommand(
      AidexVendorOpcode.getAutoUpdateStatus,
    );
    final parsedVendorStartTime = parseVendorStartTimeResponse(
      vendorStartTime.payload,
    );
    final vendorStart = parsedVendorStartTime?.startTime;
    if (vendorStart != null) {
      _adoptSessionStartIfPlausible(vendorStart, source: 'vendor');
    }

    diagnostics.add(
      CgmDiagnosticItem(
        key: 'device-info',
        title: 'Device Information',
        fields: <String, String>{
          'manufacturer': _snapshot.sessionInfo.manufacturer,
          'model': _snapshot.sessionInfo.model,
          'serial': _snapshot.sessionInfo.serial,
          'firmware': _snapshot.sessionInfo.firmware,
        },
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'standard-cgm',
        title: 'Standard CGM Characteristics',
        fields: <String, String>{
          'featureHex': _rawHex[AidexUuids.feature] ?? '',
          'statusHex': _rawHex[AidexUuids.status] ?? '',
          'sessionStartHex': _rawHex[AidexUuids.sessionStart] ?? '',
          'sessionRunTimeHex': _rawHex[AidexUuids.sessionRunTime] ?? '',
        },
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-pair',
        title: 'Vendor Pair State',
        rawHex: hexOf(pairState),
        fields: <String, String>{'f003Hex': _lastF003Hex},
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-device-info',
        title: 'Vendor Device Info',
        rawHex: hexOf(vendorDeviceInfo.payload),
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-broadcast',
        title: 'Vendor Broadcast Data',
        rawHex: hexOf(vendorBroadcast.payload),
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-start-time',
        title: 'Vendor Start Time',
        rawHex: hexOf(vendorStartTime.payload),
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-sensor-check',
        title: 'Vendor Sensor Check',
        rawHex: hexOf(vendorSensorCheck.payload),
      ),
    );
    diagnostics.add(
      CgmDiagnosticItem(
        key: 'vendor-auto-update',
        title: 'Vendor Auto Update',
        rawHex: hexOf(vendorAutoUpdate.payload),
      ),
    );
    _setSnapshot(
      _snapshot.copyWith(
        diagnostics: diagnostics,
        health: _snapshot.health.copyWith(
          sensorCheckHex: hexOf(vendorSensorCheck.payload),
        ),
      ),
    );
    return diagnostics;
  }

  Future<AidexVendorResponse> _sendVendorCommand(
    AidexVendorOpcode opcode, {
    Uint8List? payload,
  }) async {
    final connection = _requireConnection;
    final sessionKey = _sessionKey;
    final sessionIv = _sessionIv;
    if (sessionKey == null || sessionIv == null) {
      throw StateError('Aidex vendor session is not ready.');
    }
    final commandPayload = payload ?? Uint8List(0);
    final completer = Completer<AidexVendorResponse>();
    _pendingVendorResponse = completer;
    // A disconnect or timeout can arrive while the native write is settling.
    // Observe early errors here and still propagate them to the caller below.
    completer.future.ignore();
    late final StreamSubscription<List<int>> subscription;
    Timer? timeout;
    _emitLog(
      CgmLogLevel.debug,
      'vendor -> F002 ${opcode.title} '
      'op=0x${opcode.code.toRadixString(16).padLeft(2, '0')} '
      'payloadBytes=${commandPayload.length}',
    );
    subscription = _f002Notifications.stream.listen((bytes) {
      final encrypted = Uint8List.fromList(bytes);
      _emitLog(
        CgmLogLevel.debug,
        'F002 encrypted update (${encrypted.length} bytes)',
      );
      final response = decryptVendorResponse(encrypted, sessionKey, sessionIv);
      if (response == null) {
        _emitLog(
          CgmLogLevel.warning,
          'Ignoring undecodable post-pair F002 update '
          '(${encrypted.length} bytes)',
        );
        return;
      }
      final responseOpcode = AidexVendorOpcode.fromCode(response.opcode);
      _emitLog(
        CgmLogLevel.debug,
        'vendor <- F002 ${responseOpcode?.title ?? 'unknown opcode'} '
        'op=0x${response.opcode.toRadixString(16).padLeft(2, '0')} '
        'payloadBytes=${response.payload.length}',
      );
      if (response.opcode != opcode.code) {
        _emitLog(
          CgmLogLevel.warning,
          'Ignoring post-pair F002 update while waiting for ${opcode.title}; '
          'got 0x${response.opcode.toRadixString(16).padLeft(2, '0')}',
        );
        return;
      }
      if (!completer.isCompleted) {
        completer.complete(response);
      }
    });
    timeout = Timer(_timings.vendorCommandTimeout, () {
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException('Timed out waiting for ${opcode.title}.'),
        );
      }
    });
    try {
      await _write(
        _characteristic(AidexUuids.f002),
        buildVendorCommand(
          opcode,
          sessionKey,
          sessionIv,
          payload: commandPayload,
        ),
        withoutResponse: true,
      );
      final response = await completer.future;
      await Future<void>.delayed(_timings.gattGap);
      if (_disconnecting || !identical(_connection, connection)) {
        throw _linkLostFailure;
      }
      return response;
    } finally {
      _pendingVendorResponse = null;
      timeout.cancel();
      await subscription.cancel();
    }
  }

  bool get _linkIsActive =>
      !_disconnecting &&
      _connection != null &&
      _connectionState == BleConnectionState.connected;

  BleFailure get _linkLostFailure => BleFailure(
    kind: BleFailureKind.deviceDisconnected,
    operation: BleOperation.connect,
    diagnosticCode: 'aidex.connection.disconnected',
  );

  void _interruptVendorResponse() {
    final seed = _pendingPairSeed;
    if (seed != null && !seed.isCompleted) {
      seed.completeError(_linkLostFailure);
    }
    final pending = _pendingVendorResponse;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(_linkLostFailure);
    }
  }

  BleConnection get _requireConnection {
    final conn = _connection;
    if (conn == null) {
      throw _linkLostFailure;
    }
    return conn;
  }

  Future<void> _write(
    BleCharacteristicRef ref,
    List<int> value, {
    bool withoutResponse = false,
  }) async {
    await _requireConnection.write(
      ref,
      value,
      withoutResponse: withoutResponse,
    );
    await Future<void>.delayed(_timings.gattGap);
  }

  Future<List<int>> _read(BleCharacteristicRef ref) async {
    final value = await _requireConnection.read(ref);
    await Future<void>.delayed(_timings.gattGap);
    return value;
  }

  Future<String> _readUtf8(String uuid) async {
    final bytes = await _read(_characteristic(uuid));
    return String.fromCharCodes(bytes.takeWhile((byte) => byte != 0)).trim();
  }

  BleCharacteristicRef _characteristic(String uuid) {
    final ref = _characteristics[_normalizeUuid(uuid)];
    if (ref == null) {
      throw StateError('Missing Aidex characteristic $uuid.');
    }
    return ref;
  }

  void _mergeHistory(
    Map<int, CgmReading> target,
    Iterable<CgmReading> records,
  ) {
    for (final record in records) {
      final minute = record.sensorMinute;
      if (minute == null) {
        continue;
      }
      if (record.isDisplayProvisional && _isLiveSample(target[minute])) {
        continue;
      }
      target[minute] = _applyAbsoluteRecordedAt(record);
    }
  }

  int? _latestStoredOffset() {
    if (_historyByMinute.isEmpty) {
      return null;
    }
    return _historyByMinute.keys.reduce(math.max);
  }

  void _extendHistoryCoverage(int throughMinute) {
    var covered = math.max(
      _historyCoverageOffset ?? throughMinute,
      throughMinute,
    );
    while (_historyByMinute.containsKey(covered + 1)) {
      covered++;
    }
    _historyCoverageOffset = covered;
  }

  bool _isLiveSample(CgmReading? reading) =>
      reading != null &&
      !reading.isDisplayProvisional &&
      (reading.source == CgmRecordSource.standard ||
          reading.source == CgmRecordSource.broadcast);

  DateTime? _latestRecordedAt() {
    return _snapshot.latestReading?.recordedAt;
  }

  Duration? get _warmupRemaining {
    final sessionInfo = _snapshot.sessionInfo;
    if (sessionInfo.sessionStopped || sessionInfo.warmupMinutes <= 0) {
      return null;
    }
    final elapsedMinutes = sessionInfo.elapsedMinutes;
    if (elapsedMinutes != null) {
      if (elapsedMinutes >= sessionInfo.warmupMinutes) {
        return null;
      }
      return Duration(minutes: sessionInfo.warmupMinutes - elapsedMinutes);
    }
    final sessionStart = sessionInfo.sessionStart;
    if (sessionStart != null) {
      final warmupEndsAt = sessionStart.add(
        Duration(minutes: sessionInfo.warmupMinutes),
      );
      final remaining = warmupEndsAt.difference(_clock());
      return remaining > Duration.zero ? remaining : null;
    }
    return null;
  }

  Duration _warmupResumeDelay(Duration remaining) {
    final pollInterval = _timings.warmupResumePollInterval;
    if (pollInterval <= Duration.zero || pollInterval >= remaining) {
      return remaining;
    }
    return pollInterval;
  }

  // A silent measurement channel and unusable broadcasts can leave the
  // setup counter frozen. Read only status on the existing command queue.
  // Never replay activation or reanchor timestamps on a warmup retry.
  Future<void> _refreshWarmupCounter() async {
    final connection = _connection;
    if (!_linkIsActive || _snapshot.stage != CgmSyncStage.ready) return;
    AidexCgmStatus? status;
    _pendingMeasurements ??= {};
    try {
      final bytes = await _read(_characteristic(AidexUuids.status));
      status = _verifiedStatus(bytes);
      if (!_linkIsActive ||
          !identical(_connection, connection) ||
          _snapshot.stage != CgmSyncStage.ready ||
          status == null ||
          status.sessionStopped) {
        return;
      }
      // Publish the status and counter together. The first post-warmup
      // poll must already see any malfunction reported by the sensor.
      _setSnapshot(
        _snapshot.copyWith(
          sessionInfo: _snapshot.sessionInfo.copyWith(
            elapsedMinutes: status.timeOffsetMinutes,
          ),
          health: _checkedSensorHealth(status, _snapshot.health),
        ),
      );
    } catch (error) {
      if (!_linkIsActive) rethrow;
      _emitLog(
        CgmLogLevel.warning,
        'Warmup status unavailable (${error.runtimeType})',
      );
    } finally {
      _releaseMeasurements(status);
    }
  }

  int? _latestKnownMinute() {
    final candidates = <int>[
      if (_snapshot.latestReading?.sensorMinute != null)
        _snapshot.latestReading!.sensorMinute!,
      if (_snapshot.sessionInfo.elapsedMinutes != null)
        _snapshot.sessionInfo.elapsedMinutes!,
      if (_latestStoredOffset() != null) _latestStoredOffset()!,
    ];
    if (candidates.isEmpty) {
      return null;
    }
    return candidates.reduce(math.max);
  }

  bool _liveDataIsStale([DateTime? reference]) {
    final now = reference ?? _clock();
    final latestReading = _snapshot.latestReading;
    if (latestReading == null) {
      return true;
    }
    final latestRecordedAt = _latestRecordedAt();
    if (latestRecordedAt != null &&
        now.difference(latestRecordedAt) > _liveStaleThreshold) {
      return true;
    }
    final latestMinute = latestReading.sensorMinute;
    final elapsedMinutes = _snapshot.sessionInfo.elapsedMinutes;
    if (latestMinute != null &&
        elapsedMinutes != null &&
        elapsedMinutes - latestMinute > _liveStaleThreshold.inMinutes) {
      return true;
    }
    return latestRecordedAt == null && latestMinute == null;
  }

  void _queueCatchUpSyncIfStale({required String reason}) {
    if (_liveDataIsStale() ||
        (_snapshot.latestReading?.sensorMinute ?? -1) >
            (_historyCoverageOffset ?? -1)) {
      _queueCatchUpSync(reason: reason);
    }
  }

  void _queueCatchUpSync({int? requestedStartOffset, required String reason}) {
    if (!_linkIsActive ||
        _snapshot.historySync.inProgress ||
        _liveCatchUpQueued) {
      return;
    }
    // Live polls must not replace a warmup check or a stalled page retry.
    if (_historyResumeTimer != null) return;
    // An empty or unchanged history pass immediately polls the broadcast.
    // If that also has no new data, wait for the regular live refresh before
    // requesting history again. Explicit sync and live notifications still work.
    final lastAttempt = _lastHistorySyncWithoutProgress;
    if (lastAttempt != null) {
      final elapsed = _clock().difference(lastAttempt);
      if (!elapsed.isNegative && elapsed < _liveRefreshInterval) {
        return;
      }
    }
    _liveCatchUpQueued = true;
    _emitLog(CgmLogLevel.info, '$reason; queuing catch-up history sync');
    unawaited(
      _runQueued<void>(() async {
        if (_warmupRemaining != null) {
          await _refreshWarmupCounter();
          if (!_linkIsActive || _snapshot.stage != CgmSyncStage.ready) {
            _liveCatchUpQueued = false;
            return;
          }
        }
        await _syncHistoryInternal(
          includeRawHistory: false,
          requestedStartOffset: requestedStartOffset,
        );
      }).catchError(_handleHistoryError),
    );
  }

  void _pauseHistorySync({
    required int totalAvailable,
    required int resumeFromOffset,
  }) {
    final partialHistory = _sortedHistory(_historyByMinute);
    final latest = partialHistory.lastOrNull;
    _liveCatchUpQueued = false;
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.ready,
        statusText: 'Connected',
        latestReading: latest,
        clearLatestReading: latest == null,
        history: partialHistory,
        historySync: _snapshot.historySync.copyWith(
          inProgress: false,
          retryPending: true,
          storedCount: _historyByMinute.length,
          totalAvailable: totalAvailable,
          latestStoredOffset: _latestStoredOffset(),
          startIndex: resumeFromOffset,
        ),
        metadata: <String, String>{
          ..._snapshot.metadata,
          'historyCount': _historyByMinute.length.toString(),
        },
      ),
    );
    _scheduleLiveRefresh(Duration.zero);
  }

  void _scheduleHistoryResume({
    required int? startOffset,
    required String reason,
    Duration delay = _historyResumeDelay,
  }) {
    if (!_linkIsActive) {
      return;
    }
    _historyResumeTimer?.cancel();
    _emitLog(CgmLogLevel.info, '$reason; scheduling history sync resume');
    _historyResumeTimer = Timer(delay, () {
      _historyResumeTimer = null;
      if (_disconnecting) {
        return;
      }
      _queueCatchUpSync(
        requestedStartOffset: startOffset,
        reason: 'Resuming Aidex history sync',
      );
    });
  }

  int _normalizeResumeOffset(int? requestedStartOffset) {
    final storedOffset = _historyCoverageOffset;
    if (requestedStartOffset != null && requestedStartOffset > 0) {
      return requestedStartOffset;
    }
    if (storedOffset != null) {
      return storedOffset + 1;
    }
    return 1;
  }

  Future<void> _refreshVendorStartTimeInternal() async {
    if (_disconnecting || _sessionKey == null || _sessionIv == null) {
      return;
    }
    final response = await _sendVendorCommand(AidexVendorOpcode.getStartTime);
    final parsed = parseVendorStartTimeResponse(response.payload);
    final startTime = parsed?.startTime;
    if (startTime != null) {
      _adoptSessionStartIfPlausible(startTime, source: 'vendor');
    }
  }

  // The sensor can return both a clear status and a sample from a minute
  // just after a fault, long after that minute actually passed. Preserve
  // this wear's established clock instead of aligning that minute to now.
  DateTime? _previousWearOrigin() {
    final wear = _wearStartUtcMs;
    if (wear == null) return null;
    final cached = _wearClocks[_faultIdentity];
    if (cached != null && cached.startUtcMs == wear) return cached.origin;

    final gatt = DateTime.fromMillisecondsSinceEpoch(wear, isUtc: true);
    final prior = _snapshot.latestReading;
    final minute = prior?.sensorMinute;
    final restored = minute == null || !_restoredMinutes.contains(minute)
        ? null
        : prior?.recordedAt?.subtract(Duration(minutes: minute));
    final raw = sensor.metadata['resumeOriginUtcMs'];
    final ms = raw != null && raw.length <= 15 ? int.tryParse(raw) : null;
    if (!_awaitingFaultStatus) {
      return ms == wear || restored?.isAtSameMomentAs(gatt) == true
          ? gatt
          : null;
    }

    // A failed first start CRC leaves the wear unknown, but the clock
    // inferred from its status still limits how recent a sample can be.
    // Only a known wear and corroborating history can move it later.
    bool earlier(DateTime at) =>
        at.isBefore(gatt) && gatt.difference(at) <= const Duration(days: 1);
    if (cached != null && cached.startUtcMs == null && earlier(cached.origin)) {
      return cached.origin;
    }
    if (ms != null && ms > 0 && ms <= 253402300799999) {
      final origin = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      if (earlier(origin) ||
          (_sameSavedWear && restored?.isAtSameMomentAs(origin) == true)) {
        return origin;
      }
    }
    return gatt;
  }

  DateTime? _sessionStartCandidateLatestDate(DateTime absoluteStart) {
    final latestMinute = _latestKnownMinute();
    if (latestMinute == null) {
      return null;
    }
    return absoluteStart.add(Duration(minutes: latestMinute));
  }

  bool _shouldAcceptSessionStartCandidate(DateTime absoluteStart) {
    final candidateLatest = _sessionStartCandidateLatestDate(absoluteStart);
    if (candidateLatest == null) {
      return true;
    }
    final deltaUs = candidateLatest.difference(_clock()).inMicroseconds.abs();
    return deltaUs <= _sessionStartTolerance.inMicroseconds;
  }

  Duration? _sessionStartCandidateLatestDrift(DateTime absoluteStart) {
    final candidateLatest = _sessionStartCandidateLatestDate(absoluteStart);
    if (candidateLatest == null) {
      return null;
    }
    return candidateLatest.difference(_clock()).abs();
  }

  void _adoptSessionStartIfPlausible(
    DateTime absoluteStart, {
    required String source,
  }) {
    // A diagnostic or history retry cannot re-date a stale sample either.
    if (_resumedOrigin != null || _snapshot.stage == CgmSyncStage.ready) return;
    if (!_shouldAcceptSessionStartCandidate(absoluteStart)) {
      _emitLog(
        CgmLogLevel.warning,
        'Rejected implausible $source session start',
      );
      return;
    }
    final existing = _snapshot.sessionInfo.sessionStart;
    if (existing != null && existing.isAtSameMomentAs(absoluteStart)) {
      return;
    }
    final existingDrift = existing == null
        ? null
        : _sessionStartCandidateLatestDrift(existing);
    final candidateDrift = _sessionStartCandidateLatestDrift(absoluteStart);
    if (existingDrift != null &&
        candidateDrift != null &&
        candidateDrift >= existingDrift - const Duration(minutes: 2)) {
      return;
    }
    _applySessionStart(absoluteStart, source: source);
  }

  List<CgmReading> _rebaseHistoryMap(Map<int, CgmReading> target) {
    if (target.isEmpty) {
      return const <CgmReading>[];
    }
    final rebased = <int, CgmReading>{};
    for (final entry in target.entries) {
      rebased[entry.key] = _applyAbsoluteRecordedAt(entry.value);
    }
    target
      ..clear()
      ..addAll(rebased);
    return _sortedHistory(target);
  }

  // Only a freshly read status counter can anchor the session to now.
  // Polls and historical packets may contain older or repeated minutes.
  void _reconcileSessionStartToElapsedClock(int? latestMinute) {
    if (latestMinute == null) {
      return;
    }
    final inferredStart = _clock().subtract(Duration(minutes: latestMinute));
    final existing = _snapshot.sessionInfo.sessionStart;
    if (existing == null) {
      _applySessionStart(inferredStart, source: 'status-clock');
      return;
    }
    final drift = _sessionStartCandidateLatestDrift(existing);
    if (drift == null ||
        drift < _sessionStartDriftCorrectionThreshold ||
        drift > _sessionStartDriftCorrectionLimit) {
      return;
    }
    _applySessionStart(inferredStart, source: 'status-clock');
  }

  void _applySessionStart(DateTime absoluteStart, {required String source}) {
    final existing = _snapshot.sessionInfo.sessionStart;
    if (existing != null && existing.isAtSameMomentAs(absoluteStart)) {
      return;
    }
    _setSnapshot(
      _snapshot.copyWith(
        sessionInfo: _snapshot.sessionInfo.copyWith(
          sessionStart: absoluteStart,
        ),
      ),
    );
    final rebasedHistory = _rebaseHistoryMap(_historyByMinute);
    final rebasedRawHistory = _rebaseHistoryMap(_rawHistoryByMinute);
    final latestReading = _snapshot.latestReading == null
        ? (rebasedHistory.isEmpty ? null : rebasedHistory.last)
        : _applyAbsoluteRecordedAt(_snapshot.latestReading!);
    _setSnapshot(
      _snapshot.copyWith(
        latestReading: latestReading,
        history: rebasedHistory,
        rawHistory: rebasedRawHistory,
      ),
    );
    _emitLog(CgmLogLevel.info, 'Adopted $source session start');
  }

  void _hydrateRestoredHistory() {
    final restoredHistory = _decodeRestoredHistory(
      sensor.metadata['resumeHistory'],
    );
    if (restoredHistory.isNotEmpty) {
      _mergeHistory(_historyByMinute, restoredHistory);
      _restoredMinutes.addAll(_historyByMinute.keys);
    }
    final restoredOffset = int.tryParse(sensor.metadata['resumeOffset'] ?? '');
    final restoredCount =
        int.tryParse(sensor.metadata['resumeCount'] ?? '') ??
        _historyByMinute.length;
    final sortedHistory = _sortedHistory(_historyByMinute);
    final latestStoredOffset = restoredOffset ?? _latestStoredOffset();
    if (restoredCount <= 0 && latestStoredOffset == null) {
      return;
    }
    _snapshot = _snapshot.copyWith(
      latestReading: sortedHistory.isEmpty ? null : sortedHistory.last,
      history: sortedHistory,
      historySync: _snapshot.historySync.copyWith(
        storedCount: math.max(restoredCount, _historyByMinute.length),
        latestStoredOffset: latestStoredOffset,
      ),
    );
  }

  List<CgmReading> _decodeRestoredHistory(String? encoded) {
    if (encoded == null || encoded.isEmpty) {
      return const <CgmReading>[];
    }
    final decoded = jsonDecode(encoded);
    if (decoded is! List<dynamic>) {
      return const <CgmReading>[];
    }
    return decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((value) => CgmReading.fromJson(Map<String, Object?>.from(value)))
        .where((reading) => reading.sensorMinute != null)
        .toList(growable: false);
  }

  CgmReading _applyAbsoluteRecordedAt(CgmReading reading) {
    final sessionStart = _snapshot.sessionInfo.sessionStart;
    final minute = reading.sensorMinute;
    if (sessionStart == null || minute == null) {
      return reading;
    }
    return reading.copyWith(
      recordedAt: sessionStart.add(Duration(minutes: minute)),
    );
  }

  List<CgmReading> _sortedHistory(Map<int, CgmReading> values) {
    final records = values.values.toList(growable: false);
    records.sort((left, right) {
      final leftMinute = left.sensorMinute ?? 0;
      final rightMinute = right.sensorMinute ?? 0;
      return leftMinute.compareTo(rightMinute);
    });
    return records;
  }

  int? _sensorMinuteFromRecordedAt(DateTime? recordedAt) {
    final sessionStart = _snapshot.sessionInfo.sessionStart;
    if (recordedAt == null || sessionStart == null) {
      return null;
    }
    return recordedAt.difference(sessionStart).inMinutes;
  }

  void _emitLog(CgmLogLevel level, String message) {
    // Keep diagnostics local to the app. Process and OS logs can be collected
    // outside OpenGlucose's retention controls.
    if (!_logController.isClosed) {
      _logController.add(
        CgmLogEntry(timestamp: _clock(), level: level, message: message),
      );
    }
  }

  void _setSnapshot(CgmSessionSnapshot snapshot) {
    final faultMinute = _faultMinute;
    final start = _wearStartUtcMs;
    // A bad start CRC must not make the next process forget the fault.
    // An explicit null keeps the floor without claiming a wear identity.
    final encoded = faultMinute == null
        ? null
        : jsonEncode({'startUtcMs': start, 'minute': faultMinute});
    if (snapshot.metadata[_faultBoundaryField] != encoded) {
      final metadata = Map<String, String>.of(snapshot.metadata)
        ..remove(_faultBoundaryField);
      if (encoded != null) metadata[_faultBoundaryField] = encoded;
      snapshot = snapshot.copyWith(metadata: metadata);
    }
    final isErrorSnapshot = snapshot.stage == CgmSyncStage.error;
    if (isErrorSnapshot) {
      _debugAidexSetupTrace('error-snapshot-set-start');
    }
    final shouldClearError =
        snapshot.lastError != null &&
        snapshot.stage != CgmSyncStage.error &&
        snapshot.stage != CgmSyncStage.disconnected;
    _snapshot = shouldClearError
        ? snapshot.copyWith(clearLastError: true)
        : snapshot;
    if (!_snapshotController.isClosed) {
      if (isErrorSnapshot) {
        _debugAidexSetupTrace('error-snapshot-broadcast-start');
      }
      _snapshotController.add(_snapshot);
      if (isErrorSnapshot) {
        _debugAidexSetupTrace('error-snapshot-broadcast-complete');
      }
    }
    if (isErrorSnapshot) {
      _debugAidexSetupTrace('error-snapshot-set-complete');
    }
  }

  void _setSetupPhase(String phase) {
    assert(AidexSetupPhase.values.contains(phase));
    final metadata = <String, String>{..._snapshot.metadata}
      ..[aidexSetupPhaseMetadataKey] = phase;
    if (phase != AidexSetupPhase.subscribe) {
      metadata
        ..remove(aidexSubscribeStepMetadataKey)
        ..remove(aidexSubscribeAttemptMetadataKey);
    }
    _setSnapshot(_snapshot.copyWith(metadata: metadata));
  }

  void _setSubscriptionProgress({
    required String step,
    required String attempt,
  }) {
    assert(AidexSubscribeStep.values.contains(step));
    assert(AidexSubscribeAttempt.values.contains(attempt));
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.bonding,
        statusText: 'Subscribing to notifications',
        metadata: <String, String>{
          ..._snapshot.metadata,
          aidexSetupPhaseMetadataKey: AidexSetupPhase.subscribe,
          aidexSubscribeStepMetadataKey: step,
          aidexSubscribeAttemptMetadataKey: attempt,
        },
      ),
    );
  }

  Future<T> _runQueued<T>(
    Future<T> Function() action, {
    bool allowWhileDisconnecting = false,
  }) {
    final completer = Completer<T>();
    _operationChain = _operationChain.catchError((Object _) {}).then((_) async {
      try {
        if (_disconnecting && !allowWhileDisconnecting) {
          throw StateError('Session is disconnecting');
        }
        final result = await action();
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    });
    return completer.future;
  }

  void _handleError(
    Object error,
    StackTrace stackTrace, {
    required String context,
  }) {
    if (_disconnecting) {
      return;
    }
    _historyResumeTimer?.cancel();
    _historyResumeTimer = null;
    _liveCatchUpQueued = false;
    final hasSpecificSessionFailure =
        _snapshot.stage == CgmSyncStage.error && _snapshot.lastError != null;
    final bleFailure = error is BleFailure
        ? error
        : context == 'initializing session' && !hasSpecificSessionFailure
        ? BleFailure(
            kind: BleFailureKind.unexpected,
            operation: BleOperation.connect,
            diagnosticCode: 'aidex.initialize.unexpected',
          )
        : null;
    final safeError = hasSpecificSessionFailure
        ? _snapshot.lastError!
        : bleFailure == null
        ? '$context failed (${error.runtimeType})'
        : 'Bluetooth setup could not be completed.';
    final diagnosticMessage = hasSpecificSessionFailure
        ? '$context failed (${error.runtimeType})'
        : bleFailure == null
        ? safeError
        : 'BLE ${bleFailure.operation.name} failed '
              '[${bleFailure.diagnosticCode}]';
    _emitLog(CgmLogLevel.error, diagnosticMessage);
    _setSnapshot(
      _snapshot.copyWith(
        stage: CgmSyncStage.error,
        statusText: 'Error',
        metadata: <String, String>{
          ..._snapshot.metadata,
          ...?bleFailure?.toMetadata(),
        },
        lastError: safeError,
      ),
    );
  }

  String _normalizeUuid(String uuid) => uuid.toUpperCase();

  String _standardUuid(String uuid) {
    final normalized = uuid.toUpperCase();
    if (normalized.startsWith('0000') &&
        (normalized.length == 8 ||
            (normalized.length == 36 &&
                normalized.endsWith('-0000-1000-8000-00805F9B34FB')))) {
      return normalized.substring(4, 8);
    }
    return normalized;
  }
}

class _SessionSetupCancelled implements Exception {
  const _SessionSetupCancelled();
}

class AidexUnsafeAdmin implements CgmUnsafeAdmin {
  AidexUnsafeAdmin._();

  AidexSession? _session;

  void attach(AidexSession session) {
    _session = session;
  }

  @override
  Set<CgmUnsafeOperation> get supportedOperations => const <CgmUnsafeOperation>{
    CgmUnsafeOperation.reset,
    CgmUnsafeOperation.shelfMode,
    CgmUnsafeOperation.clearStorage,
    CgmUnsafeOperation.factoryBiasTrim,
    CgmUnsafeOperation.factoryCurrentTrim,
  };

  @override
  Future<void> perform(CgmUnsafeOperation operation) async {
    final session = _session;
    if (session == null) {
      throw StateError('Aidex unsafe admin is not attached.');
    }
    await session._runQueued<void>(() async {
      switch (operation) {
        case CgmUnsafeOperation.reset:
          await session._sendVendorCommand(AidexVendorOpcode.reset);
        case CgmUnsafeOperation.shelfMode:
          await session._sendVendorCommand(AidexVendorOpcode.shelfMode);
        case CgmUnsafeOperation.unpair:
          throw UnsupportedError(
            'Use the confirmed sensor transfer flow to move a bond.',
          );
        case CgmUnsafeOperation.clearStorage:
          await session._sendVendorCommand(AidexVendorOpcode.clearStorage);
        case CgmUnsafeOperation.factoryBiasTrim:
        case CgmUnsafeOperation.factoryCurrentTrim:
          throw UnsupportedError('Use trim-specific Aidex unsafe APIs.');
      }
    });
  }

  Future<void> setGcBiasTrimming(int value) async {
    final session = _session;
    if (session == null) {
      throw StateError('Aidex unsafe admin is not attached.');
    }
    await session._runQueued<void>(() {
      return session._sendVendorCommand(
        AidexVendorOpcode.setGcBiasTrimming,
        payload: littleEndian16(value),
      );
    });
  }

  Future<void> setGcImeasTrimming({
    required int value,
    required int temperature,
  }) async {
    final session = _session;
    if (session == null) {
      throw StateError('Aidex unsafe admin is not attached.');
    }
    await session._runQueued<void>(() {
      return session._sendVendorCommand(
        AidexVendorOpcode.setGcImeasTrimming,
        payload: Uint8List.fromList(<int>[
          ...littleEndian16(value),
          ...littleEndian16(temperature),
        ]),
      );
    });
  }
}
