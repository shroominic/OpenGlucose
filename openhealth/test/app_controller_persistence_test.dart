import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/health_chart.dart';
import 'package:openglucose/src/health_chart_scope.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/ios_export_share.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/messaging/message_context_builder.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:openglucose/src/sensor_archive.dart';
import 'package:openglucose/src/sensor_state.dart';
import 'package:openglucose/src/session_presentation.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final verified in [true, false]) {
    test(
      'a fault boundary survives restart and clears on recovery (verified start: $verified)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        final store = _ControllableHealthStateStore();
        const boundaryField = 'faultBoundaryV1';
        final origin = DateTime.now().toUtc().subtract(
          const Duration(minutes: 83),
        );
        final boundary = jsonEncode({
          'startUtcMs': verified ? origin.millisecondsSinceEpoch : null,
          'minute': 83,
        });
        const originKey = 'resumeOriginUtcMs';
        final sensor = _testSensor(
          metadata: const {boundaryField: 'untrusted', originKey: '123'},
        );
        final ready = _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          sessionInfo: CgmSessionInfo(sessionStart: origin),
        );
        final fault = ready.copyWith(
          health: const CgmHealthSnapshot(malfunction: true),
          metadata: {boundaryField: boundary},
        );
        final first = _ControlledSession(ready);
        final second = _ControlledSession(fault);
        final driver = _ControlledDriver([
          first,
          second,
          _ControlledSession(ready),
        ]);
        addTearDown(driver.close);
        CgmAppController create() => CgmAppController(
          preferences: preferences,
          driver: driver,
          healthStateStore: store,
        );
        final original = create();
        await original.initialize();
        await original.connect(sensor);
        expect(
          driver.connectedSensors.single.metadata,
          isNot(contains(boundaryField)),
        );
        expect(
          driver.connectedSensors.single.metadata,
          isNot(contains(originKey)),
        );
        first.emit(fault);
        await _drainEventQueue();
        Map<String, dynamic> saved() =>
            jsonDecode(store.getString('openHealth.lastSensor')!)
                as Map<String, dynamic>;
        expect(saved()[boundaryField], boundary);
        expect(saved()['metadata'], isNot(contains(boundaryField)));
        expect(saved()['metadata'], isNot(contains(originKey)));
        original.dispose();

        final restored = create();
        addTearDown(restored.dispose);
        await restored.initialize();
        await restored.connect(sensor);
        expect(driver.connectedSensors.last.metadata[boundaryField], boundary);
        expect(
          driver.connectedSensors.last.metadata[originKey],
          origin.millisecondsSinceEpoch.toString(),
        );
        second.emit(ready);
        await _drainEventQueue();
        expect(saved(), isNot(contains(boundaryField)));
        await restored.connect(sensor);
        expect(
          driver.connectedSensors.last.metadata,
          isNot(contains(boundaryField)),
        );
        expect(
          driver.connectedSensors.last.metadata[originKey],
          origin.millisecondsSinceEpoch.toString(),
        );
      },
    );
  }

  test('rejects malformed or extended fault records', () {
    for (final value in [
      '{}',
      'invalid',
      '{"startUtcMs":1,"minute":-1}',
      '{"startUtcMs":1,"minute":21601}',
      '{"startUtcMs":0,"minute":1}',
      '{"wrong":null,"minute":1}',
      '{"startUtcMs":null,"minute":-1}',
      '{"startUtcMs":"null","minute":1}',
      '{"startUtcMs":1,"minute":1.5}',
      '{"startUtcMs":1,"minute":1,"other":1}',
    ]) {
      expect(validatedFaultBoundary(value), isNull);
    }
  });

  for (final language in ['en', 'zh']) {
    testWidgets('history recovery is readable and retryable in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(560, 270);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var retried = false;
      await tester.pumpWidget(
        StartupSplash(
          locale: Locale(language),
          error: const SensorHistoryRecoveryRequired(),
          onRetry: () => retried = true,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining(language == 'zh' ? '请勿卸载' : 'do not clear'),
        findsOneWidget,
      );
      expect(
        find.textContaining('SensorHistoryRecoveryRequired'),
        findsNothing,
      );
      final retry = find.byType(FilledButton);
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      expect(retried, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'dashboard waits for a confirmed minute past the restored cache',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor(metadata: const {'resumeOffset': '100'});
      final restored = _reading(
        valueMgdl: 110,
        sensorMinute: 100,
        recordedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
      final current = restored.copyWith(
        sensorMinute: 101,
        recordedAt: restored.recordedAt!.add(const Duration(minutes: 1)),
      );
      CgmSessionSnapshot snapshot(List<CgmReading> history) =>
          _testSnapshot(sensor, stage: CgmSyncStage.ready, history: history);
      final session = _ControlledSession(snapshot([restored]));
      final driver = _ControlledDriver([session]);
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.connect(sensor);
      expect(controller.visibleHistory, isNotEmpty);
      expect(controller.dashboardReading, isNull);
      for (final invalid in [
        current.copyWith(isDisplayProvisional: true),
        current.copyWith(source: CgmRecordSource.raw),
        current.copyWith(source: CgmRecordSource.calibration),
        current.copyWith(valueMgdl: 0),
      ]) {
        session.emit(snapshot([restored, invalid]));
        await _drainEventQueue();
        expect(controller.dashboardReading, isNull);
      }
      session.emit(snapshot([restored, current]));
      await _drainEventQueue();
      expect(controller.dashboardReading?.sensorMinute, 101);
      session.emit(
        snapshot([restored, current]).copyWith(
          health: const CgmHealthSnapshot(liveReadingRejected: true),
        ),
      );
      await _drainEventQueue();
      expect(controller.dashboardReading, isNull);
      expect(controller.visibleHistory.last.sensorMinute, 101);
      session.emit(snapshot([restored, current]));
      await _drainEventQueue();
      expect(controller.dashboardReading?.sensorMinute, 101);
      controller.dispose();
      await driver.close();
    },
  );

  test(
    'a replayed minute stays historical across disconnect and retry',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final now = DateTime.now();
      final restored = _reading(
        valueMgdl: 110,
        sensorMinute: 100,
        recordedAt: now.subtract(const Duration(minutes: 2)),
      );
      final current = restored.copyWith(
        sensorMinute: 101,
        recordedAt: now.subtract(const Duration(minutes: 1)),
      );
      CgmSessionSnapshot ready(CgmReading sample) =>
          _testSnapshot(sensor, stage: CgmSyncStage.ready, history: [sample]);
      final session = _ControlledSession(ready(restored));
      final next = _ControlledSession(ready(current));
      final driver = _ControlledDriver([session, next]);
      final store = _ControllableHealthStateStore();
      await store.setString(
        'openHealth.lastSensor',
        jsonEncode(sensor.toJson()),
      );
      await store.setString(
        'openHealth.history.${sensor.storageKey}',
        jsonEncode([restored.toJson()]),
      );
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: store,
        reconnectDelay: const Duration(days: 1),
      );
      await controller.initialize();
      expect(controller.dashboardReading, isNull);
      await controller.connect(sensor, allowSessionActivation: false);
      expect(driver.connectedSensors.single.metadata['resumeOffset'], isNull);
      expect(controller.visibleHistory, hasLength(1));
      expect(controller.dashboardReading, isNull);
      for (final invalid in [
        restored.copyWith(recordedAt: now),
        current.copyWith(isDisplayProvisional: true),
        current.copyWith(source: CgmRecordSource.raw),
        current.copyWith(source: CgmRecordSource.calibration),
        current.copyWith(valueMgdl: 0),
        current.copyWith(recordedAt: now.add(const Duration(minutes: 1))),
        current.copyWith(recordedAt: now.subtract(const Duration(minutes: 10))),
      ]) {
        session.emit(ready(invalid));
        expect(controller.dashboardReading, isNull);
      }
      session.emit(ready(current));
      expect(controller.dashboardReading, current);
      session.emit(ready(current).copyWith(stage: CgmSyncStage.disconnected));
      expect(controller.dashboardReading, isNull);
      session.emit(ready(current));
      expect(controller.dashboardReading, isNull);
      await controller.retryConnection();
      expect(controller.dashboardReading, isNull);
      final live = current.copyWith(sensorMinute: 102, recordedAt: now);
      next.emit(ready(live));
      expect(controller.dashboardReading, live);
      next.emit(
        ready(live).copyWith(health: const CgmHealthSnapshot(signalLost: true)),
      );
      expect(controller.dashboardReading, isNull);
      await controller.disconnect();
      expect(controller.dashboardReading, isNull);
      controller.dispose();
      await driver.close();
    },
  );

  test(
    'session resume offset takes precedence over a recent timestamp',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor(metadata: const {'resumeOffset': '100'});
      final sample = _reading(
        valueMgdl: 110,
        sensorMinute: 100,
        recordedAt: DateTime.now(),
      );
      final session = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.ready, history: [sample]),
      );
      final driver = _ControlledDriver([session]);
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.connect(sensor);
      expect(controller.dashboardReading, isNull);
      session.emit(
        session.currentSnapshot.copyWith(
          latestReading: sample.copyWith(sensorMinute: 101),
        ),
      );
      expect(controller.dashboardReading?.sensorMinute, 101);
      controller.dispose();
      await driver.close();
    },
  );

  test(
    'macOS menu bar follows only the current real session and display unit',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const channel = MethodChannel('com.openglucose.app/macos_status');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final recordedAt = DateTime.now().subtract(const Duration(minutes: 1));
      final ready = _testSnapshot(
        sensor,
        stage: CgmSyncStage.ready,
        history: [
          _reading(valueMgdl: 107, sensorMinute: 120, recordedAt: recordedAt),
        ],
      );
      final session = _ControlledSession(ready);
      final driver = _ControlledDriver([session]);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      expect(calls.single.arguments, isNull);
      await controller.connect(sensor);
      await _drainEventQueue();
      final expiry = recordedAt.add(const Duration(minutes: 10));
      expect(calls.last.arguments, {
        'text': '107 mg/dL',
        'recordedAtMs': recordedAt.millisecondsSinceEpoch,
        'expiresAtMs': expiry.millisecondsSinceEpoch,
      });
      await controller.updateDisplayPreferences(
        const DisplayPreferences(unit: GlucoseUnit.mmolL),
      );
      await _drainEventQueue();
      expect(calls.last.arguments, {
        'text': '5.9 mmol/L',
        'recordedAtMs': recordedAt.millisecondsSinceEpoch,
        'expiresAtMs': expiry.millisecondsSinceEpoch,
      });
      await controller.updateDisplayPreferences(
        const DisplayPreferences(
          unit: GlucoseUnit.mmolL,
          calibrationScale: 1.1,
        ),
      );
      await _drainEventQueue();
      expect(calls.last.arguments, {
        'text': '6.5 mmol/L · Adjusted',
        'recordedAtMs': recordedAt.millisecondsSinceEpoch,
        'expiresAtMs': expiry.millisecondsSinceEpoch,
      });
      for (final (language, number, marker) in const [
        (AppLanguage.simplifiedChinese, '6.5', '已调整'),
        (AppLanguage.spanish, '6,5', 'Ajustado'),
        (AppLanguage.german, '6,5', 'Angepasst'),
        (AppLanguage.french, '6,5', 'Ajusté'),
      ]) {
        await controller.updateAppLanguage(language);
        await _drainEventQueue();
        expect(calls.last.arguments, {
          'text': '$number mmol/L · $marker',
          'recordedAtMs': recordedAt.millisecondsSinceEpoch,
          'expiresAtMs': expiry.millisecondsSinceEpoch,
        });
      }
      session.emit(
        ready.copyWith(stage: CgmSyncStage.error, lastError: 'test'),
      );
      await _drainEventQueue();
      expect(calls.last.arguments, isNull);
      session.emit(ready);
      await _drainEventQueue();
      expect(calls.last.arguments, isNull);
      final refreshed = ready.copyWith(
        latestReading: ready.latestReading!.copyWith(
          sensorMinute: 121,
          recordedAt: DateTime.now(),
        ),
      );
      session.emit(refreshed);
      await _drainEventQueue();
      expect(calls.last.arguments, isNotNull);
      final other = DiscoveredSensor(
        driverId: sensor.driverId,
        deviceId: 'other-fixture',
        displayName: sensor.displayName,
        storageKey: sensor.storageKey,
        rssi: sensor.rssi,
        capabilities: sensor.capabilities,
      );
      session.emit(refreshed.copyWith(sensor: other));
      await _drainEventQueue();
      expect(calls.last.arguments, isNull);
      expect(controller.dashboardReading, isNull);
      session.emit(refreshed);
      await _drainEventQueue();
      final teardown = controller.disconnect();
      // Clear before awaiting Bluetooth or archive teardown.
      await _drainEventQueue();
      expect(calls.last.arguments, isNull);
      await teardown;
      controller.dispose();
      await driver.close();

      calls.clear();
      final pendingConnect = Completer<void>();
      final delayedDriver = _ControlledDriver(
        [_ControlledSession(ready)],
        waitForConnection: pendingConnect.future,
      );
      final delayed = CgmAppController(
        preferences: preferences,
        driver: delayedDriver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await delayed.initialize();
      final connecting = delayed.connect(sensor);
      await _drainEventQueue();
      expect(delayedDriver.connectedSensors, hasLength(1));
      await delayed.disconnect();
      pendingConnect.complete();
      await connecting;
      await _drainEventQueue();
      expect(calls.map((call) => call.arguments), everyElement(isNull));
      await delayed.disconnect();
      delayed.dispose();
      await delayedDriver.close();

      calls.clear();
      final demo = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
        healthStateStore: _ControllableHealthStateStore(),
      );
      await demo.initialize();
      await demo.connect(MockScenarioCatalog.sensor);
      await _drainEventQueue();
      expect(demo.snapshot?.latestReading, isNotNull);
      expect(calls.map((call) => call.arguments), everyElement(isNull));
      expect(calls.map((call) => call.method), everyElement('setReading'));
      await demo.disconnect();
      demo.dispose();
    },
  );

  test(
    'live-notification glucose consent stays explicit and reversible',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: _ProductionTestDriver(),
        healthStateStore: _ControllableHealthStateStore(),
      );

      await controller.initialize();

      expect(controller.sensitiveLiveActivityContentEnabled, isFalse);
      expect(
        await controller.updateSensitiveLiveActivityContent(enabled: true),
        isTrue,
      );
      expect(controller.sensitiveLiveActivityContentEnabled, isTrue);
      expect(
        await controller.updateSensitiveLiveActivityContent(enabled: false),
        isTrue,
      );
      expect(controller.sensitiveLiveActivityContentEnabled, isFalse);

      controller.dispose();
    },
  );

  test('failed live-notification publish rolls consent back closed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final nativeWrites = <bool>[];
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ProductionTestDriver(),
      healthStateStore: _ControllableHealthStateStore(),
      liveActivityPrivacySetter: ({required enabled}) async {
        nativeWrites.add(enabled);
      },
      liveActivityPrivacyRefresh: () async {
        throw StateError('simulated publish failure');
      },
    );

    await controller.initialize();

    expect(
      await controller.updateSensitiveLiveActivityContent(enabled: true),
      isFalse,
    );
    expect(nativeWrites, <bool>[true, false]);
    expect(controller.sensitiveLiveActivityContentEnabled, isFalse);
    expect(controller.liveActivityPrivacyUpdateInFlight, isFalse);
    expect(
      controller.lastError,
      'Could not update lock-screen privacy. Sensitive values remain hidden.',
    );

    controller.dispose();
  });

  test('failed redacted refresh keeps withdrawn consent disabled', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final nativeWrites = <bool>[];
    var failRefresh = false;
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ProductionTestDriver(),
      healthStateStore: _ControllableHealthStateStore(),
      liveActivityPrivacySetter: ({required enabled}) async {
        nativeWrites.add(enabled);
      },
      liveActivityPrivacyRefresh: () async {
        if (failRefresh) {
          throw StateError('simulated redacted refresh failure');
        }
      },
    );

    await controller.initialize();
    expect(
      await controller.updateSensitiveLiveActivityContent(enabled: true),
      isTrue,
    );
    failRefresh = true;

    expect(
      await controller.updateSensitiveLiveActivityContent(enabled: false),
      isFalse,
    );
    expect(nativeWrites, <bool>[true, false]);
    expect(controller.sensitiveLiveActivityContentEnabled, isFalse);

    controller.dispose();
  });

  test('failed native withdrawal still fails closed in Flutter', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    var nativeEnabled = false;
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ProductionTestDriver(),
      healthStateStore: _ControllableHealthStateStore(),
      liveActivityPrivacySetter: ({required enabled}) async {
        if (!enabled) {
          throw StateError('simulated withdrawal persistence failure');
        }
        nativeEnabled = enabled;
      },
      liveActivityPrivacyRefresh: () async {},
    );

    await controller.initialize();
    expect(
      await controller.updateSensitiveLiveActivityContent(enabled: true),
      isTrue,
    );
    expect(nativeEnabled, isTrue);
    expect(controller.sensitiveLiveActivityContentEnabled, isTrue);

    expect(
      await controller.updateSensitiveLiveActivityContent(enabled: false),
      isFalse,
    );
    expect(controller.sensitiveLiveActivityContentEnabled, isFalse);
    expect(controller.liveActivityPrivacyUpdateInFlight, isFalse);

    controller.dispose();
  });

  test('does not persist an unverified sensor selection', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.connecting),
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final store = _ControllableHealthStateStore();
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: store,
    );

    await controller.initialize();
    await controller.connect(sensor);
    await _drainEventQueue();

    expect(store.getString('openHealth.lastSensor'), isNull);
    expect(
      driver
          .connectedSensors
          .single
          .metadata[cgmAllowSessionActivationMetadataKey],
      'true',
    );

    controller.dispose();
    await driver.close();
  });

  test(
    'user-action BLE failure does not auto-retry or archive an unverified sensor',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final session = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.connecting),
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
        reconnectDelay: Duration.zero,
      );
      final failure = BleFailure(
        kind: BleFailureKind.sensorPossiblyInUse,
        operation: BleOperation.bond,
        diagnosticCode: 'fbp.android.bond.busy',
      );

      await controller.initialize();
      await controller.connect(sensor);
      session.emit(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.error,
          metadata: failure.toMetadata(),
          lastError: 'Bluetooth setup could not be completed.',
        ),
      );
      await _drainEventQueue();

      expect(controller.connectionRequiresUserAction, isTrue);
      expect(controller.lastError, contains('another phone'));
      expect(driver.connectedSensors, hasLength(1));

      await controller.chooseAnotherSensor();
      expect(controller.snapshot, isNull);
      expect(controller.archivedSensors, isEmpty);

      controller.dispose();
      await driver.close();
    },
  );

  test(
    'terminal P02 snapshot survives forced freshness during listener attachment',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final failure = BleFailure(
        kind: BleFailureKind.bondRejected,
        operation: BleOperation.bond,
        diagnosticCode: 'aidex.bond.sensor-paired-os-unbonded',
      );
      final terminalSnapshot = _testSnapshot(
        sensor,
        stage: CgmSyncStage.error,
        metadata: <String, String>{
          aidexSetupPhaseMetadataKey: AidexSetupPhase.bond,
          ...failure.toMetadata(),
        },
        lastError: 'Bluetooth setup could not be completed.',
      );
      final session = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.connecting),
        snapshotOnSnapshotsAccess: terminalSnapshot,
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
        reconnectDelay: Duration.zero,
      );

      await controller.initialize();
      await controller
          .connect(sensor)
          .timeout(const Duration(milliseconds: 100));

      expect(controller.snapshot?.stage, CgmSyncStage.error);
      expect(
        controller.snapshot?.metadata[aidexSetupPhaseMetadataKey],
        AidexSetupPhase.bond,
      );
      expect(
        BleFailure.fromMetadata(controller.snapshot!.metadata)?.diagnosticCode,
        'aidex.bond.sensor-paired-os-unbonded',
      );
      expect(controller.connectionRequiresUserAction, isTrue);
      expect(controller.lastError, isNotNull);
      expect(driver.connectedSensors, hasLength(1));

      await controller.ensureFreshData(force: true);

      expect(controller.snapshot?.stage, CgmSyncStage.error);
      expect(
        controller.snapshot?.metadata[aidexSetupPhaseMetadataKey],
        AidexSetupPhase.bond,
      );
      expect(
        BleFailure.fromMetadata(controller.snapshot!.metadata)?.diagnosticCode,
        'aidex.bond.sensor-paired-os-unbonded',
      );
      expect(session.refreshLiveDataCalls, 0);
      expect(session.syncHistoryCalls, 0);

      controller.dispose();
      await driver.close();
    },
  );

  test('attached terminal P02 snapshot blocks forced freshness', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final failure = BleFailure(
      kind: BleFailureKind.bondRejected,
      operation: BleOperation.bond,
      diagnosticCode: 'aidex.bond.sensor-paired-os-unbonded',
    );
    final terminalSnapshot = _testSnapshot(
      sensor,
      stage: CgmSyncStage.error,
      metadata: <String, String>{
        aidexSetupPhaseMetadataKey: AidexSetupPhase.bond,
        ...failure.toMetadata(),
      },
      lastError: 'Bluetooth setup could not be completed.',
    );
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.connecting),
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
      reconnectDelay: Duration.zero,
    );

    await controller.initialize();
    await controller.connect(sensor);
    session.emit(terminalSnapshot);
    await _drainEventQueue();
    await controller.ensureFreshData(force: true);

    expect(controller.snapshot?.stage, CgmSyncStage.error);
    expect(
      controller.snapshot?.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.bond,
    );
    expect(
      BleFailure.fromMetadata(controller.snapshot!.metadata)?.diagnosticCode,
      'aidex.bond.sensor-paired-os-unbonded',
    );
    expect(session.refreshLiveDataCalls, 0);
    expect(session.syncHistoryCalls, 0);

    controller.dispose();
    await driver.close();
  });

  test('refresh transition to P02 error cannot start history sync', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final failure = BleFailure(
      kind: BleFailureKind.bondRejected,
      operation: BleOperation.bond,
      diagnosticCode: 'aidex.bond.sensor-paired-os-unbonded',
    );
    final terminalSnapshot = _testSnapshot(
      sensor,
      stage: CgmSyncStage.error,
      metadata: <String, String>{
        aidexSetupPhaseMetadataKey: AidexSetupPhase.bond,
        ...failure.toMetadata(),
      },
      lastError: 'Bluetooth setup could not be completed.',
    );
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.ready),
      snapshotOnRefreshLiveData: terminalSnapshot,
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
      reconnectDelay: Duration.zero,
    );

    await controller.initialize();
    await controller.connect(sensor);
    await _drainEventQueue();
    await controller.ensureFreshData(force: true);

    expect(controller.snapshot?.stage, CgmSyncStage.error);
    expect(
      controller.snapshot?.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.bond,
    );
    expect(
      BleFailure.fromMetadata(controller.snapshot!.metadata)?.diagnosticCode,
      'aidex.bond.sensor-paired-os-unbonded',
    );
    expect(session.refreshLiveDataCalls, 1);
    expect(session.syncHistoryCalls, 0);
    await controller.sync();
    await controller.refreshHistory();
    expect(session.refreshLiveDataCalls, 1);
    expect(session.syncHistoryCalls, 0);

    await _drainEventQueue();
    controller.dispose();
    await driver.close();
  });

  test('unclassified initial BLE setup failure does not auto-retry', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.connecting),
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
      reconnectDelay: Duration.zero,
    );
    await controller.initialize();
    await controller.connect(sensor);
    session.emit(
      _testSnapshot(
        sensor,
        stage: CgmSyncStage.error,
        lastError: 'initializing session failed (StateError)',
      ),
    );
    await _drainEventQueue();

    expect(controller.connectionRequiresUserAction, isFalse);
    expect(driver.connectedSensors, hasLength(1));

    controller.dispose();
    await driver.close();
  });

  test(
    'restored sensor retries missed setup failures and imports later history',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final start = DateTime.now().subtract(const Duration(minutes: 90));
      CgmReading reading(int minute) => _reading(
        valueMgdl: 100,
        sensorMinute: minute,
        recordedAt: start.add(Duration(minutes: minute)),
      );
      final history = [reading(1), reading(70)];
      final historyKey = 'openHealth.history.${sensor.storageKey}';
      final store = _ControllableHealthStateStore(
        initialValues: {
          'openHealth.lastSensor': jsonEncode(sensor.toJson()),
          historyKey: jsonEncode(
            history.map((entry) => entry.toJson()).toList(),
          ),
        },
      );
      final timeout = BleFailure(
        kind: BleFailureKind.operationTimedOut,
        operation: BleOperation.connect,
        diagnosticCode: 'ble.connect.timeout',
      );
      final missed = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.connecting),
        snapshotOnSnapshotsAccess: _testSnapshot(
          sensor,
          stage: CgmSyncStage.error,
          metadata: timeout.toMetadata(),
          lastError: 'Bluetooth setup could not be completed.',
        ),
      );
      final ready =
          _testSnapshot(
            sensor,
            stage: CgmSyncStage.ready,
            history: history,
          ).copyWith(
            historySync: const CgmHistorySyncState(latestStoredOffset: 70),
          );
      final recovered = _ControlledSession(
        ready,
        snapshotOnSyncHistory: ready.copyWith(
          history: [...history, reading(71)],
          latestReading: reading(71),
          historySync: const CgmHistorySyncState(latestStoredOffset: 71),
        ),
      );
      final driver = _ControlledDriver([
        missed,
        recovered,
      ], firstConnectFailure: timeout);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
        reconnectDelay: Duration.zero,
      );
      final online = Completer<void>();
      controller.addListener(() {
        if (!online.isCompleted &&
            controller.snapshot?.stage == CgmSyncStage.ready) {
          online.complete();
        }
      });
      await controller.initialize();
      await online.future.timeout(const Duration(seconds: 5));
      expect(missed.disconnectCalls, 1);
      expect(driver.connectedSensors, hasLength(3));
      for (final attempt in driver.connectedSensors) {
        expect(attempt.storageKey, sensor.storageKey);
        expect(attempt.deviceId, sensor.deviceId);
        expect(attempt.metadata[cgmAllowSessionActivationMetadataKey], 'false');
        expect(attempt.metadata['resumeOffset'], '70');
      }
      expect(controller.snapshot?.stage, CgmSyncStage.ready);
      await controller.ensureFreshData();
      expect(recovered.syncOffsets, [71]);
      expect(controller.snapshot?.history.map((value) => value.sensorMinute), [
        1,
        70,
        71,
      ]);
      await Future<void>.delayed(const Duration(seconds: 1));
      final persisted = (jsonDecode(store.getString(historyKey)!) as List)
          .cast<Map<String, Object?>>();
      expect(persisted.last['sensorMinute'], 71);
      expect(driver.connectedSensors, hasLength(3));
      controller.dispose();
      await driver.close();
    },
  );

  testWidgets(
    'restored sensor waits for user action after a rejected connection',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final driver = _ControlledDriver(
        [],
        firstConnectFailure: BleFailure(
          kind: BleFailureKind.permissionRequired,
          operation: BleOperation.connect,
          diagnosticCode: 'ble.connect.permission',
        ),
      );
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(
          initialValues: {'openHealth.lastSensor': jsonEncode(sensor.toJson())},
        ),
        reconnectDelay: const Duration(seconds: 1),
      );
      await controller.initialize();
      await tester.pump(const Duration(seconds: 1));
      await controller.ensureFreshData(force: true);
      await tester.pump(const Duration(seconds: 5));
      expect(driver.connectedSensors, hasLength(1));
      expect(controller.connectionRequiresUserAction, isTrue);
      expect(controller.snapshot?.stage, CgmSyncStage.error);
      controller.dispose();
      await driver.close();
    },
  );

  test('foreground live polls pace repeated empty history requests', () async {
    SharedPreferences.setMockInitialValues({});
    final sensor = _testSensor();
    final ready = _testSnapshot(sensor, stage: CgmSyncStage.ready);
    final session = _ControlledSession(
      ready.copyWith(
        historySync: CgmHistorySyncState(lastSyncAt: DateTime.now()),
      ),
    );
    final driver = _ControlledDriver([session]);
    final controller = CgmAppController(
      preferences: await SharedPreferences.getInstance(),
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
    );
    await controller.initialize();
    await controller.connect(sensor);
    await controller.ensureFreshData();
    await controller.ensureFreshData(force: true);
    expect(session.refreshLiveDataCalls, 2);
    expect(session.syncOffsets, isEmpty);
    session.emit(
      ready.copyWith(
        historySync: const CgmHistorySyncState(retryPending: true),
      ),
    );
    await controller.ensureFreshData(force: true);
    expect(session.refreshLiveDataCalls, 3);
    expect(session.syncOffsets, isEmpty);
    await controller.sync();
    expect(session.syncOffsets, [null]);
    session.emit(
      ready.copyWith(
        historySync: CgmHistorySyncState(
          lastSyncAt: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
      ),
    );
    await controller.ensureFreshData();
    expect(session.syncOffsets, [null, null]);
    await _drainEventQueue();
    controller.dispose();
    await driver.close();
  });

  test(
    'stale cached history and a fresh reading ahead of history both trigger backfill',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final cached = _reading(
        valueMgdl: 100,
        sensorMinute: 100,
        recordedAt: DateTime.now().subtract(const Duration(minutes: 15)),
      );
      final ready = _testSnapshot(
        sensor,
        stage: CgmSyncStage.ready,
        history: [cached],
      );
      final session = _ControlledSession(ready);
      final driver = _ControlledDriver([session]);
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.connect(sensor);
      await controller.ensureFreshData();
      expect(session.syncOffsets, [null]);
      session.emit(
        ready.copyWith(
          latestReading: _reading(
            valueMgdl: 105,
            sensorMinute: 115,
            recordedAt: DateTime.now(),
          ),
          historySync: const CgmHistorySyncState(latestStoredOffset: 100),
        ),
      );
      await controller.sync();
      expect(session.syncOffsets, [null, 101]);
      await _drainEventQueue();
      controller.dispose();
      await driver.close();
    },
  );

  testWidgets('clearing a saved sensor cancels its pending connection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sensor = _testSensor();
    final returned = Completer<void>();
    final lateSession = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.ready),
    );
    final driver = _ControlledDriver([
      lateSession,
    ], waitForConnection: returned.future);
    final store = _ControllableHealthStateStore(
      initialValues: {'openHealth.lastSensor': jsonEncode(sensor.toJson())},
    );
    final controller = CgmAppController(
      preferences: await SharedPreferences.getInstance(),
      driver: driver,
      healthStateStore: store,
    );
    await controller.initialize();
    await tester.pump(const Duration(seconds: 1));
    expect(driver.connectedSensors, hasLength(1));
    await controller.disconnect();
    returned.complete();
    await tester.pump(const Duration(seconds: 5));
    expect(lateSession.disconnectCalls, 1);
    expect(controller.snapshot, isNull);
    expect(store.getString('openHealth.lastSensor'), isNull);
    expect(driver.connectedSensors, hasLength(1));
    controller.dispose();
    await driver.close();
  });

  test(
    'foreground refresh cannot reconnect while disconnect is clearing the sensor',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final connecting = _testSnapshot(sensor, stage: CgmSyncStage.connecting);
      final first = _BlockingDisconnectSession(connecting);
      final driver = _ControlledDriver([first, _ControlledSession(connecting)]);
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.connect(sensor);
      final stopping = controller.disconnect();
      await first.started.future;
      try {
        await controller.ensureFreshData(force: true);
        expect(driver.connectedSensors, hasLength(1));
      } finally {
        first.finish.complete();
        await stopping;
        controller.dispose();
        await driver.close();
      }
      expect(controller.snapshot, isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('bounded reconnect and recovery on $platform', (tester) async {
      // Stream cancellation may complete on the root zone. Drain it without
      // advancing the fake reconnect clock.
      Future<void> settleTeardown() async {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }

      debugDefaultTargetPlatformOverride = platform;
      try {
        SharedPreferences.setMockInitialValues({});
        final sensor = _testSensor();
        final ready = _testSnapshot(sensor, stage: CgmSyncStage.ready);
        final lost = _testSnapshot(
          sensor,
          stage: CgmSyncStage.disconnected,
          metadata: BleFailure(
            kind: BleFailureKind.deviceDisconnected,
            operation: BleOperation.connect,
            diagnosticCode: 'test.link.lost',
          ).toMetadata(),
        );
        final original = _ControlledSession(ready);
        final recovered = _ControlledSession(ready);
        final driver = _ControlledDriver([
          original,
          for (var i = 0; i < 4; i++) _ControlledSession(lost),
          recovered,
          _ControlledSession(ready),
        ]);
        final controller = CgmAppController(
          preferences: await SharedPreferences.getInstance(),
          driver: driver,
          healthStateStore: _ControllableHealthStateStore(),
        );
        await controller.initialize();
        await controller.connect(sensor);
        await tester.pump();
        original.emit(lost);
        original.emit(lost);
        var calls = 1;
        for (final seconds in [3, 6, 12, 24]) {
          await tester.pump(Duration(seconds: seconds - 1));
          expect(driver.connectedSensors, hasLength(calls));
          await tester.pump(const Duration(seconds: 1));
          await settleTeardown();
          expect(driver.connectedSensors, hasLength(++calls));
        }
        expect(controller.connectionRequiresUserAction, isTrue);
        expect(controller.snapshot?.stage, CgmSyncStage.error);
        expect(primaryErrorTextForSnapshot(controller.snapshot!), isNotEmpty);
        await controller.ensureFreshData(force: true);
        await tester.pump(const Duration(minutes: 4, seconds: 59));
        expect(driver.connectedSensors, hasLength(5));
        if (platform == TargetPlatform.macOS) {
          await tester.pump(const Duration(seconds: 1));
          await settleTeardown();
        } else {
          await tester.pump(const Duration(hours: 1));
          expect(driver.connectedSensors, hasLength(5));
          final retry = controller.retryConnection();
          await settleTeardown();
          await retry;
        }
        expect(driver.connectedSensors, hasLength(6));
        expect(controller.snapshot?.stage, CgmSyncStage.ready);
        expect(controller.connectionRequiresUserAction, isFalse);
        await tester.pump(const Duration(minutes: 1));
        recovered.emit(lost);
        await tester.pump(const Duration(seconds: 3));
        await settleTeardown();
        expect(driver.connectedSensors, hasLength(7));
        for (final attempt in driver.connectedSensors.skip(1)) {
          expect(
            attempt.metadata[cgmAllowSessionActivationMetadataKey],
            'false',
          );
        }
        controller.dispose();
        await driver.close();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('foreground polling and session lifetime on $platform', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        SharedPreferences.setMockInitialValues({
          'openHealth.onboarding.completed': true,
        });
        final preferences = await SharedPreferences.getInstance();
        final sensor = _testSensor();
        final session = _ControlledSession(
          _testSnapshot(sensor, stage: CgmSyncStage.ready),
        );
        final driver = _ControlledDriver([session]);
        final store = _ControllableHealthStateStore();
        final controller = CgmAppController(
          preferences: preferences,
          driver: driver,
          healthStateStore: store,
        );
        await controller.initialize();
        await controller.connect(sensor);
        await tester.pumpWidget(
          OpenGlucoseApp(
            controller: controller,
            healthExport: HealthExportController(
              preferences: preferences,
              writesAllowed: false,
            )..initialize(),
            preferences: preferences,
          ),
        );
        final binding = tester.binding;
        binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump(const Duration(seconds: 45));
        expect(session.refreshLiveDataCalls, 1);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        if (platform == TargetPlatform.android) {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        }
        await tester.pump(const Duration(seconds: 90));
        final hiddenCalls = platform == TargetPlatform.macOS ? 3 : 1;
        expect(session.refreshLiveDataCalls, hiddenCalls);
        expect(session.disconnectCalls, 0);
        if (platform == TargetPlatform.android) {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        }
        binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        if (platform == TargetPlatform.android) {
          await tester.pump(const Duration(seconds: 45));
          expect(session.refreshLiveDataCalls, hiddenCalls);
        }
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        await tester.pump(const Duration(seconds: 45));
        expect(session.refreshLiveDataCalls, hiddenCalls + 2);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
        await tester.pump();
        expect(session.disconnectCalls, 1);
        expect(store.getString('openHealth.lastSensor'), isNotNull);
        expect(driver.connectedSensors, hasLength(1));
        await driver.close();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('brief ready events do not reset a failing reconnect run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sensor = _testSensor();
    final ready = _testSnapshot(sensor, stage: CgmSyncStage.ready);
    final lost = _testSnapshot(sensor, stage: CgmSyncStage.disconnected);
    final sessions = List.generate(5, (_) => _ControlledSession(ready));
    final driver = _ControlledDriver(sessions);
    final controller = CgmAppController(
      preferences: await SharedPreferences.getInstance(),
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
    );
    await controller.initialize();
    await controller.connect(sensor);
    await tester.pump();
    for (var index = 0; index < 4; index++) {
      sessions[index].emit(lost);
      await tester.pump(Duration(seconds: 3 << index));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(driver.connectedSensors, hasLength(index + 2));
      expect(controller.snapshot?.stage, CgmSyncStage.ready);
    }
    sessions.last.emit(lost);
    await tester.pump(const Duration(minutes: 2));
    expect(driver.connectedSensors, hasLength(5));
    expect(controller.connectionRequiresUserAction, isTrue);
    expect(controller.snapshot?.stage, CgmSyncStage.error);
    expect(
      BleFailure.fromMetadata(controller.snapshot!.metadata)?.diagnosticCode,
      'app.reconnect.exhausted',
    );
    controller.dispose();
    await driver.close();
  });

  testWidgets('unverified disconnect exposes manual BLE recovery actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'openHealth.onboarding.completed': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.connecting),
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
      reconnectDelay: Duration.zero,
    );
    final failure = BleFailure(
      kind: BleFailureKind.deviceDisconnected,
      operation: BleOperation.connect,
      diagnosticCode: 'aidex.connection.disconnected',
    );

    await controller.initialize();
    await controller.connect(sensor);
    session.emit(
      _testSnapshot(
        sensor,
        stage: CgmSyncStage.disconnected,
        metadata: failure.toMetadata(),
        lastError: 'BLE connection lost',
      ),
    );

    expect(controller.connectionRequiresUserAction, isTrue);
    expect(driver.connectedSensors, hasLength(1));

    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        healthExport: HealthExportController(
          preferences: preferences,
          writesAllowed: false,
        )..initialize(),
        preferences: preferences,
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('retryBleSetupButton')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('chooseAnotherSensorButton')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await driver.close();
  });

  testWidgets(
    'dashboard follows connection and history while waiting for a reading',
    (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final waiting =
          _testSnapshot(
            sensor,
            stage: CgmSyncStage.ready,
            sessionInfo: const CgmSessionInfo(elapsedMinutes: 80),
          ).copyWith(
            lastAdvertisement: const CgmAdvertisement(
              payloadHex: '',
              displayValueMgdl: 231,
            ),
          );
      final session = _ControlledSession(waiting);
      final driver = _ControlledDriver([session]);
      final store = _ControllableHealthStateStore();
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
        reconnectDelay: const Duration(days: 1),
      );
      await controller.initialize();
      await controller.connect(sensor);
      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            writesAllowed: false,
            healthStateStore: store,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pump();
      final history = find.byKey(
        const ValueKey<String>('dashboardHistorySection'),
      );
      final chart = find.descendant(
        of: history,
        matching: find.byType(CgmDashboardChart),
      );
      expect(find.text('Waiting for the first reading'), findsOneWidget);
      expect(find.text('Warmup complete'), findsNothing);
      expect(find.text('…'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(chart, findsNothing);

      session.emit(
        waiting.copyWith(
          historySync: const CgmHistorySyncState(inProgress: true),
        ),
      );
      await tester.pump();
      expect(find.text('Syncing'), findsOneWidget);
      expect(find.text('Waiting for the first reading'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(chart, findsNothing);

      for (final (stage, label) in [
        (CgmSyncStage.connecting, 'Connecting'),
        (CgmSyncStage.error, 'Error'),
        (CgmSyncStage.disconnected, 'Disconnected'),
      ]) {
        session.emit(waiting.copyWith(stage: stage));
        await tester.pump();
        expect(find.text(label), findsOneWidget);
        expect(find.text('Glucose unavailable'), findsOneWidget);
        expect(find.text('Warmup complete'), findsNothing);
        expect(find.text('Waiting'), findsNothing);
      }

      session.emit(waiting.copyWith(sessionInfo: const CgmSessionInfo()));
      await tester.pump();
      expect(find.text('231'), findsNothing);
      expect(find.text('Glucose unavailable'), findsOneWidget);
      final provisional = CgmReading(
        valueMgdl: 198,
        source: CgmRecordSource.vendor,
        isDisplayProvisional: true,
        sensorMinute: 81,
        recordedAt: DateTime.now(),
      );
      session.emit(waiting.copyWith(latestReading: provisional));
      await tester.pump();
      expect(find.text('Waiting for the first reading'), findsOneWidget);
      expect(find.text('198'), findsNothing);

      final reading = _reading(
        valueMgdl: 104,
        sensorMinute: 82,
        recordedAt: DateTime.now(),
      );
      session.emit(
        waiting.copyWith(latestReading: reading, history: [reading]),
      );
      await tester.pump();
      expect(find.text('104'), findsOneWidget);
      expect(controller.snapshot?.stage, CgmSyncStage.ready);
      expect(find.text('In range'), findsOneWidget);
      expect(chart, findsOneWidget);
      expect(find.text('Waiting for the first reading'), findsNothing);
      session.emit(
        waiting.copyWith(latestReading: provisional, history: [reading]),
      );
      await tester.pump();
      expect(find.text('104'), findsOneWidget);
      expect(find.text('198'), findsNothing);

      final stale = reading.copyWith(
        recordedAt: DateTime.now().subtract(const Duration(minutes: 11)),
      );
      session.emit(waiting.copyWith(latestReading: stale, history: [stale]));
      await tester.pump();
      expect(find.text('104'), findsNothing);
      expect(find.text('Stale'), findsOneWidget);
      expect(find.textContaining('Latest reading at'), findsOneWidget);
      expect(find.text('Connected'), findsNothing);
      expect(chart, findsOneWidget);

      final disconnected = waiting.copyWith(
        stage: CgmSyncStage.disconnected,
        latestReading: reading,
        history: [reading],
      );
      session.emit(disconnected);
      await tester.pump();
      expect(find.text('104'), findsNothing);
      expect(find.text('Reconnecting'), findsOneWidget);
      session.emit(disconnected.copyWith(stage: CgmSyncStage.ready));
      await tester.pump();
      expect(find.text('104'), findsNothing);
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(chart, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await driver.close();
    },
  );

  group('current sensor export', () {
    late _ControlledSession session;
    late CgmAppController controller;
    final sensor = _testSensor();
    final start = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    CgmReading reading(int minute) => _reading(
      valueMgdl: 108,
      sensorMinute: minute,
      recordedAt: start.add(Duration(minutes: minute)),
    );
    final export = find.byKey(const ValueKey('exportCurrentSensorData'));
    final shortcut = find.byKey(const ValueKey('exportCurrentSensorShortcut'));
    final confirm = find.byKey(const ValueKey('confirmCurrentSensorExport'));
    final activities = find.byKey(const ValueKey('includeCsvActivities'));
    final meal = JournalKind.meal.create(
      start: start.add(const Duration(minutes: 31)),
    );

    Future<JournalController?> openSettings(
      WidgetTester tester,
      List<CgmReading> rows, {
      List<HealthEvent> events = const [],
      bool appleHealth = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        'openHealth.onboarding.completed': true,
        if (appleHealth) 'openHealth.appleHealthChart.v1.nutrition': true,
      });
      if (appleHealth) {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        const chart = MethodChannel('openglucose/health_chart');
        final messenger = tester.binding.defaultBinaryMessenger;
        final at = meal.timestamp.millisecondsSinceEpoch;
        messenger.setMockMethodCallHandler(chart, (call) async {
          expect(call.method, 'read');
          return [
            {
              'kind': 'nutrition',
              'metric': 'protein',
              'startMs': at,
              'endMs': at,
              'value': 15.0,
              'food': 'Private food name',
            },
          ];
        });
        addTearDown(() => messenger.setMockMethodCallHandler(chart, null));
      }
      final prefs = await SharedPreferences.getInstance();
      session = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          sessionInfo: CgmSessionInfo(sessionStart: start, warmupMinutes: 30),
          history: rows,
        ),
      );
      final store = _ControllableHealthStateStore();
      controller = CgmAppController(
        preferences: prefs,
        driver: _ControlledDriver([session]),
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.connect(sensor);
      await controller.updateDisplayPreferences(
        const DisplayPreferences(calibrationOffset: 10, cropFirstSamples: 1),
      );
      JournalController? journal;
      if (events.isNotEmpty) {
        final repository = InMemoryHealthRepository();
        await repository.upsertEvents(events);
        journal = JournalController(open: () async => repository);
        addTearDown(journal.dispose);
        await journal.load();
      }
      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          journal: journal,
          healthExport: HealthExportController(
            preferences: prefs,
            writesAllowed: false,
            healthStateStore: store,
          )..initialize(),
          preferences: prefs,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      return journal;
    }

    Future<void> openSensor(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Current sensor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Current sensor'));
      await tester.pumpAndSettle();
    }

    Future<void> preview(WidgetTester tester, Finder trigger) async {
      await tester.ensureVisible(trigger);
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(find.text('Current sensor readings'), findsOneWidget);
      expect(find.text('No sensor or device IDs'), findsOneWidget);
      expect(find.text('Share CSV'), findsOneWidget);
      expect(confirm.hitTestable(), findsOneWidget);
    }

    ({Directory temp, List<MethodCall> calls, Completer<String> finish})
    mockIosShare(WidgetTester tester, {Future<void> Function()? beforeWrite}) {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final temp = Directory.systemTemp.createTempSync('og-current-export-');
      addTearDown(() => temp.deleteSync(recursive: true));
      const paths = MethodChannel('plugins.flutter.io/path_provider');
      const share = MethodChannel(IosExportShare.channelName);
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      final finish = Completer<String>();
      messenger.setMockMethodCallHandler(paths, (call) async {
        if (call.method == 'getTemporaryDirectory') await beforeWrite?.call();
        return call.method == 'getTemporaryDirectory' ? temp.path : null;
      });
      messenger.setMockMethodCallHandler(share, (call) {
        calls.add(call);
        return finish.future;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(paths, null);
        messenger.setMockMethodCallHandler(share, null);
      });
      return (temp: temp, calls: calls, finish: finish);
    }

    Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (!ready() && DateTime.now().isBefore(deadline)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(ready(), isTrue);
    }

    testWidgets('Settings shares an Excel workbook in one tap from preview', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      await openSettings(tester, [reading(31)], events: [meal]);
      await preview(tester, shortcut);
      expect(find.text('1 glucose reading'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      // Changing Settings from two columns to one must preserve the preview.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(activities).value, isTrue);
      expect(
        find.byKey(const ValueKey('archivedExportWarmupDisclosure')),
        findsNothing,
      );
      await tester.tap(find.text('Share Excel'));
      await tester.pump();
      expect(find.text('Preparing export…'), findsOneWidget);
      await waitFor(tester, () => share.calls.isNotEmpty);
      final call = share.calls.single;
      expect(call.method, 'shareFile');
      final arguments = call.arguments as Map<Object?, Object?>;
      final file = File(arguments['filePath']! as String);
      expect(file.path, endsWith('openglucose-glucose-data.xlsx'));
      final workbook = ZipDecoder().decodeBytes(file.readAsBytesSync());
      final sheet = utf8.decode(
        workbook.findFile('xl/worksheets/sheet1.xml')!.content,
      );
      expect(sheet, contains('>session_status</t>'));
      expect(sheet, contains('>active</t>'));
      expect(sheet, isNot(contains('activity_type')));
      expect(sheet, isNot(contains('>meal</t>')));
      for (final id in [
        sensor.deviceId,
        sensor.storageKey,
        sensor.displayName,
        ...sensor.metadata.values,
      ]) {
        expect(sheet, isNot(contains(id)));
      }
      share.finish.complete('dismissed');
      await waitFor(
        tester,
        () => find.text('Export raw readings').evaluate().isNotEmpty,
      );
      expect(file.parent.existsSync(), isFalse);
      expect(share.calls, hasLength(1));
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('current CSV shares activities only for the selected file', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      await openSettings(tester, [reading(30), reading(32)], events: [meal]);
      await preview(tester, shortcut);
      expect(find.text('Include activities in CSV'), findsOneWidget);
      final privacy = find.textContaining('No names or note text.');
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      expect(privacy, findsNothing);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(activities).value, isTrue);
      expect(privacy, findsOneWidget);
      await tester.tap(confirm);
      await tester.pump();
      await waitFor(tester, () => share.calls.isNotEmpty);
      final args = share.calls.single.arguments as Map<Object?, Object?>;
      final file = File(args['filePath']! as String);
      final csv = file.readAsStringSync();
      expect(csv, contains('activity_type'));
      expect(csv, contains(',meal,'));
      expect(csv, isNot(contains(meal.id)));
      share.finish.complete('dismissed');
      await waitFor(
        tester,
        () => find.text('Export raw readings').evaluate().isNotEmpty,
      );
      expect(file.existsSync(), isFalse);
      await tester.pumpAndSettle();
      await preview(tester, shortcut);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(share.calls, hasLength(1));
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    Future<void> chooseAppleActivities(WidgetTester tester) async {
      await preview(tester, shortcut);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      expect(find.textContaining('Include Apple Health'), findsOneWidget);
      expect(find.text('Save CSV to Files'), findsNothing);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      expect(find.textContaining('On My iPhone'), findsOneWidget);
      expect(find.text('Save CSV to Files'), findsOneWidget);
      expect(find.text('Share CSV'), findsNothing);
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
    }

    testWidgets('Apple Health and Log CSV waits for Files and resets consent', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      await openSettings(
        tester,
        [reading(30), reading(32)],
        events: [meal],
        appleHealth: true,
      );
      await chooseAppleActivities(tester);
      await tester.tap(confirm);
      await tester.pump();
      await waitFor(tester, () => share.calls.isNotEmpty);
      final call = share.calls.single;
      expect(call.method, 'savePersonalCsv');
      final args = call.arguments as Map<Object?, Object?>;
      expect(args.keys, ['filePath']);
      final file = File(args['filePath']! as String);
      final csv = file.readAsStringSync();
      expect(csv, contains(',meal,apple_health,'));
      expect(csv, contains(',meal,journal,'));
      expect(csv, isNot(contains('Private food name')));
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Saving CSV…'), findsOneWidget);
      expect(file.existsSync(), isTrue);
      share.finish.complete('dismissed');
      await waitFor(
        tester,
        () => find.text('Export raw readings').evaluate().isNotEmpty,
      );
      expect(file.parent.existsSync(), isFalse);
      await tester.pumpAndSettle();
      await preview(tester, shortcut);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(share.calls, hasLength(1));
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('Apple Health withdrawal while preparing cancels the copy', (
      tester,
    ) async {
      final share = mockIosShare(
        tester,
        beforeWrite: () => tester
            .widget<HealthChartScope>(find.byType(HealthChartScope))
            .notifier!
            .setEnabled(HealthChartKind.nutrition, enabled: false),
      );
      await openSettings(tester, [reading(30), reading(32)], appleHealth: true);
      await chooseAppleActivities(tester);
      await tester.tap(confirm);
      await tester.pump();
      await waitFor(
        tester,
        () => find.text('Export raw readings').evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Activities changed. Review the export again.'),
        findsOneWidget,
      );
      expect(share.calls, isEmpty);
      expect(share.temp.listSync(), isEmpty);
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('Apple Health picker failure never falls back to Share', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      await openSettings(tester, [reading(30), reading(32)], appleHealth: true);
      await chooseAppleActivities(tester);
      await tester.tap(confirm);
      await tester.pump();
      await waitFor(tester, () => share.calls.isNotEmpty);
      share.finish.completeError(
        PlatformException(code: 'export_share_presentation_refused'),
      );
      await waitFor(
        tester,
        () => find.text('Export failed.').evaluate().isNotEmpty,
      );
      expect(share.calls.single.method, 'savePersonalCsv');
      expect(share.temp.listSync(), isEmpty);
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('Apple Health rows stay out when CSV consent is unchecked', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      await openSettings(tester, [reading(30), reading(32)], appleHealth: true);
      await chooseAppleActivities(tester);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share CSV'));
      await tester.pump();
      await waitFor(tester, () => share.calls.isNotEmpty);
      final call = share.calls.single;
      expect(call.method, 'shareFile');
      final args = call.arguments as Map<Object?, Object?>;
      final file = File(args['filePath']! as String);
      expect(file.readAsStringSync(), isNot(contains('activity_type')));
      share.finish.complete('completed');
      await waitFor(tester, () => !file.parent.existsSync());
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('deletion during preview blocks the activity export', (
      tester,
    ) async {
      final share = mockIosShare(tester);
      final journal = await openSettings(tester, [reading(31)], events: [meal]);
      await preview(tester, shortcut);
      await tester.tap(activities);
      await tester.pumpAndSettle();
      expect(await journal!.delete(meal), isTrue);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        find.text('Activities changed. Review the export again.'),
        findsOneWidget,
      );
      expect(share.calls, isEmpty);
      expect(share.temp.listSync(), isEmpty);
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('iOS shares the reviewed rows while new data arrives', (
      tester,
    ) async {
      final (:temp, :calls, :finish) = mockIosShare(tester);
      await openSettings(
        tester,
        [
          reading(29).copyWith(rawValue: 123, qualifier: 2),
          reading(30).copyWith(isDisplayProvisional: true),
          reading(31),
        ],
        events: [meal],
      );
      expect(controller.visibleHistory, hasLength(1));
      expect(find.text('Export raw readings').hitTestable(), findsOneWidget);
      await preview(tester, shortcut);
      expect(find.text('3 glucose readings'), findsOneWidget);
      expect(find.text('1 from warmup'), findsOneWidget);
      final explanation = find.text(
        'Original values, without display adjustments or smoothing.',
      );
      final sessionFields = find.textContaining(
        'Session start and last reading',
      );
      expect(explanation, findsNothing);
      expect(sessionFields, findsNothing);
      await tester.tap(find.text('File details'));
      await tester.pumpAndSettle();
      expect(explanation, findsOneWidget);
      expect(sessionFields, findsOneWidget);
      expect(find.textContaining('Archive reason'), findsNothing);
      await tester.tap(find.text('File details'));
      await tester.pumpAndSettle();
      expect(explanation, findsNothing);
      expect(sessionFields, findsNothing);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(shortcut.hitTestable(), findsOneWidget);
      expect(calls, isEmpty);
      expect(temp.listSync(), isEmpty);

      await openSensor(tester);
      await preview(tester, export);
      expect(tester.widget<CheckboxListTile>(activities).value, isFalse);
      session.emit(session.currentSnapshot.copyWith(history: [reading(32)]));
      await tester.pumpAndSettle();
      expect(controller.snapshot!.history, hasLength(4));
      expect(find.text('3 glucose readings'), findsOneWidget);
      await tester.tap(confirm);
      await tester.pump();

      await waitFor(tester, () => calls.isNotEmpty);
      final call = calls.single;
      expect(call.method, 'shareFile');
      final arguments = call.arguments as Map<Object?, Object?>;
      expect(arguments['subject'], 'Current sensor readings');
      final file = File(arguments['filePath']! as String);
      expect(file.path, endsWith('openglucose-glucose-data.csv'));
      final lines = file.readAsLinesSync();
      expect(lines, hasLength(4));
      expect(lines.first, startsWith('session_status,'));
      expect(lines[1], startsWith('active,${start.toIso8601String()},,'));
      expect(lines[1], endsWith(',108,6.000,vendor,29,123,2,false'));
      expect(lines[2], endsWith(',108,6.000,vendor,30,,,true'));
      expect(lines[3], endsWith(',108,6.000,vendor,31,,,false'));
      for (final id in [
        sensor.deviceId,
        sensor.storageKey,
        sensor.displayName,
        ...sensor.metadata.values,
      ]) {
        expect(lines.join(), isNot(contains(id)));
      }
      expect(tester.widget<OutlinedButton>(export).onPressed, isNull);
      finish.complete('dismissed');
      await waitFor(
        tester,
        () => tester.widget<OutlinedButton>(export).onPressed != null,
      );
      expect(file.existsSync(), isFalse);
      expect(file.parent.existsSync(), isFalse);
      expect(session.disconnectCalls, 0);
      expect(session.syncHistoryCalls, 0);
      expect(controller.archivedSensors, isEmpty);
      expect(controller.snapshot!.stage, CgmSyncStage.ready);
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('preview scrolls at large text sizes in landscape', (
      tester,
    ) async {
      await openSettings(tester, [reading(31)], events: [meal]);
      await preview(tester, shortcut);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(650, 320);
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('File details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('File details'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(activities);
      await tester.pumpAndSettle();
      expect(activities.hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('Share Excel'));
      await tester.pumpAndSettle();
      expect(find.text('Share Excel').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(confirm, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });

    testWidgets('empty and ended sessions cannot authorize a share', (
      tester,
    ) async {
      await openSettings(tester, []);
      expect(shortcut, findsNothing);
      await openSensor(tester);
      expect(export, findsNothing);
      session.emit(session.currentSnapshot.copyWith(history: [reading(29)]));
      await tester.pumpAndSettle();
      await preview(tester, export);
      final ending = controller.disconnect();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(controller.snapshot, isNull);
      await ending;
      // The one-tap actions must recheck the session even if the source is gone.
      await tester.ensureVisible(find.text('Share TXT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share TXT'));
      await tester.pumpAndSettle();
      expect(find.textContaining('The connection changed.'), findsOneWidget);
      expect(find.text('Preparing export…'), findsNothing);
      expect(controller.snapshot, isNull);
      expect(controller.archivedSensors, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await session.close();
    });
  });

  testWidgets(
    'manual sensor shows saved history and actions until an explicit reconnect',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      const sensor = DiscoveredSensor(
        driverId: 'manual-fixture',
        deviceId: 'fixture',
        displayName: 'Manual sensor',
        storageKey: 'fixture',
        rssi: -50,
        capabilities: CgmCapabilities(supportsDirectBle: true),
      );
      final now = DateTime.now();
      final cached = _reading(
        valueMgdl: 111,
        sensorMinute: 80,
        recordedAt: now.subtract(const Duration(minutes: 1)),
      );
      final info = CgmSessionInfo(
        sessionStart: now.subtract(const Duration(minutes: 81)),
        expectedLifetimeMinutes: 7 * Duration.minutesPerDay,
        warmupMinutes: 30,
        firmware: 'legacy alias',
        sensorVariant: const CgmSensorVariant(
          protocolFamily: 'example',
          source: CgmSensorVariantSource.deviceInformation,
          model: 'Sample model',
          region: 'Test market',
          hardwareRevision: 'Test hardware',
          softwareRevision: 'Test software',
        ),
      );
      final session = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          sessionInfo: info,
          history: [cached],
        ),
      );
      final driver = _ControlledDriver([session], driverId: sensor.driverId);
      final store = _ControllableHealthStateStore(
        initialValues: {
          'openHealth.lastSensor': jsonEncode({
            ...sensor.toJson(),
            'sessionInfo': storedSessionInfo(info),
          }),
          sensor.historyKey: jsonEncode([cached.toJson()]),
        },
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: controller,
          healthExport: HealthExportController(
            preferences: preferences,
            writesAllowed: false,
            healthStateStore: store,
          )..initialize(),
          preferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Reconnecting'), findsNothing);
      expect(find.text('7 days left'), findsOneWidget);
      expect(find.byType(CgmDashboardChart), findsOneWidget);
      expect(find.text('111'), findsNothing);
      expect(find.text('Choose another sensor'), findsOneWidget);
      expect(driver.connectedSensors, isEmpty);

      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(driver.connectedSensors, hasLength(1));
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(find.text('111'), findsNothing);
      expect(find.text('Choose another sensor'), findsNothing);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Current sensor'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('Sample model'), findsOneWidget);
      expect(find.text('Test market'), findsOneWidget);
      expect(find.text('Test hardware'), findsOneWidget);
      expect(find.text('Test software'), findsOneWidget);
      expect(find.text('Firmware'), findsNothing);
      expect(find.text('legacy alias'), findsNothing);
      expect(
        find.byKey(const ValueKey('sensitiveLiveActivityContentToggle')),
        findsNothing,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      session.emit(
        session.currentSnapshot.copyWith(stage: CgmSyncStage.disconnected),
      );
      await tester.pump();
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      await tester.tap(find.text('Choose another sensor'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('won’t reconnect automatically'),
        findsOneWidget,
      );
      expect(controller.archivedSensors, isEmpty);
      await tester.tap(
        find.byKey(const ValueKey('confirmDisconnectSensorButton')),
      );
      // A cancelled stream can finish outside the widget test's fake clock.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(driver.connectedSensors, hasLength(1));
      expect(controller.archivedSensors, hasLength(1));
      expect(controller.archivedSensors.single.readingCount, 1);
      expect(find.text('Find my sensor'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await driver.close();
    },
  );

  test('promotes a ready sensor to the durable selection', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final sensor = _testSensor();
    final session = _ControlledSession(
      _testSnapshot(sensor, stage: CgmSyncStage.connecting),
    );
    final driver = _ControlledDriver(<_ControlledSession>[session]);
    final store = _ControllableHealthStateStore();
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: store,
    );

    await controller.initialize();
    await controller.connect(sensor);
    session.emit(_testSnapshot(sensor, stage: CgmSyncStage.ready));
    await _drainEventQueue();

    final persisted =
        jsonDecode(store.getString('openHealth.lastSensor')!)
            as Map<String, dynamic>;
    expect(persisted['storageKey'], sensor.storageKey);
    expect(
      persisted['metadata'],
      isNot(contains(cgmAllowSessionActivationMetadataKey)),
    );

    controller.dispose();
    await driver.close();
  });

  test(
    'activation-required state clears selection without creating an archive',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final session = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.connecting),
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final store = _ControllableHealthStateStore();
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      final reading = _reading(
        valueMgdl: 118,
        sensorMinute: 15,
        recordedAt: DateTime.now(),
      );

      await controller.initialize();
      await controller.connect(sensor, allowSessionActivation: false);
      session.emit(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.error,
          history: <CgmReading>[reading],
          metadata: const <String, String>{'activationRequired': 'true'},
        ),
      );
      await _drainEventQueue();

      expect(controller.snapshot, isNull);
      expect(controller.archivedSensors, isEmpty);
      expect(store.getString('openHealth.lastSensor'), isNull);
      expect(store.getString('openHealth.sensorArchive'), isNull);
      expect(
        store.getString('openHealth.history.${sensor.storageKey}'),
        isNull,
      );
      expect(
        store.setAttempts.where(
          (key) => key.startsWith('openHealth.history.archive.'),
        ),
        isEmpty,
      );

      controller.dispose();
      await driver.close();
    },
  );

  for (final initial in [true, false]) {
    test(
      'restored sensor keeps saved history on ${initial ? 'initial' : 'streamed'} activation request',
      () async {
        SharedPreferences.setMockInitialValues({});
        final sensor = _testSensor();
        final saved = _reading(
          valueMgdl: 111,
          sensorMinute: 90,
          recordedAt: DateTime.now().toUtc(),
        );
        final unverified = _testSnapshot(
          sensor,
          stage: CgmSyncStage.error,
          history: [saved.copyWith(valueMgdl: 222)],
          metadata: const {'activationRequired': 'true'},
        );
        final session = _ControlledSession(
          initial
              ? unverified
              : _testSnapshot(sensor, stage: CgmSyncStage.connecting),
        );
        final driver = _ControlledDriver([session]);
        final store = _ControllableHealthStateStore(
          initialValues: {
            'openHealth.lastSensor': jsonEncode(sensor.toJson()),
            'openHealth.history.${sensor.storageKey}': jsonEncode([
              saved.toJson(),
            ]),
          },
        );
        final prefs = await SharedPreferences.getInstance();
        CgmAppController create() => CgmAppController(
          preferences: prefs,
          driver: driver,
          healthStateStore: store,
        );
        final controller = create();
        await controller.initialize();
        await controller.connect(sensor, allowSessionActivation: false);
        expect(driver.connectedSensors, hasLength(1));
        if (!initial) {
          final shifted = saved.copyWith(
            valueMgdl: 139,
            recordedAt: saved.recordedAt!.add(const Duration(hours: 1)),
          );
          session.emit(
            _testSnapshot(
              sensor,
              stage: CgmSyncStage.bonding,
              history: [shifted],
            ),
          );
          expect(controller.snapshot!.history.single.toJson(), saved.toJson());
          expect(controller.latestReading!.toJson(), saved.toJson());
          session.emit(unverified);
        }
        await _drainEventQueue();
        expect(session.disconnectCalls, 1);
        expect(controller.snapshot, isNull);
        expect(controller.archivedSensors.single.readingCount, 1);
        controller.dispose();
        final reopened = create();
        await reopened.initialize();
        final archive = reopened.archivedSensors.single;
        expect(
          reopened.readingsForArchivedSensor(archive).single.toJson(),
          saved.toJson(),
        );
        expect(store.getString('openHealth.lastSensor'), isNull);
        reopened.dispose();
        await driver.close();
      },
    );
  }

  test(
    'pairing protects history left without a selection by an old build',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final key = 'openHealth.history.${sensor.storageKey}';
      final saved = _reading(
        valueMgdl: 119,
        sensorMinute: 90,
        recordedAt: DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      final bytes = jsonEncode([
        {...saved.toJson(), 'legacyField': 42},
        saved.copyWith(valueMgdl: 120).toJson(),
      ]);
      final newReading = saved.copyWith(
        valueMgdl: 130,
        recordedAt: DateTime.now().toUtc(),
      );
      final driver = _ControlledDriver([
        _ControlledSession(
          _testSnapshot(
            sensor,
            stage: CgmSyncStage.error,
            metadata: const {'activationRequired': 'true'},
          ),
        ),
        _ControlledSession(
          _testSnapshot(
            sensor,
            stage: CgmSyncStage.ready,
            history: [newReading],
          ),
        ),
      ]);
      final store = _ControllableHealthStateStore(
        initialValues: {key: bytes},
        failSetPrefix: 'openHealth.sensorArchive',
      );
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.connect(sensor);
      expect(driver.connectedSensors, isEmpty);
      expect(store.getString(key), bytes);
      store.failSetPrefix = null;
      await controller.connect(sensor);
      await _drainEventQueue();
      expect(controller.snapshot, isNull);
      final archive = controller.archivedSensors.single;
      expect(archive.readingCount, 2);
      expect(store.getString(archive.historyKey), bytes);
      await controller.connect(sensor);
      expect(controller.snapshot!.history.single.toJson(), newReading.toJson());
      await controller.disconnect();
      expect(controller.archivedSensors, hasLength(2));
      expect(store.getString(archive.historyKey), bytes);
      controller.dispose();
      await driver.close();
    },
  );

  test('activation retry cannot save an unverified initial payload', () async {
    SharedPreferences.setMockInitialValues({});
    final sensor = _testSensor();
    final key = 'openHealth.history.${sensor.storageKey}';
    final saved = _reading(
      valueMgdl: 111,
      sensorMinute: 90,
      recordedAt: DateTime.now().toUtc(),
    );
    final bytes = jsonEncode([saved.toJson()]);
    final driver = _ControlledDriver([
      _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: [saved.copyWith(valueMgdl: 222)],
          metadata: const {'activationRequired': 'true'},
        ),
      ),
    ]);
    final store = _ControllableHealthStateStore(
      initialValues: {
        'openHealth.lastSensor': jsonEncode(sensor.toJson()),
        key: bytes,
      },
      failSetPrefix: 'openHealth.sensorArchive',
    );
    final controller = CgmAppController(
      preferences: await SharedPreferences.getInstance(),
      driver: driver,
      healthStateStore: store,
    );
    await controller.initialize();
    await controller.connect(sensor, allowSessionActivation: false);
    expect(controller.snapshot!.history.single.toJson(), saved.toJson());
    expect(store.getString(key), bytes);
    store.failSetPrefix = null;
    await controller.disconnect();
    expect(
      store.getString(controller.archivedSensors.single.historyKey),
      bytes,
    );
    controller.dispose();
    await driver.close();
  });

  test(
    'expired upgrade preserves a conflicting unindexed archive on retry',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final key = 'openHealth.history.${sensor.storageKey}';
      final saved = _reading(
        valueMgdl: 111,
        sensorMinute: 90,
        recordedAt: DateTime.now().toUtc().subtract(const Duration(days: 35)),
      );
      final bytes = jsonEncode([saved.toJson(), saved.toJson()]);
      final selection = jsonEncode(sensor.toJson());
      final store = _ControllableHealthStateStore(
        initialValues: {'openHealth.lastSensor': selection, key: bytes},
        failSetPrefix: 'openHealth.sensorArchive',
      );
      final driver = _ControlledDriver([]);
      CgmAppController open() => CgmAppController(
        preferences: prefs,
        driver: driver,
        healthStateStore: store,
      );
      final interrupted = open();
      await expectLater(
        interrupted.initialize(),
        throwsA(isA<SensorHistoryRecoveryRequired>()),
      );
      interrupted.dispose();
      final orphan = store.setAttempts.singleWhere(
        (key) => key.startsWith('openHealth.history.archive.'),
      );
      expect(store.getString(orphan), bytes);
      store.failSetPrefix = null;
      final conflict = jsonEncode([saved.copyWith(valueMgdl: 100).toJson()]);
      await store.setString(orphan, conflict);
      final retry = open();
      await expectLater(
        retry.initialize(),
        throwsA(isA<SensorHistoryRecoveryRequired>()),
      );
      retry.dispose();
      expect(store.getString(key), bytes);
      expect(store.getString('openHealth.lastSensor'), selection);
      expect(store.getString(orphan), conflict);
      expect(store.getString('openHealth.sensorArchive'), isNull);
      // With identical bytes, an interrupted hand-off completes exactly once.
      await store.setString(orphan, bytes);
      final restored = open();
      await restored.initialize();
      expect(restored.archivedSensors.single.readingCount, 2);
      expect(store.getString(orphan), bytes);
      expect(store.getString('openHealth.lastSensor'), isNull);
      expect(driver.connectedSensors, isEmpty);
      restored.dispose();
      await driver.close();
    },
  );

  test(
    'direct sensor switch waits for the previous archive to commit',
    () async {
      SharedPreferences.setMockInitialValues({});
      final sensor = _testSensor();
      final next = DiscoveredSensor(
        driverId: sensor.driverId,
        deviceId: 'next',
        displayName: 'Next',
        storageKey: 'controlled:next',
        rssi: -50,
        capabilities: sensor.capabilities,
      );
      final saved = _reading(
        valueMgdl: 105,
        sensorMinute: 180,
        recordedAt: DateTime.now().toUtc(),
      );
      final driver = _ControlledDriver([
        _ControlledSession(_testSnapshot(next, stage: CgmSyncStage.ready)),
      ]);
      final store = _ControllableHealthStateStore(
        initialValues: {
          'openHealth.lastSensor': jsonEncode(sensor.toJson()),
          'openHealth.history.${sensor.storageKey}': jsonEncode([
            saved.toJson(),
          ]),
        },
        failSetPrefix: 'openHealth.sensorArchive',
      );
      final controller = CgmAppController(
        preferences: await SharedPreferences.getInstance(),
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.connect(next);
      expect(driver.connectedSensors, isEmpty);
      expect(
        store.getString('openHealth.lastSensor'),
        jsonEncode(sensor.toJson()),
      );
      expect(controller.archivedSensors, isEmpty);
      store.failSetPrefix = null;
      await controller.connect(next);
      await _drainEventQueue();
      expect(driver.connectedSensors.single.storageKey, next.storageKey);
      final previous = controller.archivedSensors.single;
      expect(previous.reason, SensorArchiveReason.replaced);
      expect(
        controller.readingsForArchivedSensor(previous).single.toJson(),
        saved.toJson(),
      );
      controller.dispose();
      await driver.close();
    },
  );

  for (final failure in <({String label, bool archiveWrite})>[
    (label: 'archive manifest write', archiveWrite: true),
    (label: 'active pointer removal', archiveWrite: false),
  ]) {
    test(
      '${failure.label} failure preserves a retryable disconnected selection',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final preferences = await SharedPreferences.getInstance();
        final sensor = _testSensor();
        final reading = _reading(
          valueMgdl: 121,
          sensorMinute: 30,
          recordedAt: DateTime.now(),
        );
        final session = _ControlledSession(
          _testSnapshot(
            sensor,
            stage: CgmSyncStage.ready,
            history: <CgmReading>[reading],
            sessionInfo: CgmSessionInfo(
              sessionStart: reading.recordedAt!.subtract(
                const Duration(minutes: 30),
              ),
            ),
          ),
        );
        final driver = _ControlledDriver(<_ControlledSession>[session]);
        final store = _ControllableHealthStateStore();
        final controller = CgmAppController(
          preferences: preferences,
          driver: driver,
          healthStateStore: store,
        );

        await controller.initialize();
        await controller.connect(sensor);
        await _drainEventQueue();
        expect(store.getString('openHealth.lastSensor'), isNotNull);

        if (failure.archiveWrite) {
          store.failSetPrefix = 'openHealth.sensorArchive';
        } else {
          store.failRemovePrefix = 'openHealth.lastSensor';
        }
        await controller.disconnect();

        expect(controller.snapshot?.stage, CgmSyncStage.disconnected);
        expect(
          controller.snapshot?.statusText,
          'Disconnected — could not archive sensor',
        );
        expect(store.getString('openHealth.lastSensor'), isNotNull);
        expect(
          controller.lastError,
          'The selected sensor could not be cleared safely. Try again.',
        );

        store.failSetPrefix = null;
        store.failRemovePrefix = null;
        await controller.disconnect();

        expect(controller.snapshot, isNull);
        expect(store.getString('openHealth.lastSensor'), isNull);
        expect(controller.archivedSensors, hasLength(1));
        expect(
          controller.readingsForArchivedSensor(
            controller.archivedSensors.single,
          ),
          hasLength(1),
        );

        controller.dispose();
        await driver.close();
      },
    );
  }

  test(
    'active history dedupes rebased timestamps by source and sensor minute',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final now = DateTime.now();
      final persistedReading = _reading(
        valueMgdl: 111,
        sensorMinute: 42,
        recordedAt: now.subtract(const Duration(minutes: 5)),
      );
      final rebasedReading = _reading(
        valueMgdl: 124,
        sensorMinute: 42,
        recordedAt: now.subtract(const Duration(minutes: 4)),
      );
      final otherSourceReading = CgmReading(
        valueMgdl: 126,
        source: CgmRecordSource.broadcast,
        sensorMinute: 42,
        recordedAt: now.subtract(const Duration(minutes: 4)),
      );
      final session = _ControlledSession(
        _testSnapshot(sensor, stage: CgmSyncStage.connecting),
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final store = _ControllableHealthStateStore();
      await store.setString(
        'openHealth.lastSensor',
        jsonEncode(sensor.toJson()),
      );
      await store.setString(
        'openHealth.history.${sensor.storageKey}',
        jsonEncode(<Object?>[persistedReading.toJson()]),
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );

      await controller.initialize();
      await controller.connect(sensor, allowSessionActivation: false);
      session.emit(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: <CgmReading>[rebasedReading, otherSourceReading],
        ),
      );
      await _drainEventQueue();

      final history = controller.snapshot!.history;
      expect(history, hasLength(2));
      final vendorReadings = history
          .where((reading) => reading.source == CgmRecordSource.vendor)
          .toList(growable: false);
      expect(vendorReadings, hasLength(1));
      expect(vendorReadings.single.valueMgdl, rebasedReading.valueMgdl);
      expect(vendorReadings.single.recordedAt, rebasedReading.recordedAt);
      expect(
        history.where((reading) => reading.source == CgmRecordSource.broadcast),
        hasLength(1),
      );

      controller.dispose();
      await driver.close();
    },
  );

  test(
    'minute 59 stays out of presentation at the minute 60 boundary',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final boundary = DateTime.now();
      final sessionStart = boundary.subtract(const Duration(minutes: 60));
      final minute59 = _reading(
        valueMgdl: 171,
        sensorMinute: 59,
        recordedAt: sessionStart.add(const Duration(minutes: 59)),
      );
      final minute60 = _reading(
        valueMgdl: 112,
        sensorMinute: 60,
        recordedAt: boundary,
      );
      final session = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: <CgmReading>[minute59],
          sessionInfo: CgmSessionInfo(sessionStart: sessionStart),
        ),
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );

      await controller.initialize();
      await controller.connect(sensor);
      await _drainEventQueue();

      expect(controller.latestReading?.sensorMinute, 59);
      expect(controller.displayLatestReading, isNull);
      expect(controller.dashboardReading, isNull);
      final waitingContext = buildMessageContext(controller, now: boundary);
      expect(waitingContext.isWarmingUp, isFalse);
      expect(waitingContext.hasReadings, isFalse);

      session.emit(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: <CgmReading>[minute59, minute60],
          sessionInfo: CgmSessionInfo(sessionStart: sessionStart),
        ),
      );
      await _drainEventQueue();

      expect(controller.displayLatestReading?.sensorMinute, 60);
      expect(controller.dashboardReading?.sensorMinute, 60);
      expect(
        buildMessageContext(controller, now: boundary).hasReadings,
        isTrue,
      );

      controller.dispose();
      await driver.close();
    },
  );

  test(
    'active presentation history excludes the sensor warmup window',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor();
      final sessionStart = DateTime.now().subtract(const Duration(hours: 2));
      final history = <CgmReading>[
        for (final minute in <int>[0, 59, 60, 61])
          _reading(
            valueMgdl: 100 + minute.toDouble(),
            sensorMinute: minute,
            recordedAt: sessionStart.add(Duration(minutes: minute)),
          ),
      ];
      final session = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: history,
          sessionInfo: CgmSessionInfo(sessionStart: sessionStart),
        ),
      );
      final driver = _ControlledDriver(<_ControlledSession>[session]);
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );

      await controller.initialize();
      await controller.connect(sensor);
      await _drainEventQueue();

      expect(controller.snapshot!.history, hasLength(4));
      expect(
        controller.visibleHistory.map((reading) => reading.sensorMinute),
        <int?>[60, 61],
      );
      expect(
        controller.allHistoricalReadings.map((reading) => reading.sensorMinute),
        <int?>[60, 61],
      );

      controller.dispose();
      await driver.close();
    },
  );

  test(
    'same-id rearchive merges history and preserves session metadata',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final sensor = _testSensor(metadata: const <String, String>{});
      final sessionStart = DateTime.now().subtract(const Duration(days: 1));
      final firstReading = _reading(
        valueMgdl: 101,
        sensorMinute: 30,
        recordedAt: sessionStart.add(const Duration(minutes: 30)),
      );
      final secondReading = _reading(
        valueMgdl: 139,
        sensorMinute: 120,
        recordedAt: sessionStart.add(const Duration(minutes: 120)),
      );
      final firstSession = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: <CgmReading>[firstReading],
          sessionInfo: CgmSessionInfo(
            serial: 'SERIAL-ONE',
            model: 'MODEL-ONE',
            firmware: 'FW-ONE',
            sessionStart: sessionStart,
          ),
        ),
      );
      final secondSession = _ControlledSession(
        _testSnapshot(
          sensor,
          stage: CgmSyncStage.ready,
          history: <CgmReading>[secondReading],
          sessionInfo: CgmSessionInfo(sessionStart: sessionStart),
        ),
      );
      final driver = _ControlledDriver(<_ControlledSession>[
        firstSession,
        secondSession,
      ]);
      final store = _ControllableHealthStateStore();
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );

      await controller.initialize();
      await controller.connect(sensor);
      await controller.disconnect(archiveReason: SensorArchiveReason.replaced);
      await controller.connect(sensor);
      await controller.disconnect();

      expect(controller.archivedSensors, hasLength(1));
      final archived = controller.archivedSensors.single;
      expect(archived.serial, 'SERIAL-ONE');
      expect(archived.model, 'MODEL-ONE');
      expect(archived.firmware, 'FW-ONE');
      expect(archived.reason, SensorArchiveReason.replaced);
      expect(archived.startedAt, sessionStart);
      expect(archived.readingCount, 2);
      expect(
        controller
            .readingsForArchivedSensor(archived)
            .map((reading) => reading.valueMgdl),
        <double>[101, 139],
      );
      expect(
        controller
            .displayReadingsForArchivedSensor(archived)
            .map((reading) => reading.valueMgdl),
        <double>[139],
      );
      expect(
        controller.allHistoricalReadings.map((reading) => reading.valueMgdl),
        <double>[139],
      );

      controller.dispose();
      await driver.close();
    },
  );

  test('surfaces a debounced history persistence failure', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final store = _ControllableHealthStateStore(
      failSetPrefix: 'openHealth.history.',
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ProductionTestDriver(),
      healthStateStore: store,
    );
    await controller.initialize();
    await controller.scan();
    await controller.connect(controller.sensors.single);

    await controller.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 1100));

    expect(
      controller.lastError,
      'Could not save the latest sensor data on this phone. It will be '
      'retried.',
    );
    expect(controller.lastError, isNot(contains('StateError')));
    expect(
      controller.logs.any(
        (entry) => entry.message.contains(
          'Could not save the latest sensor data on this phone.',
        ),
      ),
      isTrue,
    );

    await controller.disconnect(clearSelection: false);
    controller.dispose();
  });

  test('does not report a failed history deletion as successful', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final store = _ControllableHealthStateStore(
      failRemovePrefix: 'openHealth.history.',
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ProductionTestDriver(),
      healthStateStore: store,
    );
    await controller.initialize();
    await controller.scan();
    await controller.connect(controller.sensors.single);

    final cleared = await controller.clearPersistedHistory();

    expect(cleared, isFalse);
    expect(store.removeAttempts, contains('openHealth.history.demo:07A12'));
    expect(
      controller.lastError,
      'Could not update local sensor history. Try again.',
    );

    await controller.disconnect(clearSelection: false);
    controller.dispose();
  });

  test(
    'a history write does not clear an unrelated deletion failure',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _ControllableHealthStateStore(
        failRemovePrefix: 'openHealth.history.',
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: _ProductionTestDriver(),
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.scan();
      await controller.connect(controller.sensors.single);

      expect(await controller.clearPersistedHistory(), isFalse);
      expect(
        controller.lastError,
        'Could not update local sensor history. Try again.',
      );

      await controller.refresh();
      await Future<void>.delayed(const Duration(milliseconds: 1100));

      expect(
        controller.lastError,
        'Could not update local sensor history. Try again.',
      );

      await controller.disconnect(clearSelection: false);
      controller.dispose();
    },
  );

  test(
    'disconnect still clears private state when BLE teardown fails',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _ControllableHealthStateStore();
      final controller = CgmAppController(
        preferences: preferences,
        driver: _DisconnectFailingDriver(),
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.scan();
      await controller.connect(controller.sensors.single);

      expect(store.getString('openHealth.lastSensor'), isNotNull);

      await controller.disconnect();

      expect(store.getString('openHealth.lastSensor'), isNull);
      expect(controller.snapshot, isNull);
      expect(
        controller.lastError,
        contains(
          'The sensor disconnected, but the app could not finish local '
          'cleanup.',
        ),
      );
      expect(
        controller.logs.any(
          (entry) =>
              entry.message.contains(
                'The sensor disconnected, but the app could not finish local '
                'cleanup.',
              ) &&
              !entry.message.contains('StateError'),
        ),
        isTrue,
      );
      controller.dispose();
    },
  );

  test(
    'confirmed sensor transfer uses the capability then clears selection',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(CgmBondTransferScope.allLe),
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.scan();
      await controller.connect(controller.sensors.single);

      expect(controller.canMoveSensorToAnotherPhone, isTrue);
      final plan = await controller.inspectSensorTransfer();
      expect(plan.removesAllLeBonds, isTrue);
      expect(driver.session!.inspectCalls, 1);

      await controller.moveSensorToAnotherPhone(plan);

      expect(driver.session!.executeCalls, 1);
      expect(driver.session!.normalDisconnectCalls, 1);
      expect(controller.snapshot, isNull);
      expect(controller.canMoveSensorToAnotherPhone, isFalse);
      controller.dispose();
    },
  );

  test(
    'a driver return without sensor acceptance cannot report success',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _ControllableHealthStateStore();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
          requiresManualCleanup: true,
        ),
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.scan();
      final sensor = controller.sensors.single;
      await controller.connect(sensor);
      driver.session!.skipAcceptance = true;
      final plan = await controller.inspectSensorTransfer();
      await expectLater(
        controller.moveSensorToAnotherPhone(plan),
        throwsA(
          isA<CgmBondTransferException>().having(
            (error) => error.outcome,
            'outcome',
            CgmBondTransferOutcome.unknown,
          ),
        ),
      );
      expect(store.getString(sensor.transferKey), 'outcome-unknown');
      expect(
        controller.canAcknowledgeInterruptedSensorTransfer(sensor),
        isFalse,
      );
      expect(controller.canMoveSensorToAnotherPhone, isFalse);
      expect(driver.session!.executeCalls, 1);
    },
  );

  test(
    'manual cleanup retains the archive and blocks reconnect across restart',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _ControllableHealthStateStore();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
          requiresManualCleanup: true,
        ),
      );
      CgmAppController makeController() => CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      final controller = makeController();
      await controller.initialize();
      await controller.scan();
      final sensor = controller.sensors.single;
      await controller.connect(sensor);
      final count = controller.snapshot!.history.length;
      expect(count, isPositive);
      final plan = await controller.inspectSensorTransfer();
      // A caller cannot silently change the inspected cleanup mode.
      await expectLater(
        controller.moveSensorToAnotherPhone(CgmBondTransferPlan(plan.scope)),
        throwsA(isA<CgmBondTransferException>()),
      );
      expect(driver.session!.executeCalls, 0);
      await controller.moveSensorToAnotherPhone(plan);
      expect(driver.session!.executeCalls, 1);
      expect(controller.snapshot, isNull);
      expect(store.getString('openHealth.lastSensor'), isNull);
      expect(store.getString(sensor.transferKey), 'sensor-accepted');
      expect(controller.canEraseLocalData, isFalse);
      controller.dispose();

      final restored = makeController();
      await restored.initialize();
      expect(restored.snapshot, isNull);
      expect(restored.canEraseLocalData, isFalse);
      expect(
        restored.readingsForArchivedSensor(restored.archivedSensors.single),
        hasLength(count),
      );
      await restored.connect(sensor);
      expect(driver.connectCalls, 1);
      final peer = sensor.deviceId.toUpperCase();
      final nameless = DiscoveredSensor(
        driverId: sensor.driverId,
        deviceId: peer,
        displayName: peer,
        storageKey: peer,
        rssi: sensor.rssi,
        capabilities: sensor.capabilities,
      );
      driver.scanOverride = nameless;
      await restored.scan();
      expect(
        restored.scanSelection(restored.sensors.single),
        ScanSelection.ambiguous,
      );
      expect(await restored.connectScannedSensor(nameless), isFalse);
      await restored.connect(nameless);
      expect(driver.connectCalls, 1);
      expect(
        restored.canAcknowledgeInterruptedSensorTransfer(nameless),
        isFalse,
      );
      await restored.acknowledgeInterruptedSensorTransfer(nameless);
      expect(store.getString(sensor.transferKey), 'sensor-accepted');
      expect(restored.canAcknowledgeInterruptedSensorTransfer(sensor), isTrue);
      await restored.acknowledgeInterruptedSensorTransfer(sensor);
      expect(store.getString(sensor.transferKey), isNull);
      expect(restored.canEraseLocalData, isTrue);
      await restored.scan();
      expect(
        restored.scanSelection(restored.sensors.single),
        ScanSelection.direct,
      );
      expect(driver.connectCalls, 1);
      expect(driver.session!.executeCalls, 1);
      expect(
        restored.readingsForArchivedSensor(restored.archivedSensors.single),
        hasLength(count),
      );
      restored.dispose();
    },
  );

  test(
    'unknown sensor transfer outcome stays selected and is privacy safe',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
        executeFailure: const CgmBondTransferException(
          CgmBondTransferFailureKind.sensorResponseUnknown,
          outcome: CgmBondTransferOutcome.unknown,
        ),
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: _ControllableHealthStateStore(),
      );
      await controller.initialize();
      await controller.scan();
      await controller.connect(controller.sensors.single);
      final plan = await controller.inspectSensorTransfer();

      await expectLater(
        controller.moveSensorToAnotherPhone(plan),
        throwsA(isA<CgmBondTransferException>()),
      );

      expect(driver.session!.executeCalls, 1);
      expect(driver.session!.normalDisconnectCalls, 0);
      expect(controller.snapshot, isNotNull);
      expect(
        controller.lastError,
        interruptedBondTransferText('outcome-unknown'),
      );
      expect(controller.lastError, isNot(contains('device-id-private')));
      await controller.disconnect();
      controller.dispose();
    },
  );

  test('transfer state must persist before the driver can write', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final store = _ControllableHealthStateStore(
      failSetPrefix: 'openHealth.bondTransfer.',
    );
    final driver = _BondTransferDriver(
      plan: const CgmBondTransferPlan(CgmBondTransferScope.requestingDeviceLe),
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: store,
    );
    await controller.initialize();
    await controller.scan();
    await controller.connect(controller.sensors.single);
    final plan = await controller.inspectSensorTransfer();

    await expectLater(
      controller.moveSensorToAnotherPhone(plan),
      throwsA(
        isA<CgmBondTransferException>()
            .having(
              (failure) => failure.kind,
              'kind',
              CgmBondTransferFailureKind.statePersistenceFailed,
            )
            .having(
              (failure) => failure.outcome,
              'outcome',
              CgmBondTransferOutcome.notStarted,
            ),
      ),
    );

    expect(driver.session!.executeCalls, 0);
    expect(controller.snapshot, isNotNull);
    expect(controller.lastError, contains('Do not retry'));
    await controller.disconnect();
    controller.dispose();
  });

  test(
    'accepted transfer tombstone blocks reconnect after process death',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final store = _ControllableHealthStateStore();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
        executeFailureAfterAccepted: const CgmBondTransferException(
          CgmBondTransferFailureKind.disconnectUnconfirmed,
          outcome: CgmBondTransferOutcome.sensorAccepted,
        ),
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.scan();
      final sensor = controller.sensors.single;
      await controller.connect(sensor);
      await _drainEventQueue();
      final plan = await controller.inspectSensorTransfer();

      await expectLater(
        controller.moveSensorToAnotherPhone(plan),
        throwsA(isA<CgmBondTransferException>()),
      );

      final tombstoneKey = 'openHealth.bondTransfer.${sensor.storageKey}';
      expect(store.getString(tombstoneKey), 'sensor-accepted');
      expect(store.getString('openHealth.lastSensor'), isNotNull);
      controller.dispose();

      final restoredDriver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
      );
      final restored = CgmAppController(
        preferences: preferences,
        driver: restoredDriver,
        healthStateStore: store,
        reconnectDelay: Duration.zero,
      );
      await restored.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 800));

      expect(restoredDriver.connectCalls, 0);
      expect(restored.snapshot?.stage, CgmSyncStage.error);
      expect(
        restored.snapshot?.metadata[cgmBondTransferStateMetadataKey],
        'sensor-accepted',
      );
      expect(restored.lastError, contains('Do not retry'));

      await restored.disconnect();
      expect(store.getString(tombstoneKey), 'sensor-accepted');
      expect(restored.snapshot, isNotNull);

      await restored.acknowledgeInterruptedSelectedSensorTransfer();
      expect(store.getString(tombstoneKey), isNull);
      expect(restored.snapshot, isNull);
      restored.dispose();
    },
  );

  for (final failMarker in [false, true]) {
    testWidgets(
      'accepted move keeps recovery open if clearing the ${failMarker ? "marker" : "selection"} fails',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues({
          'openHealth.onboarding.completed': true,
        });
        final preferences = await SharedPreferences.getInstance();
        final driver = _BondTransferDriver(
          plan: const CgmBondTransferPlan(
            CgmBondTransferScope.requestingDeviceLe,
          ),
        );
        final sensor = driver._delegate.scenarioSensor;
        const selection = 'openHealth.lastSensor';
        final store = _ControllableHealthStateStore(
          initialValues: {
            selection: jsonEncode(sensor.toJson()),
            sensor.transferKey: 'sensor-accepted',
          },
          failRemovePrefix: failMarker ? sensor.transferKey : selection,
        );
        final controller = CgmAppController(
          preferences: preferences,
          driver: driver,
          healthStateStore: store,
        );
        await controller.initialize();
        await tester.pumpWidget(
          OpenGlucoseApp(
            controller: controller,
            healthExport: HealthExportController(
              preferences: preferences,
              writesAllowed: false,
              healthStateStore: store,
            )..initialize(),
            preferences: preferences,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Current sensor'));
        await tester.pumpAndSettle();
        Future<void> acknowledge({bool archived = false}) async {
          await tester.tap(
            find.byKey(
              ValueKey(
                archived
                    ? 'reviewPendingMoveCleanup'
                    : 'reviewSelectedInterruptedMoveButton',
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              ValueKey(
                archived
                    ? 'confirmInterruptedMoveRecovery'
                    : 'confirmSelectedInterruptedMoveRecovery',
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await acknowledge();
        expect(store.getString(sensor.transferKey), 'sensor-accepted');
        expect(store.getString(selection), failMarker ? isNull : isNotNull);
        expect(controller.snapshot, failMarker ? isNull : isNotNull);
        expect(
          find.text('Could not finish unpairing in OpenGlucose.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('sensorReleasedDialog')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('moveSensorToAnotherPhoneButton')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('disconnectSensorButton')),
          findsNothing,
        );
        store.failRemovePrefix = null;
        await acknowledge(archived: failMarker);
        expect(store.getString(selection), isNull);
        expect(store.getString(sensor.transferKey), isNull);
        expect(controller.snapshot, isNull);
        expect(driver.connectCalls, 0);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
      },
    );
  }

  test('normal disconnect cannot interrupt an executing transfer', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final started = Completer<void>();
    final release = Completer<void>();
    final driver = _BondTransferDriver(
      plan: const CgmBondTransferPlan(CgmBondTransferScope.allLe),
      executeStarted: started,
      executeRelease: release,
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
    );
    await controller.initialize();
    await controller.scan();
    await controller.connect(controller.sensors.single);
    final plan = await controller.inspectSensorTransfer();

    final transfer = controller.moveSensorToAnotherPhone(plan);
    await started.future;
    expect(controller.bondTransferInFlight, isTrue);

    await controller.disconnect();

    expect(driver.session!.normalDisconnectCalls, 0);
    expect(controller.snapshot, isNotNull);
    release.complete();
    await transfer;

    expect(driver.session!.normalDisconnectCalls, 1);
    expect(controller.snapshot, isNull);
    controller.dispose();
  });

  test('transfer confirmation cannot target a replacement session', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final driver = _BondTransferDriver(
      plan: const CgmBondTransferPlan(CgmBondTransferScope.requestingDeviceLe),
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
    );
    await controller.initialize();
    await controller.scan();
    final sensor = controller.sensors.single;
    await controller.connect(sensor);
    final inspectedSession = driver.session!;
    final plan = await controller.inspectSensorTransfer();

    await controller.disconnect();
    await controller.connect(sensor);
    final replacementSession = driver.session!;
    expect(replacementSession, isNot(same(inspectedSession)));

    await expectLater(
      controller.moveSensorToAnotherPhone(plan),
      throwsA(
        isA<CgmBondTransferException>().having(
          (failure) => failure.kind,
          'kind',
          CgmBondTransferFailureKind.sessionNotReady,
        ),
      ),
    );

    expect(inspectedSession.executeCalls, 0);
    expect(replacementSession.executeCalls, 0);
    await controller.disconnect();
    controller.dispose();
  });

  test(
    'orphan unknown marker stays fail closed without a clear action',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
      );
      final sensor = driver._delegate.scenarioSensor;
      final tombstoneKey = 'openHealth.bondTransfer.${sensor.storageKey}';
      final store = _ControllableHealthStateStore(
        initialValues: <String, String>{tombstoneKey: 'outcome-unknown'},
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.scan();
      final scannedSensor = controller.sensors.single;

      expect(controller.sensorHasInterruptedTransfer(scannedSensor), isTrue);
      expect(
        controller.canAcknowledgeInterruptedSensorTransfer(scannedSensor),
        isFalse,
      );
      await controller.connect(scannedSensor);
      expect(driver.connectCalls, 0);

      await expectLater(
        controller.acknowledgeInterruptedSensorTransfer(scannedSensor),
        throwsA(
          isA<CgmBondTransferException>()
              .having(
                (failure) => failure.kind,
                'kind',
                CgmBondTransferFailureKind.sensorResponseUnknown,
              )
              .having(
                (failure) => failure.outcome,
                'outcome',
                CgmBondTransferOutcome.unknown,
              ),
        ),
      );

      expect(driver.connectCalls, 0);
      expect(store.getString(tombstoneKey), 'outcome-unknown');
      controller.dispose();
    },
  );

  test(
    'unknown selected marker cannot use the accepted-state bypass',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
      );
      final sensor = driver._delegate.scenarioSensor;
      final tombstoneKey = 'openHealth.bondTransfer.${sensor.storageKey}';
      final store = _ControllableHealthStateStore(
        initialValues: <String, String>{
          'openHealth.lastSensor': jsonEncode(sensor.toJson()),
          tombstoneKey: 'outcome-unknown',
        },
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
        reconnectDelay: Duration.zero,
      );
      await controller.initialize();

      await controller.disconnect(acknowledgeInterruptedTransfer: true);

      expect(store.getString(tombstoneKey), 'outcome-unknown');
      expect(store.getString('openHealth.lastSensor'), isNotNull);
      expect(controller.snapshot, isNotNull);
      expect(controller.lastError, contains('Do not reconnect'));
      expect(driver.connectCalls, 0);
      await expectLater(
        controller.acknowledgeInterruptedSelectedSensorTransfer(),
        throwsA(
          isA<CgmBondTransferException>().having(
            (failure) => failure.kind,
            'kind',
            CgmBondTransferFailureKind.sensorResponseUnknown,
          ),
        ),
      );
      controller.dispose();
    },
  );

  test(
    'orphan accepted marker requires explicit local acknowledgment',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      final driver = _BondTransferDriver(
        plan: const CgmBondTransferPlan(
          CgmBondTransferScope.requestingDeviceLe,
        ),
      );
      final sensor = driver._delegate.scenarioSensor;
      final tombstoneKey = 'openHealth.bondTransfer.${sensor.storageKey}';
      final store = _ControllableHealthStateStore(
        initialValues: <String, String>{tombstoneKey: 'sensor-accepted'},
      );
      final controller = CgmAppController(
        preferences: preferences,
        driver: driver,
        healthStateStore: store,
      );
      await controller.initialize();
      await controller.scan();
      final scannedSensor = controller.sensors.single;

      expect(controller.sensorHasInterruptedTransfer(scannedSensor), isTrue);
      expect(
        controller.canAcknowledgeInterruptedSensorTransfer(scannedSensor),
        isTrue,
      );
      await controller.connect(scannedSensor);
      expect(driver.connectCalls, 0);
      expect(store.getString(tombstoneKey), 'sensor-accepted');

      await controller.acknowledgeInterruptedSensorTransfer(scannedSensor);

      expect(driver.connectCalls, 0);
      expect(store.getString(tombstoneKey), isNull);
      expect(controller.sensorHasInterruptedTransfer(scannedSensor), isFalse);
      await controller.connect(scannedSensor);
      expect(driver.connectCalls, 1);
      await controller.disconnect();
      controller.dispose();
    },
  );

  test('normal disconnect never invokes sensor bond transfer', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await SharedPreferences.getInstance();
    final driver = _BondTransferDriver(
      plan: const CgmBondTransferPlan(CgmBondTransferScope.requestingDeviceLe),
    );
    final controller = CgmAppController(
      preferences: preferences,
      driver: driver,
      healthStateStore: _ControllableHealthStateStore(),
    );
    await controller.initialize();
    await controller.scan();
    await controller.connect(controller.sensors.single);

    await controller.disconnect();

    expect(driver.session!.inspectCalls, 0);
    expect(driver.session!.executeCalls, 0);
    expect(driver.session!.normalDisconnectCalls, 1);
    controller.dispose();
  });
}

