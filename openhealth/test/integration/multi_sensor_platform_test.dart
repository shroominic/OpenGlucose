import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/cgm_driver_registry.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/sensor_driver_policy.dart';
import 'package:openglucose/src/sensor_history_migration.dart';
import 'package:openglucose/src/sensor_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _other = 'synthetic';
const _profile = CgmSensorProfile<int>(
  protocolFamily: _other,
  source: CgmSensorVariantSource.deviceInformation,
  manufacturer: 'Fixture vendor',
  model: 'Test',
  region: 'fixture-market',
  firmwareRevision: '2.0',
  value: 5,
);
const _variant = CgmSensorVariant(
  protocolFamily: _other,
  source: CgmSensorVariantSource.deviceInformation,
  manufacturer: 'Fixture vendor',
  model: 'Test',
  region: 'fixture-market',
  firmwareRevision: '2.0',
);

final _router = CgmFirmwareRouter<int>(const [
  _profile,
  CgmSensorProfile(
    protocolFamily: _other,
    source: CgmSensorVariantSource.deviceInformation,
    manufacturer: 'Fixture vendor',
    model: 'Test',
    region: 'fixture-market',
    firmwareRevision: '2.1',
    value: 3,
  ),
]);

DiscoveredSensor _sensor(
  String id, {
  String device = 'same',
  String storageKey = 'serial:synthetic',
  bool history = false,
}) => DiscoveredSensor(
  driverId: id,
  deviceId: device,
  storageKey: storageKey,
  displayName: 'Synthetic sensor',
  rssi: -40,
  capabilities: CgmCapabilities(supportsHistory: history),
  metadata: const {
    'resumeHistory': 'forged',
    'resumeOffset': '123',
    'resumeCount': '4',
    cgmAllowSessionActivationMetadataKey: 'true',
  },
);

class _DelayedStore extends PreferencesHealthStateStore {
  _DelayedStore(super._preferences);
  final pending = Completer<void>();
  bool fail = false;

  @override
  Future<void> setString(String key, String value) async {
    if (key == 'openHealth.lastSensor') {
      await pending.future;
      if (fail) throw StateError('Synthetic failure');
    }
    await super.setString(key, value);
  }
}

class _Radio extends Fake implements BleTransport {
  int scans = 0;
  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    scans++;
    return Stream.fromIterable([
      for (final id in ['aidex', _other])
        BleScanResult(
          deviceId: 'same',
          deviceName: id,
          rssi: -40,
          serviceUuids: const ['F00D'],
        ),
    ]);
  }
}

class _Driver extends Fake implements CgmDriver {
  _Driver(this.driverId, this.start);
  @override
  final String driverId;
  final DateTime start;
  CgmSensorVariant? observed = _variant;
  CgmSyncStage stage = CgmSyncStage.ready;
  final connections = <DiscoveredSensor>[];
  late _Session session;
  CgmReading? next;
  CgmDriverRegistration registration({SensorDriverPolicy? policy}) =>
      CgmDriverRegistration(
        driver: this,
        scanServiceUuids: const ['F00D'],
        discover: (packet) => packet.deviceName == driverId
            ? _sensor(driverId, history: driverId == 'aidex')
            : null,
        policy:
            policy ??
            (driverId == 'aidex'
                ? SensorDriverPolicy.aidex
                : const SensorDriverPolicy()),
      );

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    connections.add(sensor);
    final cadence = _router.select(observed);
    if (driverId == _other && cadence == null) {
      throw UnsupportedCapabilityException('Unknown fixture variant');
    }
    final info = driverId == 'aidex'
        ? CgmSessionInfo(sessionStart: start)
        : CgmSessionInfo(
            sessionStart: start,
            warmupMinutes: 5,
            sampleIntervalMinutes: cadence,
            expectedLifetimeMinutes: 1440,
            sensorVariant: observed,
          );
    return session = _Session(sensor, info, next, stage);
  }
}

class _Session extends Fake implements CgmSession, CgmBondTransferSession {
  _Session(
    this.sensor,
    CgmSessionInfo info,
    CgmReading? next,
    CgmSyncStage stage,
  ) : currentSnapshot = CgmSessionSnapshot(
        sensor: sensor,
        capabilities: sensor.capabilities,
        stage: stage,
        statusText: 'Ready',
        sessionInfo: info,
        latestReading: next,
        history: sensor.capabilities.supportsHistory ? [?next] : const [],
        historySync: const CgmHistorySyncState(latestStoredOffset: 500),
      );

