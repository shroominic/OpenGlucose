import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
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
      expect(find.text('AI & models'), findsNothing);
      expect(find.text('Apple Health'), findsNothing);
      expect(find.text('Health Connect'), findsNothing);
      expect(find.text('Data & integrations'), findsNothing);
      expect(find.text('Unavailable'), findsNothing);
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.text('70–120 mg/dL'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.binding.setSurfaceSize(const Size(360, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settingsColumns')), findsNothing);
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.text('AI & models'), findsNothing);
      expect(tester.takeException(), isNull);

      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );
}