class _ProductionTestDriver implements CgmDriver {
  final DemoCgmDriver _delegate = DemoCgmDriver();

  @override
  String get driverId => _delegate.driverId;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) {
    return _delegate.scan(timeout: timeout, allowDuplicates: allowDuplicates);
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) {
    return _delegate.connect(sensor);
  }
}

class _DisconnectFailingDriver extends _ProductionTestDriver {
  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    return _DisconnectFailingSession(await super.connect(sensor));
  }
}

class _BondTransferDriver extends _ProductionTestDriver {
  _BondTransferDriver({
    required this.plan,
    this.executeFailure,
    this.executeFailureAfterAccepted,
    this.executeStarted,
    this.executeRelease,
  });

  final CgmBondTransferPlan plan;
  final Exception? executeFailure;
  final Exception? executeFailureAfterAccepted;
  final Completer<void>? executeStarted;
  final Completer<void>? executeRelease;
  _BondTransferSession? session;
  int connectCalls = 0;
  DiscoveredSensor? scanOverride;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) {
    if (scanOverride case final sensor?) return Stream.value(sensor);
    return super.scan(timeout: timeout, allowDuplicates: allowDuplicates);
  }

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    connectCalls += 1;
    return session = _BondTransferSession(
      await super.connect(sensor),
      plan: plan,
      executeFailure: executeFailure,
      executeFailureAfterAccepted: executeFailureAfterAccepted,
      executeStarted: executeStarted,
      executeRelease: executeRelease,
    );
  }
}