  @override
  final DiscoveredSensor sensor;
  @override
  CgmSessionSnapshot currentSnapshot;
  final _events = StreamController<CgmSessionSnapshot>.broadcast(sync: true);
  final offsets = <int?>[];
  int refreshes = 0;
  int transfers = 0;
  int unsupported = 0;
  @override
  Stream<CgmSessionSnapshot> get snapshots => _events.stream;
  @override
  Stream<CgmLogEntry> get logs => const Stream.empty();
  void send(CgmSessionSnapshot snapshot) {
    currentSnapshot = snapshot;
    _events.add(snapshot);
  }

  @override
  Future<void> disconnect() => _events.close();
  @override
  Future<void> refreshLiveData() async => refreshes++;
  @override
  Future<void> refresh() async => refreshes++;
  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) async => offsets.add(requestedStartOffset);
  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() async {
    unsupported++;
    return [];
  }

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() async {
    unsupported++;
    return [];
  }

  @override
  Future<CgmBondTransferPlan> inspectBondTransfer() async =>
      const CgmBondTransferPlan(CgmBondTransferScope.requestingDeviceLe);
  @override
  Future<void> executeBondTransfer(
    CgmBondTransferPlan plan, {
    required Future<void> Function() onSensorAccepted,
  }) async => transfers++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences preferences;
  late _Driver aidex;
  late _Driver other;
  late _Radio radio;
  late DateTime start;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    start = DateTime.now().subtract(const Duration(hours: 2));
    aidex = _Driver('aidex', start);
    other = _Driver(_other, start);
    radio = _Radio();
  });

  CgmReading sample(int minute) => CgmReading(
    source: CgmRecordSource.vendor,
    valueMgdl: 111,
    sensorMinute: minute,
    recordedAt: start.add(Duration(minutes: minute)),
  );

  Future<CgmAppController> open({
    bool includeOther = true,
    SensorDriverPolicy? policy,
    HealthStateStore? store,
    bool autoDispose = true,
  }) async {
    final controller = CgmAppController(
      preferences: preferences,
      healthStateStore: store,
      driver: CgmDriverRegistry(
        transport: radio,
        registrations: [
          aidex.registration(),
          if (includeOther) other.registration(policy: policy),
        ],
      ),
    );
    await controller.initialize();
    if (autoDispose) addTearDown(controller.dispose);
    return controller;
  }

  test(
    'save the newest verified timing and retry a failed metadata write',
    () async {
      final store = _DelayedStore(preferences);
      final controller = await open(store: store);
      await controller.connect(_sensor(_other));
      final current = other.session.currentSnapshot;
      void update(int minutes) {
        other.session.send(
          current.copyWith(
            sessionInfo: current.sessionInfo.copyWith(
              expectedLifetimeMinutes: minutes,
            ),
          ),
        );
      }

      int? storedLifetime() => restoreSessionInfo(
        (jsonDecode(store.getString('openHealth.lastSensor')!)
            as Map)['sessionInfo'],
      )?.expectedLifetimeMinutes;
      update(1500);
      store.pending.complete();
      await Future<void>.delayed(Duration.zero);
      expect(storedLifetime(), 1500);
      store.fail = true;
      update(1600);
      await Future<void>.delayed(Duration.zero);
      expect(storedLifetime(), 1500);
      store.fail = false;
      update(1600);
      await Future<void>.delayed(Duration.zero);
      expect(storedLifetime(), 1600);
      await controller.disconnect();
    },
  );

  test(
    'explicit lifetime expires on restart, unknown lifetime stays unknown',
    () async {
      final sensor = _sensor(_other);
      final past = DateTime.now().subtract(const Duration(days: 25));
      await preferences.setString(
        sensor.historyKey,
        jsonEncode([
          sample(
            7,
          ).copyWith(recordedAt: past.add(const Duration(minutes: 7))).toJson(),
        ]),
      );
      for (final lifetime in <int?>[null, 1440]) {
        await preferences.setString(
          'openHealth.lastSensor',
          jsonEncode({
            ...sensor.toJson(),
            'sessionInfo': storedSessionInfo(
              CgmSessionInfo(
                sessionStart: past,
                expectedLifetimeMinutes: lifetime,
                warmupMinutes: 5,
              ),
            ),
          }),
        );
        final controller = await open();
        if (lifetime == null) {
          expect(
            controller.snapshot?.sessionInfo.expectedLifetimeMinutes,
            isNull,
          );
          expect(controller.visibleHistory, hasLength(1));
          expect(controller.archivedSensors, isEmpty);
        } else {
          expect(controller.snapshot, isNull);
          final archive = controller.archivedSensors.single;
          expect(archive.endedAt, past.add(const Duration(days: 1)));
          expect(
            controller.displayReadingsForArchivedSensor(archive),
            hasLength(1),
          );
        }
      }
      expect(other.connections, isEmpty);
    },
  );

  test(
    'a failed setup cannot expose or archive pre-verification samples',
    () async {
      other.stage = CgmSyncStage.connecting;
      other.next = sample(119);
      final controller = await open();
      await controller.connect(_sensor(_other, history: true));
      expect(controller.visibleHistory, isEmpty);
      expect(controller.latestReading, isNull);
      other.session.send(
        other.session.currentSnapshot.copyWith(stage: CgmSyncStage.error),
      );
      expect(controller.readingsForTrends(), isEmpty);
      expect(controller.displayLatestReading, isNull);
      await controller.chooseAnotherSensor();
      expect(controller.archivedSensors, isEmpty);
      expect(preferences.getString('openHealth.lastSensor'), isNull);
      expect(preferences.getString(_sensor(_other).historyKey), isNull);
    },
  );

  test('a confirmed live-only sample survives immediate disposal', () async {
    other.next = sample(119);
    final controller = await open(autoDispose: false);
    await controller.connect(_sensor(_other));
    await Future<void>.delayed(Duration.zero);
    controller.dispose();
    final reopened = await open();
    expect(reopened.visibleHistory.single.sensorMinute, 119);
    expect(reopened.dashboardReading, isNull);
  });

  test(
    'one scan, matching IDs across brands, separate archives and capabilities',
    () async {
      final controller = await open();
      await controller.scan();
      expect(radio.scans, 1);
      expect(
        controller.sensors.map((s) => s.driverId),
        unorderedEquals(['aidex', _other]),
      );
      final first = controller.sensors.singleWhere(
        (s) => s.driverId == 'aidex',
      );
      final second = controller.sensors.singleWhere(
        (s) => s.driverId == _other,
      );
      expect(first.historyKey, 'openHealth.history.serial:synthetic');
      expect(second.historyKey, startsWith('openHealth.history.v2.'));
      final key = base64Url
          .encode(utf8.encode(jsonEncode([_other, second.storageKey])))
          .replaceAll('=', '');
      expect(second.transferKey, 'openHealth.bondTransfer.v2.$key');
      aidex.next = other.next = sample(119);
      await controller.connect(first);
      expect(controller.supportsNativeLiveUpdates, isTrue);
      expect(
        aidex.connections.single.metadata[cgmAllowSessionActivationMetadataKey],
        'true',
      );
      await controller.connect(second);
      expect(controller.supportsNativeLiveUpdates, isFalse);
      expect(controller.archivedSensors.single.driverId, 'aidex');
      expect(other.connections.single.metadata, {
        cgmAllowSessionActivationMetadataKey: 'false',
      });
      expect(controller.dashboardReading, isNotNull);
      await controller.ensureFreshData(force: true);
      await controller.sync();
      await controller.refreshHistory();
      await controller.refreshDiagnostics();
      await controller.loadCalibrations();
      expect(other.session.offsets, isEmpty);
      expect(other.session.unsupported, 0);
      expect(controller.allHistoricalReadings, hasLength(2));
      await controller.disconnect();
      final reopened = await open();
      expect(reopened.archivedSensors.map((s) => s.id).toSet(), hasLength(2));
      expect(reopened.allHistoricalReadings, hasLength(2));
      for (final archive in reopened.archivedSensors) {
        expect(
          reopened.readingsForArchivedSensor(archive).single.toJson(),
          sample(119).toJson(),
        );
      }
      await preferences.setString(first.transferKey, 'outcome-unknown');
      expect(reopened.sensorHasInterruptedTransfer(first), isTrue);
      expect(reopened.sensorHasInterruptedTransfer(second), isFalse);
      await reopened.connect(second);
      expect(other.connections, hasLength(2));
    },
  );

  test(
    'live-only retry before debounce, changed address and manual restart preserve history',
    () async {
      other.next = sample(7);
      final controller = await open();
      await controller.connect(_sensor(_other));
      other.next = null;
      await controller.connect(_sensor(_other, device: 'rotated'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.visibleHistory.single.sensorMinute, 7);
      expect(controller.dashboardReading, isNull);
      expect(other.connections.last.metadata, {
        cgmAllowSessionActivationMetadataKey: 'false',
      });
      expect(
        preferences.getString('openHealth.lastSensor'),
        isNot(contains('forged')),
      );
      expect(preferences.getString(_sensor(_other).historyKey), isNotNull);
      await controller.disconnect(clearSelection: false);
      final reopened = await open();
      await Future<void>.delayed(const Duration(milliseconds: 850));
      await reopened.ensureFreshData(force: true);
      expect(other.connections, hasLength(2));
      expect(reopened.connectionRequiresUserAction, isTrue);
      final restored = reopened.snapshot!;
      expect(restored.sensor.deviceId, 'rotated');
      expect(restored.sessionInfo.sampleIntervalMinutes, 5);
      expect(restored.sessionInfo.expectedLifetimeMinutes, 1440);
      expect(restored.sessionInfo.warmupMinutes, 5);
      expect(
        restored.sessionInfo.sensorVariant?.manufacturer,
        'Fixture vendor',
      );
      expect(_router.select(restored.sessionInfo.sensorVariant), isNull);
      expect(reopened.visibleHistory.single.sensorMinute, 7);
      // The sensor can be updated while the app is closed. Derive the new
      // protocol configuration from the link and preserve the same wear.
      other.observed = const CgmSensorVariant(
        protocolFamily: _other,
        source: CgmSensorVariantSource.deviceInformation,
        manufacturer: 'Fixture vendor',
        model: 'Test',
        region: 'fixture-market',
        firmwareRevision: '2.1',
      );
      await reopened.retryConnection();
      await Future<void>.delayed(Duration.zero);
      expect(other.connections, hasLength(3));
      expect(reopened.snapshot?.sessionInfo.sampleIntervalMinutes, 3);
      expect(reopened.visibleHistory.single.sensorMinute, 7);
      await reopened.disconnect();
      final archive = reopened.archivedSensors.single;
      expect(
        reopened.displayReadingsForArchivedSensor(archive).single.sensorMinute,
        7,
      );
      expect(archive.sessionInfo?.sensorVariant?.region, 'fixture-market');
    },
  );

  test('one reusable transmitter keeps two wear sessions separate', () async {
    final controller = await open();
    other.next = sample(119);
    await controller.connect(_sensor(_other, storageKey: 'wear-a'));
    other.next = sample(119).copyWith(valueMgdl: 126);
    await controller.connect(_sensor(_other, storageKey: 'wear-b'));
    expect(controller.visibleHistory.single.valueMgdl, 126);
    expect(
      controller
          .readingsForArchivedSensor(controller.archivedSensors.single)
          .single
          .valueMgdl,
      111,
    );
    expect(controller.dashboardReading, isNotNull);
    await controller.disconnect();
    expect((await open()).archivedSensors, hasLength(2));
  });

  test(
    'ignore mismatched stream data and invalidate a previously inspected transfer',
    () async {
      final controller = await open();
      other.next = sample(115);
      await controller.connect(_sensor(_other, history: true));
      final session = other.session;
      final plan = await controller.inspectSensorTransfer();
      final valid = session.currentSnapshot;
      session.send(
        valid.copyWith(
          sensor: _sensor('aidex'),
          history: [sample(116)],
          metadata: const {'activationRequired': 'true'},
        ),
      );
      expect(controller.dashboardReading, isNull);
      expect(controller.canMoveSensorToAnotherPhone, isFalse);
      await controller.ensureFreshData(force: true);
      await controller.sync();
      await controller.refreshHistory();
      await controller.refresh();
      expect(session.refreshes, 0);
      expect(session.offsets, isEmpty);
      session.send(valid);
      await expectLater(
        controller.moveSensorToAnotherPhone(plan),
        throwsA(isA<CgmBondTransferException>()),
      );
      expect(session.transfers, 0);
      expect(controller.visibleHistory.single.sensorMinute, 115);
      await controller.ensureFreshData(force: true);
      expect(session.offsets, [null]);
      await controller.disconnect();
    },
  );

  test(
    'driver opt-in permits reconnect without activation or AiDEX resume data',
    () async {
      final sensor = _sensor(_other, history: true);
      await preferences.setString(
        'openHealth.lastSensor',
        jsonEncode(sensor.toJson()),
      );
      await preferences.setString(
        sensor.historyKey,
        jsonEncode([sample(5).toJson()]),
      );
      final controller = await open(
        policy: const SensorDriverPolicy(automaticReconnect: true),
      );
      await Future<void>.delayed(const Duration(milliseconds: 850));
      expect(other.connections.single.metadata, {
        cgmAllowSessionActivationMetadataKey: 'false',
      });
      expect(controller.snapshot!.history.single.sensorMinute, 5);
      await controller.disconnect();
    },
  );

  test(
    'an unavailable driver is never contacted and its saved state survives a switch',
    () async {
      final absent = _sensor('unregistered');
      final raw = jsonEncode([sample(90).toJson()]);
      await preferences.setString(absent.historyKey, raw);
      await preferences.setString(
        'openHealth.lastSensor',
        jsonEncode(absent.toJson()),
      );
      final controller = await open(includeOther: false);
      expect(controller.snapshot, isNull);
      await controller.connect(absent);
      expect(aidex.connections, isEmpty);
      expect(preferences.getString(absent.historyKey), raw);
      await controller.connect(_sensor('aidex'));
      expect(controller.archivedSensors.single.driverId, 'unregistered');
      expect(
        preferences.getString(controller.archivedSensors.single.historyKey),
        raw,
      );
      await controller.disconnect();
    },
  );

  test(
    'a missing or unsupported firmware observation cannot qualify using saved metadata',
    () async {
      final controller = await open();
      other.observed = null;
      await controller.connect(_sensor(_other));
      expect(controller.snapshot?.stage, CgmSyncStage.error);
      expect(preferences.getString('openHealth.lastSensor'), isNull);
      other.observed = const CgmSensorVariant(
        protocolFamily: _other,
        source: CgmSensorVariantSource.deviceInformation,
        manufacturer: 'Fixture vendor',
        model: 'Test',
        region: 'fixture-market',
        firmwareRevision: 'unsupported',
      );
      await controller.retryConnection();
      expect(controller.snapshot?.stage, CgmSyncStage.error);
      expect(preferences.getString('openHealth.lastSensor'), isNull);
    },
  );

  test(
    'accept only the matching normalized development archive and leave raw state untouched',
    () async {
      final store = PreferencesHealthStateStore(preferences);
      final identity = encodedSensorStateIdentity('cbio', 'fixture');
      final key = 'openHealth.history.normalized.v1.$identity.archive.fixture';
      final row = {
        'driverId': 'cbio',
        'storageKey': 'fixture',
        'id': 'fixture',
        'historyKey': key,
        'readingCount': 1,
      };
      await store.setString(key, jsonEncode([sample(91).toJson()]));
      await store.setString('openHealth.sensorArchive', jsonEncode([row]));
      expect((await restoreSensorArchive(store)).single.historyKey, key);
      for (final bad in [
        {...row, 'id': 'other'},
        {...row, 'driverId': 'other'},
        {...row, 'storageKey': 'other'},
        {...row, 'historyKey': 'openHealth.history.raw.fixture'},
      ]) {
        await store.setString('openHealth.sensorArchive', jsonEncode([bad]));
        await expectLater(
          restoreSensorArchive(store),
          throwsA(isA<SensorHistoryRecoveryRequired>()),
        );
      }
      expect(store.getString(key), jsonEncode([sample(91).toJson()]));
    },
  );
}
