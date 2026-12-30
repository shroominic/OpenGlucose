import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/ai/ai_settings_pane.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/glance_settings.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Settings and About match the application version', () {
    final version = RegExp(
      r'^version: (\S+)\+(\d+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(appBuildLabel, '${version[1]} (${version[2]})');
  });

  testWidgets(
    'settings is a full route and remains accessible without sensor',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
      );
      await controller.initialize();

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

      expect(controller.snapshot, isNull);
      expect(find.byTooltip('Settings'), findsOneWidget);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      final overview = find.byKey(const ValueKey<String>('settingsOverview'));
      expect(overview, findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('No active sensor'), findsOneWidget);
      expect(find.text('Connect a sensor'), findsOneWidget);
      expect(find.text('Sensor archive'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Health Connect'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Health Connect'), findsOneWidget);

      final route = ModalRoute.of(tester.element(overview));
      expect(route, isA<MaterialPageRoute<void>>());
      expect((route! as MaterialPageRoute<void>).fullscreenDialog, isFalse);

      await tester.scrollUntilVisible(
        find.text('Privacy & data'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Privacy & data'));
      await tester.pumpAndSettle();
      expect(find.text('Contact support'), findsOneWidget);
      await tester.ensureVisible(find.text('Privacy policy'));
      await tester.tap(find.text('Privacy policy'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is SelectableText &&
              w.data?.contains('OpenGlucose privacy policy') == true,
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    'Mac hides unsupported integrations and adapts to a narrow window',
    (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = CgmAppController(
        preferences: preferences,
        driver: DemoCgmDriver(),
      );
      await controller.initialize();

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
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settingsColumns')), findsOneWidget);
      expect(find.byType(GlanceAppearance), findsNothing);
      expect(find.text('Appearance'), findsNothing);
      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();
      expect(find.byType(GlanceAppearance), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(
        DesignPreferences.decode(
          preferences.get(DesignController.storageKey),
        ).mode,
        ThemeMode.dark,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('AI & models'), findsOneWidget);
      expect(find.text('Apple Health'), findsNothing);
      expect(find.text('Health Connect'), findsNothing);
      expect(find.text('Data & integrations'), findsOneWidget);
      expect(find.text('Unavailable'), findsNothing);
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.text('70–120 mg/dL'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('AI & models'));
      await tester.pumpAndSettle();
      final pane = find.byType(AiSettingsPane);
      final store = tester.widget<AiSettingsPane>(pane).store;
      expect(store.sessionOnly, isTrue);
      expect(find.text('On-device model'), findsNothing);
      await tester.tap(find.text('Enable cloud AI'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'fixture-key');
      await tester.ensureVisible(find.text('Save provider'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save provider'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use for this session'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('AI & models'));
      await tester.pumpAndSettle();
      expect(tester.widget<AiSettingsPane>(pane).store, same(store));
      expect(find.text('Remove key'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(360, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settingsColumns')), findsNothing);
      expect(find.byType(GlanceAppearance), findsNothing);
      await tester.ensureVisible(find.text('Design'));
      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();
      expect(find.byType(GlanceAppearance), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(GlanceAppearance))).brightness,
        Brightness.dark,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.text('AI & models'), findsOneWidget);
      expect(tester.takeException(), isNull);

      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      expect(await store.hasApiKey(), isFalse);
      controller.dispose();
    },
  );
}