class _BondTransferSession implements CgmSession, CgmBondTransferSession {
  _BondTransferSession(
    this._delegate, {
    required this.plan,
    this.executeFailure,
    this.executeFailureAfterAccepted,
    this.executeStarted,
    this.executeRelease,
  });

  final CgmSession _delegate;
  final CgmBondTransferPlan plan;
  final Exception? executeFailure;
  final Exception? executeFailureAfterAccepted;
  final Completer<void>? executeStarted;
  final Completer<void>? executeRelease;
  int inspectCalls = 0;
  int executeCalls = 0;
  int normalDisconnectCalls = 0;
  bool skipAcceptance = false;

  @override
  Future<CgmBondTransferPlan> inspectBondTransfer() async {
    inspectCalls += 1;
    return plan;
  }

  @override
  Future<void> executeBondTransfer(
    CgmBondTransferPlan plan, {
    required Future<void> Function() onSensorAccepted,
  }) async {
    executeCalls += 1;
    expect(plan, this.plan);
    final started = executeStarted;
    if (started != null && !started.isCompleted) {
      started.complete();
    }
    final release = executeRelease;
    if (release != null) {
      await release.future;
    }
    final failure = executeFailure;
    if (failure != null) {
      throw failure;
    }
    if (skipAcceptance) return;
    await onSensorAccepted();
    final acceptedFailure = executeFailureAfterAccepted;
    if (acceptedFailure != null) {
      throw acceptedFailure;
    }
  }

