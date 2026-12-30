import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/display_preferences_store.dart';
import 'package:openglucose/src/glance_display_settings.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/sample_dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Finder _low = find.byKey(const ValueKey('referenceLow'));
final Finder _high = find.byKey(const ValueKey('referenceHigh'));
final Finder _editRange = find.byKey(const ValueKey('editReferenceRange'));

/// The range lives in Trends and Settings. Now labels it on the chart.
Future<void> _openRange(WidgetTester tester) async {
  await _tap(tester, find.byKey(const ValueKey('glance-trends')));
  await _tap(tester, _editRange);
}

Future<void> _toNow(WidgetTester tester) =>
    _tap(tester, find.byKey(const ValueKey('glance-now')));

Future<SharedPreferences> _preferences(DisplayPreferences initial) {
  SharedPreferences.setMockInitialValues({
    'openHealth.onboarding.completed': true,
    'openHealth.displayPreferences': jsonEncode(initial.toJson()),
  });
  return SharedPreferences.getInstance();
}

Future<CgmAppController> _pumpDashboard(
  WidgetTester tester,
  SharedPreferences prefs,
) async {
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
  return controller;
}

DisplayPreferences _chartPreferences(WidgetTester tester) => tester
    .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
    .preferences;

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
    final prefs = await _preferences(initial);
    final controller = await _pumpDashboard(tester, prefs);
    expect(_editRange, findsNothing);
    await _openRange(tester);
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
    await _toNow(tester);
    expect(_chartPreferences(tester).targetHighMgdl, 120);
    await _tap(tester, find.byKey(const ValueKey('glance-trends')));
    expect(find.text('3.9–6.7 mmol/L'), findsOneWidget);
    await _tap(tester, _editRange);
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

  testWidgets('saved styles reach the chart and keep the selected window', (
    tester,
  ) async {
    const initial = DisplayPreferences(
      unit: GlucoseUnit.mmolL,
      targetLowMgdl: 72.5,
      targetHighMgdl: 156.5,
      calibrationScale: 1.1,
      calibrationOffset: 3,
      cropFirstSamples: 2,
    );
    final prefs = await _preferences(initial);
    await _pumpDashboard(tester, prefs);
    await _tap(tester, find.text('6h'));
    for (final (label, style) in [
      ('Dots', ChartStyle.dots),
      ('Candles', ChartStyle.candles),
    ]) {
      await _openRange(tester);
      await _tap(tester, find.text(label));
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(isSelected: true, isButton: true),
      );
      await _tap(tester, find.text('Save settings'));
      await _toNow(tester);
      final expected = initial.copyWith(chartStyle: style).toJson();
      expect(_chartPreferences(tester).toJson(), expected);
      expect(
        tester.getSemantics(find.bySemanticsLabel('6 hours')),
        isSemantics(isSelected: true),
      );
      await prefs.reload();
      expect(DisplayPreferencesStore(prefs).load().toJson(), expected);
    }

    await _openRange(tester);
    await _tap(tester, find.text('Line'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _toNow(tester);
    expect(_chartPreferences(tester).chartStyle, ChartStyle.candles);
    await tester.pumpWidget(const SizedBox.shrink());
    await prefs.reload();
    await _pumpDashboard(tester, prefs);
    expect(
      _chartPreferences(tester).toJson(),
      initial.copyWith(chartStyle: ChartStyle.candles).toJson(),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sample chart style changes stay in the preview', (tester) async {
    const initial = DisplayPreferences(chartStyle: ChartStyle.dots);
    final prefs = await _preferences(initial);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SampleDashboardScreen(
          preferences: initial,
          now: DateTime(2025, 2, 4, 17, 15),
        ),
      ),
    );
    expect(_chartPreferences(tester).chartStyle, ChartStyle.dots);
    await _openRange(tester);
    await _tap(tester, find.text('Candles'));
    await _tap(tester, find.text('Save settings'));
    await _toNow(tester);
    expect(_chartPreferences(tester).chartStyle, ChartStyle.candles);
    await prefs.reload();
    expect(DisplayPreferencesStore(prefs).load().toJson(), initial.toJson());
  });

  testWidgets('screen reader can change each chart mode at large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _edit(tester, const DisplayPreferences(), (_) async => true);
    for (final label in ['Dots', 'Candles', 'Line']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      final choice = find.semantics.byLabel(label);
      tester.semantics.tap(choice);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text(label)),
        isSemantics(isButton: true, isSelected: true),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('large chart labels stack without splitting words', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 1080);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    DisplayPreferences? saved;
    await _edit(tester, const DisplayPreferences(), (value) async {
      saved = value;
      return true;
    });
    final dots = find.text('Dots');
    final candles = find.text('Candles');
    expect(
      tester.getTopLeft(candles).dy,
      greaterThan(tester.getBottomLeft(dots).dy),
    );
    expect(tester.getSize(candles).height, tester.getSize(dots).height);
    await _tap(tester, candles);
    final l10n = AppLocalizations.of(tester.element(candles));
    expect(find.text(l10n.chartCandlesHint), findsOneWidget);
    expect(find.text(l10n.chartLineHint), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Save settings'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text('Save settings'));
    expect(saved?.chartStyle, ChartStyle.candles);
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
