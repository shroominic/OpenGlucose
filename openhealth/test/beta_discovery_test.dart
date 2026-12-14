import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/cgm_driver_registry.dart';
import 'package:openglucose/src/driver_factory_io.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _packet = BleScanResult(
  deviceId: 'fixture',
  deviceName: 'synthetic',
  serviceUuids: ['ff30'],
  rssi: -50,
);
const _services = [
  BleService(
    uuid: 'ff30',
    characteristics: [
      BleCharacteristicRef(
        serviceUuid: 'ff30',
        characteristicUuid: 'ff31',
        properties: BleCharacteristicProperties(notify: true),
      ),
      BleCharacteristicRef(
        serviceUuid: 'ff30',
        characteristicUuid: 'ff32',
        properties: BleCharacteristicProperties(write: true),
      ),
    ],
  ),
];

class _Link extends Fake implements BleConnection {
  @override
  String deviceId = 'fixture';
  int discoveries = 0;
  int disconnects = 0;
  Future<List<BleService>> Function() services = () async => _services;
  Future<void> Function()? close;

  @override
  Future<List<BleService>> discoverServices() {
    discoveries++;
    return services();
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    await close?.call();
  }
}

class _Radio extends Fake implements BleTransport {
  final link = _Link();
  final sources = <StreamController<BleScanResult>>[];
  final attempts = <String>[];
  Future<BleConnection> Function()? open;
  Future<void> Function()? cancel;
  List<String>? services;

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    services = withServices;
    final source = StreamController<BleScanResult>(onCancel: cancel);
    sources.add(source);
    return source.stream;
  }

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    attempts.add(deviceId);
    return open?.call() ?? Future.value(link);
  }
}