  @override
  CgmSessionSnapshot get currentSnapshot => _delegate.currentSnapshot;

  @override
  Stream<CgmLogEntry> get logs => _delegate.logs;

  @override
  DiscoveredSensor get sensor => _delegate.sensor;

  @override
  Stream<CgmSessionSnapshot> get snapshots => _delegate.snapshots;

  @override
  CgmUnsafeAdmin? get unsafeAdmin => _delegate.unsafeAdmin;

  @override
  Future<void> disconnect() async {
    normalDisconnectCalls += 1;
    await _delegate.disconnect();
  }

  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() =>
      _delegate.fetchCalibrations();

  @override
  Future<void> refresh() => _delegate.refresh();

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() =>
      _delegate.refreshDiagnostics();

  @override
  Future<void> refreshLiveData() => _delegate.refreshLiveData();

  @override
  Future<void> submitCalibration({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) => _delegate.submitCalibration(
    glucoseMgdl: glucoseMgdl,
    sensorMinute: sensorMinute,
    recordedAt: recordedAt,
  );

  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) => _delegate.syncHistory(
    includeRawHistory: includeRawHistory,
    requestedStartOffset: requestedStartOffset,
  );
}

class _DisconnectFailingSession implements CgmSession {
  _DisconnectFailingSession(this._delegate);

