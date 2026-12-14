import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Keep the first save in flight while a second choice is made.
class _DelayedStore extends Fake implements SharedPreferences {
  final firstWrite = Completer<bool>();
  final attempts = <ThemeMode>[];

  @override
  Object? get(String key) => null;

  @override
  Future<bool> setString(String key, String value) async {
    final next = DesignPreferences.decode(value);
    attempts.add(next.mode);
    if (attempts.length == 1) return firstWrite.future;
    if (attempts.length == 2) return true;
    throw StateError('Storage unavailable');
  }
}

Future<void> _launch(WidgetTester tester, {bool connected = false}) async {
  final preferences = await SharedPreferences.getInstance();
  final driver = DemoCgmDriver();
  final controller = CgmAppController(preferences: preferences, driver: driver);
  addTearDown(controller.dispose);
  await controller.initialize();
  if (connected) await controller.connect(driver.scenarioSensor);
  final health = HealthExportController(
    preferences: preferences,
    writesAllowed: false,
  )..initialize();
  addTearDown(health.dispose);
  await tester.pumpWidget(
    OpenGlucoseApp(
      controller: controller,
      preferences: preferences,
      healthExport: health,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 200);
  }
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _openDesign(WidgetTester tester, {bool chinese = false}) async {
  await tester.tap(find.byTooltip(chinese ? '设置' : 'Settings'));
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('settingsOverview')), findsOneWidget);
  await _tap(tester, chinese ? '外观设计' : 'Design');
  expect(find.byType(DesignPane), findsOneWidget);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'openHealth.onboarding.completed': true,
    });
  });

  test('malformed preferences recover defaults field by field', () {
    for (final raw in [null, 3, '{', 'null', '[]', '{"hours":12.5}']) {
      expect(
        DesignPreferences.decode(raw).encode(),
        const DesignPreferences().encode(),
      );
    }
    final restored = DesignPreferences.decode(
      '{"mode":"unknown","size":0,"hours":48,"events":false,"eventColors":"false","band":null}',
    );
    expect(restored.mode, ThemeMode.system);
    expect(restored.size, DesignTextSize.standard);
    expect(restored.hours, 3);
    expect(restored.showEvents, isFalse);
    expect(restored.eventColors, isTrue);
    expect(restored.showRangeBand, isTrue);
  });

  test(
    'a failed save preserves newer choices or restores the last saved one',
    () async {
      final store = _DelayedStore();
      final controller = DesignController(store);
      addTearDown(controller.dispose);
      final first = controller.save(
        const DesignPreferences(mode: ThemeMode.light),
      );
      final second = controller.save(
        const DesignPreferences(mode: ThemeMode.dark),
      );
      await Future<void>.delayed(Duration.zero);
      expect(store.attempts, [ThemeMode.light]);
      expect(controller.value.mode, ThemeMode.dark);
      store.firstWrite.complete(false);
      expect(await first, isFalse);
      expect(await second, isTrue);
      expect(controller.value.mode, ThemeMode.dark);
      expect(await controller.save(const DesignPreferences()), isFalse);
      expect(controller.value.mode, ThemeMode.dark);
      expect(store.attempts, [
        ThemeMode.light,
        ThemeMode.dark,
        ThemeMode.system,
      ]);
    },
  );

  testWidgets(
    'Design follows the system and restores theme and text on relaunch',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final device = tester.platformDispatcher;
      device.textScaleFactorTestValue = 1.2;
      addTearDown(device.clearTextScaleFactorTestValue);
      device.platformBrightnessTestValue = Brightness.dark;
      addTearDown(device.clearPlatformBrightnessTestValue);
      await _launch(tester);
      await _openDesign(tester);
      BuildContext pane() => tester.element(find.byType(DesignPane));
      expect(Theme.of(pane()).brightness, Brightness.dark);
      await _tap(tester, 'Light');
      expect(Theme.of(pane()).brightness, Brightness.light);
      await _tap(tester, 'System');
      expect(Theme.of(pane()).brightness, Brightness.dark);
      device.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(Theme.of(pane()).brightness, Brightness.light);
      await _tap(tester, 'Dark');
      await _tap(tester, 'Larger');
      expect(Theme.of(pane()).brightness, Brightness.dark);
      expect(
        MediaQuery.textScalerOf(pane()).scale(16),
        closeTo(16 * 1.2 * 1.25, .01),
      );

      // Drop both the widget state and the preferences client cache.
      await tester.pumpWidget(const SizedBox.shrink());
      SharedPreferences.resetStatic();
      await _launch(tester);
      final home = tester.element(find.byTooltip('Settings'));
      expect(Theme.of(home).brightness, Brightness.dark);
      expect(MediaQuery.textScalerOf(home).scale(16), closeTo(24, .01));
      await _openDesign(tester);
      await _tap(tester, 'Reset design');
      expect(Theme.of(pane()).brightness, Brightness.light);
      expect(MediaQuery.textScalerOf(pane()).scale(16), closeTo(19.2, .01));
      final preferences = await SharedPreferences.getInstance();
      await preferences.reload();
      expect(
        preferences.getString(DesignController.storageKey),
        const DesignPreferences().encode(),
      );
      expect(preferences.getBool('openHealth.onboarding.completed'), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'chart window and range, event and color switches are independent',
    (tester) async {
      await _launch(tester, connected: true);
      await _openDesign(tester);
      for (final hour in [6, 12, 3, 24]) {
        await _tap(tester, '${hour}h');
        expect(
          tester
              .widget<GlanceSegments<int>>(find.byType(GlanceSegments<int>))
              .selected,
          hour,
        );
      }
      SwitchListTile option(String label) => tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, label),
      );
      await _tap(tester, 'Shade reference range');
      expect(option('Glucose status colors').value, isTrue);
      await _tap(tester, 'Glucose status colors');
      expect(option('Show events on chart').value, isTrue);
      await _tap(tester, 'Event colors');
      expect(option('Show events on chart').value, isTrue);
      await _tap(tester, 'Show events on chart');
      expect(option('Event colors').onChanged, isNull);
      await _tap(tester, 'Show events on chart');
      expect(option('Event colors').value, isFalse);
      expect(option('Event colors').onChanged, isNotNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(chart.initialHours, 24);
      expect(chart.showRangeBand, isFalse);
      expect(chart.showRangeColors, isFalse);
      expect(chart.showEvents, isTrue);
      expect(chart.eventColors, isFalse);
      expect(
        tester
            .widget<GlanceSegments<int>>(find.byType(GlanceSegments<int>))
            .selected,
        24 * 60,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Chinese Design settings work without a connected sensor', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('openHealth.appLanguage', 'zh-Hans');
    await preferences.setString(DesignController.storageKey, '{');
    await _launch(tester);
    await _openDesign(tester, chinese: true);
    expect(find.text('跟随系统'), findsOneWidget);
    expect(find.text('文字大小'), findsOneWidget);
    await _tap(tester, '深色');
    await _tap(tester, '12小时');
    await _tap(tester, '在图表中显示事件');
    await preferences.reload();
    final stored = DesignPreferences.decode(
      preferences.get(DesignController.storageKey),
    );
    expect(stored.mode, ThemeMode.dark);
    expect(stored.hours, 12);
    expect(stored.showEvents, isFalse);
    expect(stored.eventColors, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
