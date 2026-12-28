import 'dart:async';
import 'dart:convert';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/driver_factory_io.dart';
import 'package:openglucose/src/sensor_label.dart';
import 'package:openglucose/src/sensor_setup_tools.dart';
import 'package:openglucose/src/sensor_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Radio extends Fake implements BleTransport {
  final sources = <StreamController<BleScanResult>>[];
  final attempts = <String>[];

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    final source = StreamController<BleScanResult>();
    sources.add(source);
    return source.stream;
  }

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) {
    attempts.add(deviceId);
    return Completer<BleConnection>().future;
  }
}

BleScanResult _live(String id, String name) => BleScanResult(
  deviceId: id,
  deviceName: name,
  serviceUuids: const ['181F'],
  rssi: -60,
  manufacturerData: const [BleManufacturerData(companyId: 0x59, bytes: [])],
);

void main() {
  const camera = MethodChannel('com.openglucose.app/sensor_qr');
  late _Radio radio;
  late CgmAppController app;
  late SharedPreferences preferences;
  late Object? Function() scanResult;
  late List<MethodCall> calls;

  void flow(String label, WidgetTesterCallback body) {
    testWidgets(label, (tester) async {
      SharedPreferences.setMockInitialValues({});
      preferences = await SharedPreferences.getInstance();
      radio = _Radio();
      app = CgmAppController(
        preferences: preferences,
        driver: buildNativeRegistry(radio),
      );
      calls = [];
      scanResult = () => 'SYNTHETIC1';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(camera, (
        call,
      ) async {
        calls.add(call);
        return switch (call.method) {
          'isAvailable' => true,
          'canPickPhoto' => true,
          'scan' || 'pickPhoto' => scanResult(),
          _ => null,
        };
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListenableBuilder(
              listenable: app,
              builder: (_, _) => SensorSetupTools(controller: app),
            ),
          ),
        ),
      );
      await tester.pump();
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox());
        app.dispose();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          camera,
          null,
        );
      }
    });
  }

  Future<void> tapScan(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('scanSensorLabel')));
    await tester.pump();
    await tester.pump();
  }

  Future<void> answer(WidgetTester tester, List<BleScanResult> packets) async {
    final source = radio.sources.last;
    packets.forEach(source.add);
    await tester.pump();
    unawaited(source.close());
    await tester.pump();
    await tester.pump();
  }

  const connect = ValueKey('connectPackageMatch');

  flow('manual serial is private by default and re-masks on app switch', (
    tester,
  ) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    await tester.tap(find.byKey(const ValueKey('enterSensorSerial')));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    bool masked() => tester.widget<TextField>(field).obscureText;
    await tester.enterText(field, 'SYNTHETIC1');
    await tester.pumpAndSettle();
    expect(masked(), isTrue);
    await tester.tap(find.byTooltip('Show serial number'));
    await tester.pumpAndSettle();
    expect(masked(), isFalse);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(masked(), isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(masked(), isTrue);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(radio.sources, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(radio.attempts, isEmpty);
  });

  flow('manual serial requires a full match and an explicit confirmation', (
    tester,
  ) async {
    await tester.tap(find.byKey(const ValueKey('enterSensorSerial')));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, 'TIC1');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(field, 'synthetic1');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await answer(tester, [
      _live('other', 'LinX-ANOTHETIC1'),
      _live('mine', 'AiDEX-SYNTHETIC1'),
    ]);
    await tester.pumpAndSettle();
    expect(find.byKey(connect), findsOneWidget);
    expect(radio.attempts, isEmpty);
    expect(
      calls.where((c) => ['scan', 'pickPhoto'].contains(c.method)),
      isEmpty,
    );
    expect(find.textContaining('SYNTHETIC'), findsNothing);
    await tester.tap(find.byKey(connect));
    await tester.pump();
    expect(radio.attempts, ['mine']);
    await tester.pump(const Duration(minutes: 2));
  });

  flow(
    'a photo starts no camera, and dismissal or unreadable photos start no scan',
    (tester) async {
      final pick = find.byKey(const ValueKey('pickSensorPhoto'));
      scanResult = () => null;
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      scanResult = () => throw PlatformException(code: 'unreadable');
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(find.textContaining('Choose a photo with one'), findsOneWidget);
      expect(radio.sources, isEmpty);
      expect(calls.any((call) => call.method == 'scan'), isFalse);
    },
  );

  flow(
    'a saved label uses the same duplicate and transfer guards as the camera',
    (tester) async {
      await tester.tap(find.byKey(const ValueKey('pickSensorPhoto')));
      await tester.pump();
      await tester.pump();
      expect(calls.last.method, 'pickPhoto');
      await answer(tester, [
        _live('a', 'AiDEX-SYNTHETIC1'),
        _live('b', 'LinX-SYNTHETIC1'),
      ]);
      expect(find.byKey(connect), findsNothing);
      expect(find.textContaining('Several devices match'), findsOneWidget);
      expect(radio.attempts, isEmpty);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    },
  );

  flow('a full serial separates two sensors with the same ending', (
    tester,
  ) async {
    await tapScan(tester);
    expect(calls.last.arguments, {
      'title': isNotEmpty,
      'hint': isNotEmpty,
      'cancel': isNotEmpty,
    });
    await answer(tester, [
      _live('near', 'AiDEX-ANOTHETIC1'),
      _live('mine', 'AiDEX-SYNTHETIC1'),
    ]);
    // The manual list stays ambiguous. Only the complete label resolves it.
    for (final sensor in app.sensors) {
      expect(app.scanSelection(sensor), ScanSelection.ambiguous);
    }
    expect(radio.attempts, isEmpty, reason: 'a match never connects by itself');
    await tester.tap(find.byKey(connect));
    await tester.pump();
    expect(radio.attempts, ['mine']);
    for (final key in preferences.getKeys()) {
      if (key == 'openHealth.lastSensor') continue;
      expect('${preferences.get(key)}', isNot(contains('SYNTHETIC1')));
    }
    await tester.pump(const Duration(minutes: 2));
  });

  flow('Cancel after a match leaves the sensor alone', (tester) async {
    await tapScan(tester);
    await answer(tester, [_live('mine', 'AiDEX-SYNTHETIC1')]);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(radio.attempts, isEmpty);
    expect(app.snapshot, isNull);
  });

  flow('only absent or unrecognized results say sensor not found', (
    tester,
  ) async {
    for (final packets in [
      <BleScanResult>[],
      [_live('other', 'AiDEX-SYNTHETIC2')],
      [_live('a', '')],
    ]) {
      await tapScan(tester);
      await answer(tester, packets);
      expect(find.text('Sensor not found'), findsOneWidget);
      expect(find.byKey(connect), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    }
    expect(radio.attempts, isEmpty);
  });

  flow('a conflicting scan is distinct from duplicate package serials', (
    tester,
  ) async {
    scanResult = () => 'AiDEX-SYNTHETIC1';
    final first = _live('a', 'AiDEX-SYNTHETIC1');
    for (final (packets, message) in [
      ([first, _live('b', 'LinX-SYNTHETIC1')], 'Several devices match'),
      (
        [first, _live('a', 'AiDEX-SYNTHETIC2')],
        'identify this sensor uniquely',
      ),
      (
        [
          first,
          _live('b', 'AiDEX-SYNTHETIC2'),
          _live('b', 'AiDEX-SYNTHETIC3'),
        ],
        'identify this sensor uniquely',
      ),
    ]) {
      await tapScan(tester);
      await answer(tester, packets);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.text('Sensor not found'), findsNothing);
      expect(find.textContaining('SYNTHETIC'), findsNothing);
      expect(find.byKey(connect), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    }
    expect(radio.attempts, isEmpty);
  });

  flow('a printed family cannot select another family with the same serial', (
    tester,
  ) async {
    scanResult = () => 'LinX-SYNTHETIC1';
    await tapScan(tester);
    await answer(tester, [_live('mine', 'AiDEX-SYNTHETIC1')]);
    expect(find.text('Sensor not found'), findsOneWidget);
    expect(find.byKey(connect), findsNothing);
    expect(radio.attempts, isEmpty);
  });

  flow('interrupted unpairing keeps its recovery message and marker', (
    tester,
  ) async {
    final key = sensorTransferKey('aidex', 'serial:SYNTHETIC1');
    for (final (marker, message) in [
      ('sensor-accepted', 'finish unpairing in OpenGlucose'),
      ('outcome-unknown', 'Do not reconnect'),
    ]) {
      await preferences.setString(key, marker);
      await tapScan(tester);
      await answer(tester, [_live('mine', 'AiDEX-SYNTHETIC1')]);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.text('Sensor not found'), findsNothing);
      expect(find.byKey(connect), findsNothing);
      await tester.pump(const Duration(seconds: 61));
      expect(find.textContaining(message), findsOneWidget);
      expect(find.textContaining('Scan again'), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(preferences.getString(key), marker);
    }
    expect(radio.attempts, isEmpty);
  });

  flow('a failed scan cannot confirm a partial package match', (
    tester,
  ) async {
    await tapScan(tester);
    final source = radio.sources.last;
    source
      ..add(_live('mine', 'AiDEX-SYNTHETIC1'))
      ..addError(StateError('private'));
    unawaited(source.close());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sensor scan could not be completed'),
      findsOneWidget,
    );
    expect(find.textContaining('private'), findsNothing);
    expect(find.text('Sensor not found'), findsNothing);
    expect(find.byKey(connect), findsNothing);
    expect(radio.attempts, isEmpty);
  });

  flow('a different label on a pending transfer peer cannot authorize it', (
    tester,
  ) async {
    const old = 'serial:SYNTHETIC2';
    final key = sensorTransferKey('aidex', old);
    await preferences.setString(key, 'sensor-accepted');
    await preferences.setString(
      'openHealth.sensorArchive',
      jsonEncode([
        {
          'id': 'fixture',
          'driverId': 'aidex',
          'deviceId': 'mine',
          'storageKey': old,
          'historyKey': 'openHealth.history.archive.fixture',
        },
      ]),
    );
    await app.initialize();
    await tapScan(tester);
    await answer(tester, [_live('mine', 'AiDEX-SYNTHETIC1')]);
    expect(find.textContaining('Check the unpairing status'), findsOneWidget);
    expect(find.byKey(connect), findsNothing);
    expect(preferences.getString(key), 'sensor-accepted');
    expect(radio.attempts, isEmpty);
  });

  flow('a new scan invalidates an identical package match before Connect', (
    tester,
  ) async {
    final packets = [_live('mine', 'AiDEX-SYNTHETIC1')];
    await tapScan(tester);
    await answer(tester, packets);
    final first = app.sensors.single;
    final rescan = app.scan();
    await tester.pump();
    await answer(tester, packets);
    await rescan;
    expect(
      await app.connectScannedSensor(
        first,
        label: SensorLabel.parse('SYNTHETIC1'),
      ),
      isFalse,
    );
    await tester.tap(find.byKey(connect));
    await tester.pumpAndSettle();
    expect(find.textContaining('out of date'), findsOneWidget);
    expect(find.byKey(connect), findsNothing);
    expect(radio.attempts, isEmpty);
  });

  flow('a match expires after one minute and in the background', (
    tester,
  ) async {
    for (final expire in [
      () => tester.pump(const Duration(seconds: 61)),
      () async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
      },
    ]) {
      await tapScan(tester);
      await answer(tester, [_live('mine', 'AiDEX-SYNTHETIC1')]);
      expect(find.byKey(connect), findsOneWidget);
      await expire();
      await tester.pump();
      expect(find.byKey(connect), findsNothing);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    }
    expect(radio.attempts, isEmpty);
  });

  flow('camera refusal, failure and foreign codes never start Bluetooth', (
    tester,
  ) async {
    for (final (result, message) in <(Object? Function(), String)>[
      (() => throw PlatformException(code: 'denied'), 'Camera access is off'),
      (() => throw PlatformException(code: 'failed'), 'could not be scanned'),
      (() => 'https://example.com/SYNTHETIC1', 'does not contain a serial'),
    ]) {
      scanResult = result;
      await tapScan(tester);
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.textContaining(message), findsOneWidget);
      ScaffoldMessenger.of(
        tester.element(find.byType(SensorSetupTools)),
      ).clearSnackBars();
      await tester.pumpAndSettle();
    }
    scanResult = () => null;
    await tapScan(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(radio.sources, isEmpty);
  });

  test('a label is not accepted without a finished scan', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = CgmAppController(
      preferences: await SharedPreferences.getInstance(),
      driver: buildNativeRegistry(_Radio()),
    );
    addTearDown(controller.dispose);
    expect(controller.matchPackage(SensorLabel.parse('SYNTHETIC1')!), isNull);
  });
}