  final CgmSession _delegate;

  @override
  CgmSessionSnapshot get currentSnapshot => _delegate.currentSnapshot;

  @override
  Stream<CgmLogEntry> get logs => _delegate.logs;

  @override
  DiscoveredSensor get sensor => _delegate.sensor;

  @override
  Stream<CgmSessionSnapshot> get snapshots => _delegate.snapshots;

  @override
  CgmUnsafeAdmin? get unsafeAdmin => _delegate.unsafeAdmin;

  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() {
    return _delegate.fetchCalibrations();
  }

  @override
  Future<void> refresh() => _delegate.refresh();

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() {
    return _delegate.refreshDiagnostics();
  }

  @override
  Future<void> refreshLiveData() => _delegate.refreshLiveData();

  @override
  Future<void> submitCalibration({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) {
    return _delegate.submitCalibration(
      glucoseMgdl: glucoseMgdl,
      sensorMinute: sensorMinute,
      recordedAt: recordedAt,
    );
  }

  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) {
    return _delegate.syncHistory(
      includeRawHistory: includeRawHistory,
      requestedStartOffset: requestedStartOffset,
    );
  }

  @override
  Future<void> disconnect() async {
    await _delegate.disconnect();
    throw StateError('simulated BLE teardown failure');
  }
}

