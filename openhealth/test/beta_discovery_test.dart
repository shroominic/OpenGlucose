import 'dart:async';
import 'dart:convert';

import 'package:cgm_aidex/cgm_aidex.dart';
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

final _deviceInfo = BleService(
  uuid: '180a',
  characteristics: [
    for (final id in ['2a25', '2a29', '2a24', '2a28', '2a26', '2a23'])
      BleCharacteristicRef(
        serviceUuid: '180a',
        characteristicUuid: id,
        properties: const BleCharacteristicProperties(read: true),
      ),
  ],
);

class _Link extends Fake implements BleConnection {
  @override
  String deviceId = 'fixture';
  int discoveries = 0;
  int disconnects = 0;
  Future<List<BleService>> Function() services = () async => _services;
  Future<void> Function()? close;
  final reads = <String>[];
  Future<List<int>> Function(String)? readField;

  @override
  Future<List<int>> read(BleCharacteristicRef characteristic) {
    expectSync(characteristic.serviceUuid, '180a');
    reads.add(characteristic.characteristicUuid);
    return readField!(characteristic.characteristicUuid);
  }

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

class _Radio extends Fake implements BleLocalConnectionLookup {
  Map<String, BleLocalConnection> hints = {};
  @override
  Future<Map<String, BleLocalConnection>> localConnections({
    required Set<String> deviceIds,
    required List<String> withServices,
  }) async => hints;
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
  test(
    'a revision table stays with its driver, separate from beta discovery',
    () {
      final radio = _Radio();
      final router = CgmFirmwareRouter(const [
        CgmSensorProfile(
          protocolFamily: AidexDiscovery.driverId,
          source: CgmSensorVariantSource.deviceInformation,
          manufacturer: 'Synthetic maker',
          model: 'Synthetic model',
          firmwareRevision: 'fixture-A',
          value: AidexReadingDecoder(),
        ),
      ]);
      final registry = buildNativeRegistry(radio, aidexFirmware: router);
      expect(
        registry.driverFor(AidexDiscovery.driverId),
        isA<AidexSensorDriver>().having(
          (driver) => driver.firmwareRouter,
          'firmware router',
          same(router),
        ),
      );
      for (final family in BetaSensorFamily.values) {
        expect(registry.driverFor(family.driverId), isNull);
      }
      expect(radio.attempts, isEmpty);
    },
  );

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

  BleScanResult live(
    String id,
    String name, {
    int rssi = -65,
    bool? connectable,
  }) => BleScanResult(
    connectable: connectable,
    deviceId: id,
    deviceName: name,
    serviceUuids: const ['181F'],
    rssi: rssi,
    manufacturerData: const [BleManufacturerData(companyId: 0x59, bytes: [])],
  );

  Future<void> scanPackets(
    WidgetTester tester,
    List<BleScanResult> packets,
  ) async {
    final scanning = app.scan();
    await tester.pump();
    final source = radio.sources.last;
    packets.forEach(source.add);
    await source.close();
    await scanning;
    await tester.pump();
  }

  testCheck('a single live result needs no serial dialog, even when unnamed', (
    tester,
  ) async {
    await scanPackets(tester, [live('only', '')]);
    expect(app.scanSelection(app.sensors.single), ScanSelection.direct);
    expect(app.serialSuffix(app.sensors.single), isNull);
  });

