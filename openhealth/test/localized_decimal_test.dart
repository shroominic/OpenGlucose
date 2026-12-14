import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:openglucose/src/app_localizations_extension.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_display_settings.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:openglucose/src/journal/meal_glucose.dart';
import 'package:openglucose/src/trends/glance_trends.dart';

const _mmol = DisplayPreferences(unit: GlucoseUnit.mmolL);
final _now = DateTime(2026, 6, 1, 12);

CgmReading _reading(int minute, double value) => CgmReading(
  source: CgmRecordSource.vendor,
  valueMgdl: value,
  recordedAt: _now.add(Duration(minutes: minute)),
);

Widget _app(String language, Widget body) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

void main() {
  test('display punctuation preserves signs, precision and trailing zeros', () {
    for (final language in AppLanguage.values) {
      final comma = const {
        'fr',
        'de',
        'es',
      }.contains(language.nativePayloadCode);
      expect(language.localizeDecimal('+2.0'), comma ? '+2,0' : '+2.0');
      expect(language.localizeDecimal('−0.05'), comma ? '−0,05' : '−0.05');
      expect(language.localizeDecimal('120'), '120');
      expect(
        language.localizeDecimal('3.89–3.94'),
        comma ? '3,89–3,94' : '3.89–3.94',
      );
    }
    expect(_mmol.targetLabel, '3.9–6.7');
    expect(_mmol.formatDisplayValue(5), '5.0');
  });

  testWidgets(
    'readout, chart ticks and accessibility use the selected language',
    (
      tester,
    ) async {
      final readings = [_reading(-5, 90), _reading(0, 108)];
      for (final language in ['fr', 'es', 'de', 'zh', 'en']) {
        final locale = Locale(language);
        final l10n = lookupAppLocalizations(locale);
        final separator = const {'fr', 'es', 'de'}.contains(language)
            ? ','
            : '.';
        await tester.pumpWidget(
          _app(
            language,
            Column(
              children: [
                GlanceReadout(
                  readings: readings,
                  latest: readings.last,
                  selected: null,
                  preferences: _mmol,
                  now: _now,
                  showRangeColors: true,
                  onReturn: () {},
                ),
                Expanded(
                  child: CgmDashboardChart(
                    readings: readings,
                    preferences: _mmol,
                    historySync: const CgmHistorySyncState(),
                    now: _now,
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('6${separator}0'), findsOneWidget);
        expect(find.text('3${separator}9'), findsOneWidget);
        expect(find.text('6${separator}7'), findsOneWidget);
        final chart = tester.getSemantics(
          find.bySemanticsLabel(l10n.glucoseHistory),
        );
        expect(chart.hint, contains('3${separator}9–6${separator}7 mmol/L'));
        expect(chart.value, contains('6${separator}0 mmol/L'));
      }
    },
  );

  testWidgets(
    'changing languages keeps uncommitted edits and exact untouched limits',
    (
      tester,
    ) async {
      DisplayPreferences? saved;
      final edit = Builder(
        builder: (context) => TextButton(
          onPressed: () => showGlanceDisplaySettings(
            context,
            initial: _mmol,
            onSave: (value) async {
              saved = value;
              return true;
            },
          ),
          child: const Text('Edit'),
        ),
      );
      await tester.pumpWidget(_app('fr', edit));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final low = find.byKey(const ValueKey('referenceLow'));
      final high = find.byKey(const ValueKey('referenceHigh'));
      expect(tester.widget<TextField>(low).controller!.text, '3,9');
      expect(tester.widget<TextField>(high).controller!.text, '6,7');
      await tester.enterText(high, '7,5');
      await tester.pumpAndSettle();
      expect(find.text('3,9–7,5 mmol/L'), findsOneWidget);
      await tester.pumpWidget(_app('en', edit));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(low).controller!.text, '3.9');
      expect(tester.widget<TextField>(high).controller!.text, '7,5');
      final save = find.text('Save settings');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved!.targetLowMgdl, 70);
      expect(saved!.targetHighMgdl, 135);
    },
  );

  testWidgets('trends keep distinct limits and meal changes keep their sign', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        'de',
        GlanceTrends(
          readings: const [],
          preferences: _mmol.copyWith(targetHighMgdl: 71),
          now: _now,
          isSampleData: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3,89–3,94 mmol/L'), findsOneWidget);
    final meal = JournalKind.meal.create(start: _now, id: 'meal');
    final data = MealGlucoseData(
      preferences: _mmol,
      now: _now.add(const Duration(hours: 2)),
      readings: [
        for (var minute = -30; minute <= 120; minute += 5)
          _reading(minute, minute == 35 ? 126 : 90),
      ],
    );
    await tester.pumpWidget(_app('es', data.detailsFor(meal, [meal])!));
    await tester.pumpAndSettle();
    expect(find.text('5,0 mmol/L'), findsOneWidget);
    expect(find.text('7,0 mmol/L'), findsOneWidget);
    expect(find.text('+2,0 mmol/L'), findsOneWidget);
  });
}