class _ControllableHealthStateStore
    implements HealthStateStore, TransferRecoveryIndex {
  @override
  bool get hasPendingTransfer =>
      _values.keys.any((key) => key.startsWith('openHealth.bondTransfer.'));

  _ControllableHealthStateStore({
    this.failSetPrefix,
    this.failRemovePrefix,
    Map<String, String> initialValues = const <String, String>{},
  }) {
    _values.addAll(initialValues);
  }

  String? failSetPrefix;
  String? failRemovePrefix;
  final Map<String, String> _values = <String, String>{};
  final List<String> setAttempts = <String>[];
  final List<String> removeAttempts = <String>[];

  @override
  Future<void> initialize() async {}

  @override
  String? getString(String key) => _values[key];

  @override
  Future<void> setString(String key, String value) async {
    setAttempts.add(key);
    if (failSetPrefix case final prefix? when key.startsWith(prefix)) {
      throw StateError('simulated restricted-state write failure');
    }
    _values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    removeAttempts.add(key);
    if (failRemovePrefix case final prefix? when key.startsWith(prefix)) {
      throw StateError('simulated restricted-state delete failure');
    }
    _values.remove(key);
  }
}

DiscoveredSensor _testSensor({
  Map<String, String> metadata = const <String, String>{'serial': 'TEST-1'},
}) {
  return DiscoveredSensor(
    driverId: 'aidex',
    deviceId: 'controlled-device',
    displayName: 'Controlled sensor',
    storageKey: 'controlled:test-1',
    rssi: -45,
    capabilities: const CgmCapabilities(supportsHistory: true),
    metadata: metadata,
  );
}