  testCheck(
    'local recognition takes priority over strength, with no automatic connection',
    (tester) async {
      radio.hints = {'mine': BleLocalConnection.paired};
      await scanPackets(tester, [
        live('other', 'LinX-SECONDDEMO', rssi: -18),
        live('mine', 'LinX-SAMPLEDEMO', rssi: -88),
      ]);
      expect(app.recognition(app.sensors.first), SensorRecognition.paired);
      expect(app.scanSelection(app.sensors.first), ScanSelection.direct);
      expect(app.scanSelection(app.sensors.last), ScanSelection.ambiguous);
      await scanPackets(tester, [
        live('mine', 'AiDEX-SAMPLEDEMO'),
        live('other', 'AiDEX-SAMPLEDEMO'),
      ]);
      expect(app.scanSelection(app.sensors.first), ScanSelection.ambiguous);
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'a single locally connected nameless peer can be selected after reinstall',
    (tester) async {
      radio.hints = {'mine': BleLocalConnection.connected};
      await scanPackets(tester, [live('other', ''), live('mine', '')]);
      expect(app.recognition(app.sensors.first), SensorRecognition.connected);
      expect(app.scanSelection(app.sensors.first), ScanSelection.direct);
      expect(app.scanSelection(app.sensors.last), ScanSelection.ambiguous);
      radio.hints = {};
      await scanPackets(tester, [live('other', ''), live('mine', '')]);
      expect(
        app.sensors.every(
          (s) => app.scanSelection(s) == ScanSelection.ambiguous,
        ),
        isTrue,
      );
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'unavailable and compatibility-only peers cannot mask a local reconnect',
    (tester) async {
      radio.hints = {
        'mine': BleLocalConnection.paired,
        'busy': BleLocalConnection.paired,
        _packet.deviceId: BleLocalConnection.paired,
      };
      await scanPackets(tester, [
        live('mine', ''),
        live('busy', '', connectable: false),
        _packet,
      ]);
      final mine = app.sensors.singleWhere((s) => s.deviceId == 'mine');
      expect(app.scanSelection(mine), ScanSelection.direct);
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck('non-connectable results stay blocked even with a local bond', (
    tester,
  ) async {
    radio.hints = {'mine': BleLocalConnection.paired};
    await scanPackets(tester, [
      live('mine', 'AiDEX-SYNTHETIC1', connectable: false),
    ]);
    final sensor = app.sensors.single;
    expect(app.unavailableNow(sensor), isTrue);
    expect(app.scanSelection(sensor), ScanSelection.unavailable);
    expect(await app.connectScannedSensor(sensor), isFalse);
    expect(radio.attempts, isEmpty);
  });

  testCheck(
    'two recognized sensors sharing an ending still require the full serial',
    (tester) async {
      radio.hints = {
        'a': BleLocalConnection.paired,
        'b': BleLocalConnection.paired,
      };
      await scanPackets(tester, [
        live('a', 'AiDEX-SAMPLEDEMO'),
        live('b', 'AiDEX-SECONDDEMO'),
      ]);
      for (final sensor in app.sensors) {
        expect(app.scanSelection(sensor), ScanSelection.ambiguous);
        expect(await app.connectScannedSensor(sensor), isFalse);
      }
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'a hidden non-connectable beta sensor does not block an available peer',
    (tester) async {
      await scanPackets(tester, [
        _packet,
        const BleScanResult(
          deviceId: 'busy',
          deviceName: 'synthetic',
          rssi: -35,
          serviceUuids: ['ff30'],
          connectable: false,
        ),
      ]);
      expect(
        await app.checkBetaSensor(
          app.sensors.last,
          confirm: () async => fail('unavailable'),
        ),
        BetaCheckResult.unavailable,
      );
      expect(
        await app.checkBetaSensor(
          app.sensors.first,
          confirm: () async => false,
        ),
        BetaCheckResult.cancelled,
      );
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'conflicting, duplicate and missing serial evidence cannot select a device',
    (tester) async {
      final first = live('left', 'AiDEX-SYNTHETIC1');
      await scanPackets(tester, [
        first,
        live('right', 'LinX-synthetic1'),
        live('right', ''),
        live('anon', ''),
        live('partial', 'AiDEX-SYNTH'),
        live('weak', 'Other-AiDEX-SYNTHETIC2'),
      ]);
      expect(app.sensors, hasLength(5));
      for (final sensor in app.sensors) {
        expect(app.scanSelection(sensor), ScanSelection.ambiguous);
        expect(await app.connectScannedSensor(sensor), isFalse);
      }
      await scanPackets(tester, [
        first,
        live('left', ''),
        live('left', 'AiDEX-SYNTHETIC2'),
        first,
      ]);
      expect(app.sensors, isEmpty);
      expect(registry.hasConflictingEvidence('left'), isTrue);
      expect(radio.attempts, isEmpty);
      await scanPackets(tester, [first]);
      expect(app.scanSelection(app.sensors.single), ScanSelection.direct);
    },
  );

  testCheck(
    'discarding a conflicting peripheral never makes its second serial unique',
    (tester) async {
      final other = live('right', 'LinX-SYNTHETIC2');
      for (final conflict in [
        live('left', 'AiDEX-SYNTHETIC2'),
        const BleScanResult(
          deviceId: 'left',
          deviceName: 'AiDEX-SYNTHETIC2',
          serviceUuids: ['181f', 'ff30'],
          rssi: -45,
        ),
      ]) {
        await scanPackets(tester, [
          live('left', 'AiDEX-SYNTHETIC1'),
          conflict,
          other,
        ]);
        final remaining = app.sensors.single;
        expect(app.scanSelection(remaining), ScanSelection.ambiguous);
        expect(await app.connectScannedSensor(remaining), isFalse);
      }
      expect(radio.attempts, isEmpty);
      await scanPackets(tester, [other]);
      expect(app.scanSelection(app.sensors.single), ScanSelection.direct);
    },
  );

  testCheck('a failed scan cannot authorize even a single live link', (
    tester,
  ) async {
    final scan = app.scan();
    await tester.pump();
    final source = radio.sources.last;
    source.add(live('left', 'AiDEX-SYNTHETIC1'));
    source.addError(StateError('synthetic'));
    await scan;
    await source.close();
    expect(app.scanFailed, isTrue);
    expect(app.scanSelection(app.sensors.single), ScanSelection.unavailable);
    expect(radio.attempts, isEmpty);
  });

  testCheck(
    'a new scan invalidates the previous selection even with identical packets',
    (tester) async {
      final packets = [live('left', 'LinX-SYNTHETIC1'), _packet];
      await scanPackets(tester, packets);
      final sensor = app.sensors.singleWhere((s) => s.driverId == 'aidex');
      expect(app.scanSelection(sensor), ScanSelection.direct);
      await scanPackets(tester, packets);
      expect(await app.connectScannedSensor(sensor), isFalse);
      expect(app.snapshot, isNull);
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck(
    'different serials with the same visible ending cannot be selected',
    (tester) async {
      await scanPackets(tester, [
        live('left', 'AiDEX-SAMPLEDEMO'),
        live('right', 'LinX-SECONDDEMO'),
      ]);
      for (final sensor in app.sensors) {
        expect(app.serialSuffix(sensor), 'DEMO');
        expect(app.scanSelection(sensor), ScanSelection.ambiguous);
        expect(await app.connectScannedSensor(sensor), isFalse);
      }
      expect(radio.attempts, isEmpty);
    },
  );

  testCheck('a nameless repeat updates the signal without losing the label', (
    tester,
  ) async {
    await scanPackets(tester, [
      live('left', 'LinX-SAMPLEDEMO'),
      live('left', '', rssi: -89),
      live('unknown', 'AiDEX-SAMPLETEST', rssi: 127),
    ]);
    final first = app.sensors.first;
    expect(first.rssi, -89);
    expect(app.serialSuffix(first), 'DEMO');
    expect(app.scanFamilyName(first), 'LinX');
    expect(app.scanSelection(first), ScanSelection.direct);
    await scanPackets(tester, [live('left', '')]);
    expect(app.serialSuffix(app.sensors.single), isNull);
  });

  testCheck(
    'one tap selects the chosen label after scanning without typing or choosing by signal',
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
      final source = radio.sources.last;
      source.add(live('farther', 'LinX-SYNTHETIC2'));
      await tester.pump();
      final buttons = find.byKey(const ValueKey('connectButton'));
      expect(tester.widget<FilledButton>(buttons).onPressed, isNull);
      expect(find.byTooltip('Good Bluetooth signal'), findsOneWidget);
      source.add(live('farther', 'LinX-SYNTHETIC2', rssi: -89));
      await tester.pump();
      expect(find.byTooltip('Weak Bluetooth signal'), findsOneWidget);
      expect(find.byTooltip('Good Bluetooth signal'), findsNothing);
      expect(find.textContaining('dBm'), findsNothing);
      expect(find.textContaining('RSSI'), findsNothing);
      expect(find.text('LinX'), findsOneWidget);
      source.add(live('nearer', 'AiDEX-SYNTHETIC1', rssi: -25));
      await source.close();
      await tester.pumpAndSettle();
      expect(buttons, findsNWidgets(2));
      expect(find.textContaining('SYNTHETIC'), findsNothing);
      expect(find.textContaining('farther'), findsNothing);
      expect(find.textContaining('••••TIC2'), findsOneWidget);
      await tester.tap(find.textContaining('••••TIC2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('SYNTHETIC2'), findsOneWidget);
      expect(find.textContaining('SYNTHETIC1'), findsNothing);
      await tester.tap(find.textContaining('SYNTHETIC2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('SYNTHETIC'), findsNothing);
      expect(find.textContaining('Check the last four'), findsOneWidget);
      expect(find.bySemanticsLabel('Connect · LinX · TIC2'), findsOneWidget);
      expect(radio.attempts, isEmpty);
      radio.open = () async => throw BleFailure(
        kind: BleFailureKind.bondRejected,
        operation: BleOperation.connect,
        diagnosticCode: 'test.stop',
      );
      await tester.tap(buttons.last);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(radio.attempts, ['farther']);
      expect(app.sensors, isEmpty);
      expect(preferences.getString('openHealth.lastSensor'), isNull);
      expect(preferences.getString('openHealth.history.fixture'), 'preserved');
      expect(
        preferences.getKeys().any(
          (key) => preferences.get(key).toString().contains('synthetic2'),
        ),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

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
      expect(radio.link.reads, isEmpty);
      expect(app.checkingBetaSensor, isFalse);
      expect(app.snapshot, isNull);
      expect(app.archivedSensors, isEmpty);
      expect(app.logs, isEmpty);
      expect(preferences.getKeys(), {'openHealth.history.fixture'});
      expect(preferences.getString('openHealth.history.fixture'), 'preserved');
    },
  );

  for (final (model, expected) in [
    ('GS1', BetaCheckResult.sibionicsGs1),
    ('GS3', BetaCheckResult.sibionicsGs3),
    ('unrecognized', BetaCheckResult.matched),
  ]) {
    testCheck('FF30 shows only a fixed label for the reported $model model', (
      tester,
    ) async {
      final sensor = await discover(tester);
      final link = radio.link;
      link.services = () async => [..._services, _deviceInfo];
      link.readField = (id) async =>
          (id == '2a24' ? model : 'SIBIONICS').codeUnits;
      final result = await app.checkBetaSensor(
        sensor,
        confirm: () async => true,
      );
      expect(result, expected);
      expect(
        result.modelLabel,
        expected == BetaCheckResult.matched ? null : 'SIBIONICS $model',
      );
      expect(link.reads, ['2a24', '2a29']);
      expect(link.disconnects, 1);
      expect(app.logs, isEmpty);
      expect(app.snapshot, isNull);
      expect(preferences.getKeys(), {'openHealth.history.fixture'});
    });
  }

  testCheck(
    '5P verifies the model before reading a fresh revision on each attempt',
    (
      tester,
    ) async {
      const service = '00001000-1212-efde-1523-785feabcd123';
      await scanPackets(tester, [
        const BleScanResult(
          deviceId: 'fixture',
          deviceName: 'Anytime0000000000',
          rssi: -50,
        ),
      ]);
      final link = radio.link;
      link.services = () async => [
        const BleService(
          uuid: service,
          characteristics: [
            BleCharacteristicRef(
              serviceUuid: service,
              characteristicUuid: '00001001-1212-efde-1523-785feabcd123',
              properties: BleCharacteristicProperties(notify: true),
            ),
            BleCharacteristicRef(
              serviceUuid: service,
              characteristicUuid: '00001002-1212-efde-1523-785feabcd123',
              properties: BleCharacteristicProperties(
                writeWithoutResponse: true,
              ),
            ),
          ],
        ),
        _deviceInfo,
      ];
      for (final (model, revision, expected) in [
        ('Anytime 5P', 'V1140', BetaCheckResult.anytime5pV1140),
        ('Anytime 5P', 'V1150', BetaCheckResult.anytime5pV1150),
        ('5P', 'unknown', BetaCheckResult.anytime5p),
        ('5P', 'unreadable', BetaCheckResult.anytime5p),
        ('GS1', 'V1150', BetaCheckResult.matched),
      ]) {
        link.reads.clear();
        link.readField = (id) async => switch (id) {
          '2a29' => 'Yuwell'.codeUnits,
          '2a24' => model.codeUnits,
          '2a26' when revision == 'unreadable' => throw StateError('private'),
          '2a26' => revision.codeUnits,
          _ => fail('Unexpected attribute'),
        };
        expect(
          await app.checkBetaSensor(
            app.sensors.single,
            confirm: () async => true,
          ),
          expected,
        );
        expect(link.reads, ['2a24', '2a29', if (model != 'GS1') '2a26']);
      }
      expect(link.disconnects, 5);
      expect(app.archivedSensors, isEmpty);
      expect(preferences.getKeys(), {'openHealth.history.fixture'});
    },
  );

  for (final failure in [
    'changed link',
    'changed link then read error',
    'read error',
    'read timeout',
    'manufacturer error',
    'left scan',
  ]) {
    testCheck('no stale model after $failure', (tester) async {
      final sensor = await discover(tester);
      final link = radio.link;
      link.services = () async => [..._services, _deviceInfo];
      var current = true;
      link.readField = (id) async {
        if (failure == 'read timeout') return Completer<List<int>>().future;
        if (failure.startsWith('changed link')) link.deviceId = 'different';
        if (failure.endsWith('read error') ||
            (failure == 'manufacturer error' && id == '2a29')) {
          throw StateError('private error');
        }
        return (id == '2a24' ? 'GS1' : 'SIBIONICS').codeUnits;
      };
      if (failure == 'left scan') {
        link.close = () async {
          current = false;
        };
      }
      final result = registry.checkBetaSensor(
        sensor,
        confirm: () async => true,
        stillCurrent: () => current,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect(await result, switch (failure) {
        'read error' ||
        'read timeout' ||
        'manufacturer error' => BetaCheckResult.matched,
        _ => BetaCheckResult.unavailable,
      });
      expect(link.reads, [
        '2a24',
        if (failure == 'left scan' || failure == 'manufacturer error') '2a29',
      ]);
      expect(link.disconnects, 1);
      expect(app.lastError, isNull);
      expect(app.logs, isEmpty);
    });
  }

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