void main() {
  late _Radio radio;
  late CgmDriverRegistry registry;
  late CgmAppController app;
  late SharedPreferences preferences;

  void testCheck(String label, WidgetTesterCallback body) {
    testWidgets(label, (tester) async {
      SharedPreferences.setMockInitialValues({
        'openHealth.history.fixture': 'preserved',
      });
      preferences = await SharedPreferences.getInstance();
      radio = _Radio();
      registry = buildNativeRegistry(radio);
      app = CgmAppController(preferences: preferences, driver: registry);
      try {
        await body(tester);
      } finally {
        app.dispose();
      }
    });
  }

  Future<DiscoveredSensor> discover(WidgetTester tester) async {
    final scan = app.scan();
    await tester.pump();
    final source = radio.sources.last;
    source.add(_packet);
    await source.close();
    await scan;
    return app.sensors.single;
  }

  testCheck(
    'native scan isolates candidate families and preserves existing service and manufacturer evidence',
    (tester) async {
      final scan = app.scan();
      await tester.pump();
      expect(radio.sources, hasLength(1));
      expect(radio.services, isEmpty);
      final source = radio.sources.single;
      void emit(
        String id,
        String name,
        List<String> services, {
        List<BleManufacturerData> data = const [],
        Map<String, List<int>> serviceData = const {},
      }) => source.add(
        BleScanResult(
          deviceId: id,
          deviceName: name,
          serviceUuids: services,
          rssi: -42,
          manufacturerData: data,
          serviceData: serviceData,
        ),
      );
      source.add(_packet);
      emit('any', 'Anytime0000000000', []);
      emit('libre', '', ['fde3']);
      emit('unrelated', 'Headphones', ['180f']);
      emit('shared', '', ['181f']);
      emit('cached', 'LinX-SYNTHETIC0', []);
      emit('wrong', 'AiDEX-SYNTHETIC0', ['ffff']);
      emit(
        'empty',
        'LinX-SYNTHETIC0',
        [],
        data: const [BleManufacturerData(companyId: 0x59, bytes: [])],
      );
      emit('legacy', 'AiDEX-SYNTHETIC0', ['181F']);
      emit(
        'legacy-data',
        'LinX-SYNTHETIC0',
        [],
        serviceData: const {'181f': []},
      );
      emit(
        'legacy-name',
        'LinX-SYNTHETIC0',
        [],
        data: [BleManufacturerData(companyId: 0x59, bytes: List.filled(13, 0))],
      );
      emit('two', 'Anytime0000000000', ['ff30']);
      emit('cross', 'AiDEX-SYNTHETIC0', ['181f', 'ff30']);
      emit(
        'mixed',
        'AiDEX-SYNTHETIC0',
        ['180f'],
        serviceData: const {'181f': []},
      );
      emit(
        'ambiguous',
        'AiDEX-SYNTHETIC0',
        ['ff30'],
        serviceData: const {'181f': []},
      );
      emit('changed', '', ['ff30']);
      emit('changed', '', ['fde3']);
      await source.close();
      await scan;
      expect(
        app.sensors.map((s) => s.deviceId),
        unorderedEquals([
          'fixture',
          'any',
          'libre',
          'legacy',
          'legacy-data',
          'legacy-name',
          'mixed',
        ]),
      );
      final candidates = app.sensors.where((s) => app.betaFamilyFor(s) != null);
      expect(
        candidates.map(app.betaFamilyFor),
        unorderedEquals(BetaSensorFamily.values),
      );
      for (final sensor in candidates) {
        expect(sensor.capabilities.supportsDirectBle, isFalse);
        expect(sensor.notes, isNull);
        expect(sensor.metadata, isEmpty);
        expect(sensor.advertisement, isNull);
      }
      final libre = candidates.singleWhere(
        (s) => app.betaFamilyFor(s) == BetaSensorFamily.libre,
      );
      expect(
        await app.checkBetaSensor(
          libre,
          confirm: () async => fail('Cannot check Libre'),
        ),
        BetaCheckResult.unavailable,
      );
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'cancel, direct connect and forged capabilities cannot start or replace a session',
    (tester) async {
      final sensor = await discover(tester);
      final forged = DiscoveredSensor.fromJson({
        ...sensor.toJson(),
        'capabilities': {'supportsDirectBle': true},
      });
      await app.connect(sensor);
      await app.connect(forged);
      await expectLater(registry.connect(sensor), throwsArgumentError);
      expect(
        await app.checkBetaSensor(forged, confirm: () async => true),
        BetaCheckResult.unavailable,
      );
      expect(
        await app.checkBetaSensor(sensor, confirm: () async => false),
        BetaCheckResult.cancelled,
      );
      expect(radio.attempts, isEmpty);
      expect(app.snapshot, isNull);
      expect(preferences.getKeys(), {'openHealth.history.fixture'});
    },
  );

  testCheck(
    'each accepted check stops scanning and disconnects without storing or reading values',
    (tester) async {
      final stopped = Completer<void>();
      radio.cancel = () => stopped.future;
      final scan = app.scan();
      await tester.pump();
      radio.sources.single.add(_packet);
      await tester.pump();
      final sensor = app.sensors.single;
      var prompts = 0;
      Future<BetaCheckResult> check() => app.checkBetaSensor(
        sensor,
        confirm: () async {
          prompts++;
          return true;
        },
      );
      final pending = check();
      await tester.pump();
      expect(app.checkingBetaSensor, isTrue);
      expect(radio.attempts, isEmpty);
      expect(await check(), BetaCheckResult.unavailable);
      await app.scan();
      expect(radio.sources, hasLength(1));
      stopped.complete();
      await tester.pump();
      await scan;
      expect(await pending, BetaCheckResult.matched);
      expect(await check(), BetaCheckResult.matched);
      expect(prompts, 2);
      expect(radio.attempts, ['fixture', 'fixture']);
      expect(radio.link.discoveries, 2);
      expect(radio.link.disconnects, 2);
      expect(app.checkingBetaSensor, isFalse);
      expect(app.snapshot, isNull);
      expect(app.archivedSensors, isEmpty);
      expect(app.logs, isEmpty);
      expect(preferences.getKeys(), {'openHealth.history.fixture'});
      expect(preferences.getString('openHealth.history.fixture'), 'preserved');
    },
  );

  for (final problem in [
    'wrong link',
    'mismatch',
    'discovery',
    'disconnect',
    'stalled discovery',
  ]) {
    testCheck('connection check fails safely on $problem', (tester) async {
      final sensor = await discover(tester);
      final link = radio.link;
      switch (problem) {
        case 'wrong link':
          link.deviceId = 'other';
        case 'mismatch':
          link.services = () async => [];
        case 'discovery':
          link.services = () async => throw StateError('private');
        case 'disconnect':
          link.close = () async => throw StateError('private');
        case 'stalled discovery':
          link.services = () => Completer<List<BleService>>().future;
      }
      final result = app.checkBetaSensor(sensor, confirm: () async => true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 13));
      expect(await result, switch (problem) {
        'wrong link' => BetaCheckResult.unavailable,
        'mismatch' => BetaCheckResult.mismatch,
        _ => BetaCheckResult.failed,
      });
      expect(link.disconnects, 1);
      expect(app.snapshot, isNull);
      expect(app.lastError, isNull);
      expect(app.checkingBetaSensor, isFalse);
    });
  }

  testCheck(
    'late links must disconnect before another attempt on that device',
    (tester) async {
      final sensor = await discover(tester);
      final pending = Completer<BleConnection>();
      final closing = Completer<void>();
      radio.open = () => pending.future;
      radio.link.close = () => closing.future;
      Future<BetaCheckResult> check() =>
          app.checkBetaSensor(sensor, confirm: () async => true);
      final attempt = check();
      await tester.pump();
      await tester.pump(const Duration(seconds: 16));
      expect(await attempt, BetaCheckResult.failed);
      expect(await check(), BetaCheckResult.unavailable);
      pending.complete(radio.link);
      await tester.pump();
      expect(radio.link.disconnects, 1);
      expect(radio.link.discoveries, 0);
      expect(await check(), BetaCheckResult.unavailable);
      closing.complete();
      await tester.pump();
      expect(await check(), BetaCheckResult.matched);
    },
  );

  for (final reason in [
    'conflict',
    'second device',
    'new scan',
    'error',
    'disconnect',
  ]) {
    testCheck('rejects stale approval after $reason', (tester) async {
      var finished = false;
      unawaited(app.scan().whenComplete(() => finished = true));
      await tester.pump();
      final source = radio.sources.single;
      source.add(_packet);
      await tester.pump();
      final approval = Completer<bool>();
      final check = app.checkBetaSensor(
        app.sensors.single,
        confirm: () => approval.future,
      );
      StreamSubscription<DiscoveredSensor>? other;
      switch (reason) {
        case 'conflict':
          source.add(
            const BleScanResult(
              deviceId: 'fixture',
              deviceName: '',
              serviceUuids: ['fde3'],
              rssi: -40,
            ),
          );
        case 'second device':
          source.add(
            const BleScanResult(
              deviceId: 'another',
              deviceName: '',
              serviceUuids: ['ff30'],
              rssi: -40,
            ),
          );
        case 'new scan':
          other = registry.scan().listen((_) {});
        case 'error':
          source.addError(StateError('scan failed'));
        case 'disconnect':
          await app.disconnect();
      }
      await tester.pump();
      if (reason == 'conflict' || reason == 'error') {
        expect(app.sensors, isEmpty);
      }
      approval.complete(true);
      expect(await check, BetaCheckResult.unavailable);
      expect(radio.attempts, isEmpty);
      if (other != null) unawaited(other.cancel());
      if (source.hasListener) unawaited(source.close());
      await tester.pump();
      expect(finished, isTrue);
    });
  }

  testCheck('duplicate suppression keeps the emitted result valid', (
    tester,
  ) async {
    final scan = registry.scan(allowDuplicates: false).toList();
    await tester.pump();
    radio.sources.single
      ..add(_packet)
      ..add(_packet);
    unawaited(radio.sources.single.close());
    await tester.pump();
    final results = await scan;
    expect(
      await registry.checkBetaSensor(
        results.single,
        confirm: () async => true,
        stillCurrent: () => true,
      ),
      BetaCheckResult.matched,
    );
  });

  testCheck('a slow disconnect blocks another link to the same device', (
    tester,
  ) async {
    final sensor = await discover(tester);
    final closing = Completer<void>();
    radio.link.close = () => closing.future;
    Future<BetaCheckResult> check() =>
        app.checkBetaSensor(sensor, confirm: () async => true);
    final attempt = check();
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    expect(await attempt, BetaCheckResult.failed);
    expect(await check(), BetaCheckResult.unavailable);
    expect(radio.attempts, ['fixture']);
    closing.complete();
    await tester.pump();
    expect(await check(), BetaCheckResult.matched);
  });

  testCheck('a stored live selection and its history survive a beta tap', (
    tester,
  ) async {
    final saved = jsonEncode({
      ...BetaSensorFamily.sibionics.discover(_packet)!.toJson(),
      'driverId': 'aidex',
      'deviceId': 'existing',
      'storageKey': 'existing',
    });
    await preferences.setString('openHealth.lastSensor', saved);
    await preferences.setString('openHealth.history.existing', '[]');
    await app.initialize();
    final sensor = await discover(tester);
    await app.connect(sensor);
    expect(
      await app.checkBetaSensor(
        sensor,
        confirm: () async => fail('Unexpected dialog'),
      ),
      BetaCheckResult.unavailable,
    );
    expect(app.snapshot?.sensor.deviceId, 'existing');
    expect(app.archivedSensors, isEmpty);
    expect(preferences.getString('openHealth.lastSensor'), saved);
    expect(preferences.getString('openHealth.history.existing'), '[]');
    expect(radio.attempts, isEmpty);
  });

  testCheck('a stored candidate can never opt in or auto-reconnect', (
    tester,
  ) async {
    final saved = jsonEncode(
      BetaSensorFamily.sibionics.discover(_packet)!.toJson(),
    );
    await preferences.setString('openHealth.lastSensor', saved);
    await app.initialize();
    await tester.pump(const Duration(seconds: 10));
    await app.ensureFreshData(force: true);
    expect(radio.attempts, isEmpty);
    expect(app.snapshot, isNull);
    expect(preferences.getString('openHealth.lastSensor'), saved);
  });

  testCheck(
    'the real scan page waits for repeat advertisements and asks before checking',
    (tester) async {
      await preferences.setBool('openHealth.onboarding.completed', true);
      await app.initialize();
      await tester.binding.setSurfaceSize(const Size(880, 1150));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        OpenGlucoseApp(
          controller: app,
          preferences: preferences,
          healthExport: HealthExportController(
            preferences: preferences,
            writesAllowed: false,
          )..initialize(),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('scanSensorsButton')));
      await tester.pump();
      final source = radio.sources.single;
      source.add(_packet);
      await tester.pump();
      final check = find.widgetWithText(OutlinedButton, 'Check connection');
      expect(tester.widget<OutlinedButton>(check).onPressed, isNull);
      expect(find.text('fixture'), findsNothing);
      source.add(_packet);
      await source.close();
      await tester.pumpAndSettle();
      await tester.tap(check);
      await tester.pumpAndSettle();
      expect(radio.attempts, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(radio.attempts, isEmpty);
      await tester.tap(check);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Check connection'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Expected Bluetooth services found'),
        findsOneWidget,
      );
      expect(radio.link.disconnects, 1);
      expect(app.snapshot, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