CgmReading _reading({
  required double valueMgdl,
  required int sensorMinute,
  required DateTime recordedAt,
}) {
  return CgmReading(
    valueMgdl: valueMgdl,
    source: CgmRecordSource.vendor,
    sensorMinute: sensorMinute,
    recordedAt: recordedAt,
  );
}

CgmSessionSnapshot _testSnapshot(
  DiscoveredSensor sensor, {
  required CgmSyncStage stage,
  List<CgmReading> history = const <CgmReading>[],
  CgmSessionInfo sessionInfo = const CgmSessionInfo(),
  Map<String, String> metadata = const <String, String>{},
  String? lastError,
}) {
  return CgmSessionSnapshot(
    stage: stage,
    statusText: stage.name,
    sensor: sensor,
    capabilities: sensor.capabilities,
    history: history,
    latestReading: history.isEmpty ? null : history.last,
    sessionInfo: sessionInfo,
    metadata: metadata,
    lastError: lastError,
  );
}

Future<void> _drainEventQueue() async {
  for (var index = 0; index < 12; index += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _BlockingDisconnectSession extends _ControlledSession {
  _BlockingDisconnectSession(super._current);
  final started = Completer<void>();
  final finish = Completer<void>();

  @override
  Future<void> disconnect() async {
    started.complete();
    await finish.future;
    await super.disconnect();
  }
}

class _ControlledDriver implements CgmDriver {
  _ControlledDriver(
    this._sessions, {
    this.driverId = 'aidex',
    this.waitForConnection,
    this.firstConnectFailure,
  });

  final List<_ControlledSession> _sessions;
  final Future<void>? waitForConnection;
  final BleFailure? firstConnectFailure;
  final List<DiscoveredSensor> connectedSensors = <DiscoveredSensor>[];
  int _nextSession = 0;

  @override
  final String driverId;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) async* {}

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    connectedSensors.add(sensor);
    if (connectedSensors.length == 1 && firstConnectFailure != null) {
      throw firstConnectFailure!;
    }
    if (waitForConnection != null) await waitForConnection;
    return _sessions[_nextSession++];
  }

  Future<void> close() async {
    for (final session in _sessions) {
      await session.close();
    }
  }
}

