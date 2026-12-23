import 'package:cgm_discovery/cgm_discovery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/glance_settings.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/sensor_compatibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _guide({Locale locale = const Locale('en'), double scale = 1}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: glanceTheme(Brightness.dark),
      home: Builder(
        builder: (context) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          child: GlanceSettingsPage(
            title: AppLocalizations.of(context).sensorCompatibility,
            child: const SensorCompatibilityPane(sample: false),
          ),
        ),
      ),
    );

void main() {
  testWidgets('guide is available before scanning and in Sensor settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'openHealth.onboarding.completed': true,
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = CgmAppController(
      preferences: preferences,
      driver: DemoCgmDriver(),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(
      OpenGlucoseApp(
        preferences: preferences,
        controller: controller,
        healthExport: HealthExportController(
          preferences: preferences,
          writesAllowed: false,
        )..initialize(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> visit() async {
      final guide = find.text('Sensor compatibility');
      await tester.ensureVisible(guide);
      await tester.pumpAndSettle();
      await tester.tap(guide);
      await tester.pumpAndSettle();
      expect(find.byType(SensorCompatibilityPane), findsOneWidget);
      expect(find.textContaining('This demo uses sample data'), findsOneWidget);
      expect(find.textContaining('AiDEX'), findsOneWidget);
      expect(find.text('Check connection'), findsNothing);
      expect(find.text('Connect'), findsNothing);
      expect(controller.scanning, isFalse);
      expect(controller.sensors, isEmpty);
      expect(controller.snapshot, isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await visit();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await visit();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('search preserves capability limits and handles unknown models', (
    tester,
  ) async {
    await tester.pumpWidget(_guide());
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final l = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l.sensorGuideSample), findsNothing);
    expect(find.text(l.sensorGuideLive), findsOneWidget);
    expect(find.text(l.sensorGuideVariants), findsOneWidget);
    expect(find.text(l.sensorGuideRequirements), findsOneWidget);
    expect(find.textContaining('unavailable on Mac'), findsNothing);

    for (final (query, family) in [
      ('   sibionics  GS3 ', BetaSensorFamily.sibionics),
      ('cBiO', BetaSensorFamily.sibionics),
      ('5p', BetaSensorFamily.anytime),
      ('CT5', BetaSensorFamily.anytime),
      ('Libre 2', BetaSensorFamily.libre),
    ]) {
      await tester.enterText(field, query);
      await tester.pumpAndSettle();
      expect(find.textContaining(family.displayName), findsOneWidget);
      expect(find.text(l.sensorGuideLive), findsNothing);
      for (final other in BetaSensorFamily.values.where((f) => f != family)) {
        expect(find.textContaining(other.displayName), findsNothing);
      }
      expect(
        find.text(l.sensorGuideCheckDetails),
        family.canCheck ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(l.sensorGuideDiscoveryDetails),
        family.canCheck ? findsNothing : findsOneWidget,
      );
    }

    await tester.enterText(field, 'missing model');
    await tester.pumpAndSettle();
    expect(find.text(l.sensorGuideEmpty), findsOneWidget);
    expect(find.text(l.sensorGuideLive), findsNothing);
    await tester.tap(find.byTooltip('Clear text'));
    await tester.pumpAndSettle();
    expect(find.text(l.sensorGuideEmpty), findsNothing);
    expect(find.text(l.sensorGuideLive), findsOneWidget);
    expect(find.textContaining('LinX'), findsOneWidget);
    for (final family in BetaSensorFamily.values) {
      expect(find.textContaining(family.displayName), findsOneWidget);
    }
  });

  testWidgets('large text can reach every section in all languages', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final locale in AppLocalizations.supportedLocales) {
      final l = lookupAppLocalizations(locale);
      await tester.pumpWidget(_guide(locale: locale, scale: 2));
      await tester.pumpAndSettle();
      expect(find.text(l.sensorCompatibility), findsOneWidget);
      expect(find.text(l.sensorGuideSearch), findsOneWidget);
      expect(find.text(l.sensorGuideCheckDetails), findsOneWidget);
      expect(find.text(l.sensorGuideDiscoveryDetails), findsOneWidget);
      final last = find.text(l.sensorGuideVariants);
      // At this scale a single paragraph can be taller than the viewport.
      await Scrollable.ensureVisible(tester.element(last), alignment: 1);
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(SingleChildScrollView));
      expect(
        tester.getRect(last).bottom,
        inInclusiveRange(
          viewport.top,
          viewport.bottom + 0.1,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
