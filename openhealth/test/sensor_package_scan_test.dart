import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/driver_factory_io.dart';
import 'package:openglucose/src/sensor_label.dart';
import 'package:openglucose/src/sensor_setup_tools.dart';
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
          'scan' => scanResult(),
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

  flow('a missing, duplicate or conflicting match offers no connection', (
    tester,
  ) async {
    for (final packets in [
      <BleScanResult>[],
      [_live('other', 'AiDEX-SYNTHETIC2')],
      [_live('a', 'AiDEX-SYNTHETIC1'), _live('b', 'LinX-SYNTHETIC1')],
      [_live('a', 'AiDEX-SYNTHETIC1'), _live('a', 'AiDEX-SYNTHETIC2')],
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
