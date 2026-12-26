import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/health_chart.dart';
import 'package:openglucose/src/health_chart_scope.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/integrations_settings_pane.dart';
import 'package:openglucose/src/wear_glucose.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingPreferences implements SharedPreferences {
  bool saved = true;
  bool canRemove = false;

  @override
  Object? get(String key) => saved;

  @override
  Future<bool> setBool(String key, bool value) async => false;

  @override
  Future<bool> remove(String key) async {
    if (!canRemove) throw StateError('Synthetic failure');
    saved = false;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Phone extends ChangeNotifier implements CgmAppController {
  @override
  bool isMockDriver = false;
  @override
  DisplayPreferences displayPreferences = const DisplayPreferences();
  @override
  CgmSessionSnapshot? snapshot;
  @override
  CgmReading? get dashboardReading => snapshot?.latestReading;
  @override
  List<CgmReading> get visibleHistory => snapshot?.history ?? [];

  void push(CgmReading? reading, {CgmSyncStage stage = CgmSyncStage.ready}) {
    const sensor = DiscoveredSensor(
      driverId: 'test',
      deviceId: 'fixture',
      storageKey: 'test:fixture',
      displayName: 'Sample',
      rssi: -50,
      capabilities: CgmCapabilities(),
    );
    snapshot = reading == null
        ? null
        : CgmSessionSnapshot(
            sensor: sensor,
            stage: stage,
            statusText: 'Sample',
            capabilities: sensor.capabilities,
            latestReading: reading,
            history: [reading],
            sessionInfo: CgmSessionInfo(
              sessionStart: DateTime.now().subtract(const Duration(hours: 4)),
            ),
          );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('openglucose/wear_glucose');
  const exportChannel = MethodChannel('openglucose/health_connect_glucose');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late _Phone phone;
  late HealthChartController chart;
  late SharedPreferences prefs;
  late CgmReading current;
  late WearGlucoseController watch;
  Future<bool> Function()? deliver;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    phone = _Phone();
    current = CgmReading(
      valueMgdl: 108,
      sensorMinute: 240,
      recordedAt: DateTime.now().subtract(const Duration(minutes: 1)),
      source: CgmRecordSource.vendor,
    );
    phone.push(current);
    chart = HealthChartController(preferences: prefs, readsAllowed: true)
      ..initialize();
    watch = WearGlucoseController(
      preferences: prefs,
      controller: phone,
      chart: chart,
    );
    calls.clear();
    deliver = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'update' && deliver != null) return deliver!();
      return true;
    });
  });
  tearDown(() {
    watch.dispose();
    chart.dispose();
    phone.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(exportChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'sends only a current display sample, with units and an expiry',
    () async {
      watch.initialize();
      expect(calls, isEmpty);
      await watch.setEnabled(value: true);
      await pumpEventQueue();
      expect(watch.status, WearGlucoseStatus.sent);
      expect(calls.single.method, 'update');
      expect(calls.single.arguments, {
        'value': '108',
        'unit': 'mg/dL',
        'trend': '',
        'recordedAtMs': current.recordedAt!.millisecondsSinceEpoch,
        'validUntilMs': current.recordedAt!
            .add(const Duration(minutes: 10))
            .millisecondsSinceEpoch,
      });
      phone.push(current);
      expect(calls, hasLength(1));
      phone.displayPreferences = const DisplayPreferences(
        unit: GlucoseUnit.mmolL,
      );
      phone.push(current);
      await pumpEventQueue();
      expect(calls.last.arguments, containsPair('unit', 'mmol/L'));
      expect(calls.last.arguments, containsPair('value', '6.0'));
      expect(prefs.getKeys(), {'openHealth.wearGlucose.enabled'});
      expect(prefs.getBool('openHealth.wearGlucose.enabled'), isTrue);
    },
  );

  test(
    'sample preview and lost or invalid readings clear a prior display',
    () async {
      watch.initialize();
      await watch.setEnabled(value: true);
      chart.setSampleMode(sample: true);
      await pumpEventQueue();
      expect(calls.last.method, 'clear');
      expect(calls.last.arguments, isNull);
      chart.setSampleMode(sample: false);
      for (final invalid in [
        current.copyWith(isDisplayProvisional: true),
        current.copyWith(source: CgmRecordSource.raw),
        current.copyWith(source: CgmRecordSource.calibration),
        current.copyWith(
          recordedAt: DateTime.now().subtract(const Duration(minutes: 11)),
        ),
        current.copyWith(
          recordedAt: DateTime.now().add(const Duration(minutes: 1)),
        ),
        null,
      ]) {
        phone.push(current);
        await pumpEventQueue();
        expect(calls.last.method, 'update');
        phone.push(invalid);
        await pumpEventQueue();
        expect(calls.last.method, 'clear');
      }
      expect(watch.status, WearGlucoseStatus.waiting);
    },
  );

  test(
    'disable preempts an in-flight send and dismisses its late reply',
    () async {
      final ack = Completer<bool>();
      deliver = () => ack.future;
      watch.initialize();
      await watch.setEnabled(value: true);
      await watch.setEnabled(value: false);
      expect(calls.map((e) => e.method), ['update', 'clear']);
      ack.complete(true);
      await pumpEventQueue();
      expect(watch.status, WearGlucoseStatus.waiting);
      expect(watch.enabled, isFalse);
      phone.push(current);
      watch.retry();
      expect(calls, hasLength(2));
    },
  );

  test('failed withdrawal stops sends and can retry without sharing', () async {
    final store = _FailingPreferences();
    watch.dispose();
    watch = WearGlucoseController(
      preferences: store,
      controller: phone,
      chart: chart,
    )..initialize();
    await watch.setEnabled(value: false);
    expect(store.saved, isTrue);
    expect(watch.enabled, isFalse);
    expect(watch.status, WearGlucoseStatus.disableFailed);
    phone.push(current);
    watch.retry();
    await watch.setEnabled(value: true);
    expect(calls.map((c) => c.method), ['update', 'clear']);
    store.canRemove = true;
    await watch.setEnabled(value: false);
    expect(watch.status, WearGlucoseStatus.waiting);
    expect(watch.enabled, isFalse);
    expect(store.saved, isFalse);
    expect(calls.map((c) => c.method), ['update', 'clear', 'clear']);
  });

  test('no transport in mock mode even with a stored opt-in', () async {
    phone.isMockDriver = true;
    await prefs.setBool('openHealth.wearGlucose.enabled', true);
    watch.initialize();
    await watch.setEnabled(value: true);
    expect(watch.supported, isFalse);
    expect(calls, isEmpty);
  });

  testWidgets('Android glucose and watch controls are independent and opt in', (
    tester,
  ) async {
    final exports = <String>[];
    messenger.setMockMethodCallHandler(exportChannel, (call) async {
      exports.add(call.method);
      if (call.method == 'write') return 1;
      return true;
    });
    final export = HealthExportController(
      preferences: prefs,
      healthStateStore: PreferencesHealthStateStore(prefs),
    )..initialize();
    final design = DesignController(prefs);
    addTearDown(export.dispose);
    addTearDown(design.dispose);
    watch.initialize();
    deliver = () async => false;
    await tester.pumpWidget(
      HealthChartScope(
        controller: chart,
        child: WearGlucoseScope(
          controller: watch,
          child: DesignScope(
            controller: design,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: IntegrationsSettingsPane(
                  healthExport: export,
                  controller: phone,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      final item = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(
        item,
        210,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    expect(exports, isEmpty);
    expect(calls, isEmpty);
    await tap('healthExportEnabled');
    expect(exports, ['authorize']);
    expect(find.text('Export to Health Connect'), findsOneWidget);
    await tap('healthExportSync');
    expect(exports, ['authorize', 'hasAuthorization', 'write']);
    expect(calls, isEmpty);
    await tap('wearGlucoseEnabled');
    expect(watch.status, WearGlucoseStatus.unavailable);
    expect(find.textContaining('Couldn’t reach your watch'), findsOneWidget);
    deliver = () async => true;
    await tester.ensureVisible(find.text('Send again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();
    expect(find.text('Sent to watch'), findsOneWidget);
    expect(exports, hasLength(3));
    await tap('wearGlucoseEnabled');
    expect(calls.last.method, 'clear');
    expect(export.enabled, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
