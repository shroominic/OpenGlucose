import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_scale.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal_event.dart';

final _now = DateTime.utc(2026, 2, 4, 15);
final List<CgmReading> _history = [
  for (final (i, value) in [44.0, 92.0, 310.0].indexed)
    CgmReading(
      source: CgmRecordSource.vendor,
      recordedAt: _now.subtract(Duration(minutes: 10 - i * 5)),
      valueMgdl: value,
    ),
];

DashboardChartScale _scale(DisplayPreferences prefs) => DashboardChartScale(
  plot: const Rect.fromLTWH(5, 10, 280, 250),
  samples: ChartSeries(
    readings: _history,
    preferences: prefs,
    minutes: 180,
    now: _now,
  ).samples,
  preferences: prefs,
  labelHeight: 18,
);

Widget _app({
  DisplayPreferences preferences = const DisplayPreferences(),
  Brightness brightness = Brightness.light,
  bool colors = true,
  bool band = true,
  double scale = 1,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: glanceTheme(brightness),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: SizedBox(
        width: 320,
        height: 246,
        child: CgmDashboardChart(
          readings: _history,
          preferences: preferences,
          historySync: const CgmHistorySyncState(),
          showRangeBand: band,
          showRangeColors: colors,
          compact: true,
          events: [JournalKind.meal.create(start: _now)],
          onEventTap: (_) {},
          now: _now,
        ),
      ),
    ),
  ),
);

void main() {
  test(
    'the scale preserves both excursions and the same geometry in either unit',
    () {
      final mgdl = _scale(const DisplayPreferences());
      final mmol = _scale(const DisplayPreferences(unit: GlucoseUnit.mmolL));
      expect(mgdl.below && mgdl.above, isTrue);
      expect(mgdl.ticks.map((tick) => tick.value), [120, 70]);
      expect(mgdl.y(44), lessThan(mgdl.plot.bottom));
      expect(mgdl.y(310), greaterThan(mgdl.plot.top));
      for (final value in [44.0, 70.0, 92.0, 120.0, 310.0]) {
        expect(mgdl.y(value), closeTo(mmol.y(value / 18), .001));
      }
      for (final tick in mgdl.ticks) {
        expect(tick.labelY, closeTo(mgdl.y(tick.value), .001));
      }
    },
  );

  test('nearby reference labels separate without moving the true limits', () {
    final axis = _scale(
      const DisplayPreferences(targetLowMgdl: 99, targetHighMgdl: 101),
    );
    final high = axis.ticks.singleWhere((tick) => tick.value == 101);
    final low = axis.ticks.singleWhere((tick) => tick.value == 99);
    expect(low.labelY - high.labelY, greaterThanOrEqualTo(18));
    expect(axis.y(low.value) - axis.y(high.value), lessThan(2));
    for (final tick in axis.ticks) {
      for (final other in axis.ticks.where((other) => other != tick)) {
        expect((tick.labelY - other.labelY).abs(), greaterThanOrEqualTo(18));
      }
    }
  });

  testWidgets('the band and status colors can be disabled independently', (
    tester,
  ) async {
    final trace = find
        .descendant(
          of: find.byType(CgmDashboardChart),
          matching: find.byType(CustomPaint),
        )
        .first;
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(_app(brightness: brightness));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(CgmDashboardChart));
      final scheme = Theme.of(context).colorScheme;
      for (final value in ['70', '120']) {
        final style = tester.widget<Text>(find.text(value)).style!;
        expect(style.color, scheme.onSurfaceVariant);
        expect(style.fontWeight, FontWeight.w400);
      }
      expect(trace, paintsExactlyCountTimes(#drawRect, 1));
      expect(trace, paintsExactlyCountTimes(#drawLine, 2));
      expect(
        trace,
        paints
          ..line(color: scheme.outlineVariant)
          ..line(color: scheme.outlineVariant),
      );
      await tester.pumpWidget(_app(brightness: brightness, band: false));
      expect(trace, paintsExactlyCountTimes(#drawRect, 0));
      expect(
        tester.widget<Text>(find.text('120')).style!.color,
        scheme.onSurfaceVariant,
      );
      await tester.pumpWidget(_app(brightness: brightness, colors: false));
      expect(trace, paintsExactlyCountTimes(#drawRect, 1));
      expect(
        tester.widget<Text>(find.text('70')).style!.color,
        scheme.onSurfaceVariant,
      );
    }
  });

  testWidgets(
    'every chart style exposes the converted reference limits to VoiceOver',
    (tester) async {
      for (final style in ChartStyle.values) {
        await tester.pumpWidget(
          _app(
            preferences: DisplayPreferences(
              unit: GlucoseUnit.mmolL,
              chartStyle: style,
            ),
          ),
        );
        expect(find.text('3.9'), findsOneWidget);
        expect(find.text('6.7'), findsOneWidget);
        final chart = tester.getSemantics(
          find.bySemanticsLabel('Glucose history'),
        );
        expect(chart.hint, 'Reference range 3.9–6.7 mmol/L');
      }
    },
  );

  testWidgets(
    'adjacent user limits keep their distinct converted precision',
    (tester) async {
      await tester.pumpWidget(
        _app(
          preferences: const DisplayPreferences(
            unit: GlucoseUnit.mmolL,
            targetHighMgdl: 71,
          ),
        ),
      );
      final low = tester.getRect(find.text('3.89'));
      final high = tester.getRect(find.text('3.94'));
      expect(high.bottom, lessThanOrEqualTo(low.top));
    },
  );

  testWidgets(
    'custom mmol/L labels fit beside events at large text in Chinese',
    (tester) async {
      await tester.pumpWidget(
        _app(
          preferences: const DisplayPreferences(
            unit: GlucoseUnit.mmolL,
            targetLowMgdl: 90,
            targetHighMgdl: 99,
          ),
          scale: 2,
          locale: const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();
      final low = tester.getRect(find.text('5.0'));
      final high = tester.getRect(find.text('5.5'));
      expect(high.bottom, lessThanOrEqualTo(low.top));
      expect(
        low.bottom,
        lessThan(
          tester.getTopLeft(find.byIcon(Icons.restaurant_rounded)).dy,
        ),
      );
      expect(low.bottom, lessThan(tester.getTopLeft(find.text('当前')).dy));
      expect(tester.takeException(), isNull);
    },
  );
}
