import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/display_preferences_store.dart';
import 'package:openglucose/src/glance_display_settings.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Finder _low = find.byKey(const ValueKey('referenceLow'));
final Finder _high = find.byKey(const ValueKey('referenceHigh'));

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _edit(
  WidgetTester tester,
  DisplayPreferences initial,
  Future<bool> Function(DisplayPreferences) save,
) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showGlanceDisplaySettings(
              context,
              initial: initial,
              onSave: save,
            ),
            child: const Text('Edit'),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, find.text('Edit'));
}

void main() {
  testWidgets('reset changes only the limits and updates both dashboard tabs', (
    tester,
  ) async {
    const initial = DisplayPreferences(
      targetHighMgdl: 180,
      calibrationScale: 1.1,
      calibrationOffset: 3,
      cropFirstSamples: 2,
    );
    SharedPreferences.setMockInitialValues({
      'openHealth.onboarding.completed': true,
      'openHealth.displayPreferences': jsonEncode(initial.toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
    final driver = DemoCgmDriver();
    final controller = CgmAppController(preferences: prefs, driver: driver);
    addTearDown(controller.dispose);
    await controller.initialize();
    await controller.connect(driver.scenarioSensor);
    final health = HealthExportController(
      preferences: prefs,
      writesAllowed: false,
    )..initialize();
    addTearDown(health.dispose);
    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        healthExport: health,
        preferences: prefs,
      ),
    );
    await tester.pumpAndSettle();
    final edit = find.byKey(const ValueKey('editReferenceRange'));
    expect(find.text('70–180 mg/dL'), findsOneWidget);
    await _tap(tester, edit);
    await _tap(tester, find.text('Use default'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(controller.displayPreferences.toJson(), initial.toJson());
    await _tap(tester, find.byTooltip('Settings'));
    await _tap(tester, find.text('Glucose & display'));
    expect(tester.widget<TextField>(_high).controller!.text, '180');
    await _tap(tester, find.text('Use default'));
    await _tap(tester, find.text('Dots'));
    await _tap(tester, find.text('mmol/L').first);
    expect(tester.widget<TextField>(_high).controller!.text, '6.7');
    await _tap(tester, find.text('Save settings'));
    expect(find.text('3.9–6.7 mmol/L'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('3.9–6.7 mmol/L'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('glance-trends')));
    expect(find.text('3.9–6.7 mmol/L'), findsOneWidget);
    await _tap(tester, edit);
    await tester.enterText(_high, '7,5');
    await _tap(tester, find.text('Save settings'));
    expect(find.text('3.9–7.5 mmol/L'), findsOneWidget);
    final saved = initial.copyWith(
      unit: GlucoseUnit.mmolL,
      chartStyle: ChartStyle.dots,
      targetHighMgdl: 135,
    );
    await prefs.reload();
    expect(DisplayPreferencesStore(prefs).load().toJson(), saved.toJson());
    expect(controller.displayPreferences.toJson(), saved.toJson());
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('invalid input and failed writes keep the draft available', (
    tester,
  ) async {
    var attempts = 0;
    await _edit(tester, const DisplayPreferences(), (value) async {
      attempts++;
      expect(value.targetLabel, '70–125');
      return attempts > 1;
    });
    for (final bad in ['', '0', '70', '60', 'NaN', 'Infinity', '1e300']) {
      await tester.enterText(_high, bad);
      await _tap(tester, find.text('Save settings'));
      expect(find.textContaining('Enter two positive limits'), findsOneWidget);
    }
    expect(attempts, 0);
    await tester.enterText(_high, '125');
    await _tap(tester, find.text('Save settings'));
    expect(find.textContaining('Could not save display'), findsOneWidget);
    expect(tester.widget<TextField>(_high).controller!.text, '125');
    await _tap(tester, find.text('Save settings'));
    expect(find.text('Edit'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('close limits remain distinct after switching units twice', (
    tester,
  ) async {
    const initial = DisplayPreferences(targetHighMgdl: 71);
    DisplayPreferences? result;
    await _edit(tester, initial, (value) async {
      result = value;
      return true;
    });
    await _tap(tester, find.text('mmol/L').first);
    expect(find.text('3.89–3.94 mmol/L'), findsOneWidget);
    await _tap(tester, find.text('mg/dL').first);
    expect(tester.widget<TextField>(_low).controller!.text, '70');
    expect(tester.widget<TextField>(_high).controller!.text, '71');
    await _tap(tester, find.text('Save settings'));
    expect(result?.toJson(), initial.toJson());
  });

  test('exact fractional edits stay visible in the selected unit', () {
    const prefs = DisplayPreferences(
      targetLowMgdl: 70.4,
      targetHighMgdl: 119.6,
    );
    expect(prefs.targetLabel, '70.4–119.6');
    final narrow = prefs.copyWith(
      unit: GlucoseUnit.mmolL,
      targetLowMgdl: 70,
      targetHighMgdl: 70.01,
    );
    expect(narrow.targetLowLabel, isNot(narrow.targetHighLabel));
  });
}