class _ControlledSession implements CgmSession {
  _ControlledSession(
    this._current, {
    CgmSessionSnapshot? snapshotOnSnapshotsAccess,
    CgmSessionSnapshot? snapshotOnRefreshLiveData,
    this.snapshotOnSyncHistory,
  }) : _snapshotOnSnapshotsAccess = snapshotOnSnapshotsAccess,
       _snapshotOnRefreshLiveData = snapshotOnRefreshLiveData;

  CgmSessionSnapshot _current;
  CgmSessionSnapshot? _snapshotOnSnapshotsAccess;
  CgmSessionSnapshot? _snapshotOnRefreshLiveData;
  int refreshLiveDataCalls = 0;
  int syncHistoryCalls = 0;
  int disconnectCalls = 0;
  final List<int?> syncOffsets = [];
  final CgmSessionSnapshot? snapshotOnSyncHistory;
  final StreamController<CgmSessionSnapshot> _snapshots =
      StreamController<CgmSessionSnapshot>.broadcast(sync: true);

  void emit(CgmSessionSnapshot snapshot) {
    _current = snapshot;
    _snapshots.add(snapshot);
  }

  Future<void> close() => _snapshots.close();

  @override
  CgmSessionSnapshot get currentSnapshot => _current;

  @override
  Stream<CgmLogEntry> get logs => const Stream<CgmLogEntry>.empty();

  @override
  DiscoveredSensor get sensor => _current.sensor;

  @override
  Stream<CgmSessionSnapshot> get snapshots {
    final racedSnapshot = _snapshotOnSnapshotsAccess;
    if (racedSnapshot != null) {
      _snapshotOnSnapshotsAccess = null;
      emit(racedSnapshot);
    }
    return _snapshots.stream;
  }

  @override
  CgmUnsafeAdmin? get unsafeAdmin => null;

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
  }

  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() async =>
      const <CgmCalibrationEntry>[];

  @override
  Future<void> refresh() async {}

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() async =>
      const <CgmDiagnosticItem>[];

  @override
  Future<void> refreshLiveData() async {
    refreshLiveDataCalls += 1;
    final refreshedSnapshot = _snapshotOnRefreshLiveData;
    if (refreshedSnapshot != null) {
      _snapshotOnRefreshLiveData = null;
      emit(refreshedSnapshot);
    }
  }

  @override
  Future<void> submitCalibration({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) async {}

  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) async {
    syncHistoryCalls += 1;
    syncOffsets.add(requestedStartOffset);
    if (snapshotOnSyncHistory case final next?) emit(next);
  }
}
