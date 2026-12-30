import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/trends/daily_profile.dart';
import 'package:openglucose/src/trends/glance_trends.dart';

final now = DateTime(2026, 10, 14, 12);

CgmReading _reading(DateTime? at, double mgdl) => CgmReading(
  recordedAt: at,
  valueMgdl: mgdl,
  source: CgmRecordSource.standard,
);

List<CgmReading> _history() => [
  for (var i = 0; i < 14 * 48; i++)
    _reading(now.subtract(Duration(minutes: i * 30)), i < 7 * 48 ? 108 : 190),
];

Widget _app(
  List<CgmReading> readings, {
  DisplayPreferences preferences = const DisplayPreferences(),
  bool sample = false,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) => MaterialApp(
  theme: glanceTheme(brightness),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: GlanceTrends(
      readings: readings,
      preferences: preferences,
      now: now,
      isSampleData: sample,
    ),
  ),
);

void main() {
  test('gaps count elapsed half hours between readings, never samples', () {
    final end = now.toUtc();
    final start = end.subtract(const Duration(minutes: 30));
    final last = _reading(end, 110);
    final mixed = [
      for (final minute in [16, 1, 6, 0, 21, 26])
        _reading(start.add(Duration(minutes: minute)), 100),
      last,
    ];
    expect(trendGaps([]), isNull);
    expect(trendGaps([last]), isNull);
    expect(trendGaps(mixed), isNull);
    final first = _reading(start, 100);
    expect(
      trendGaps([
        last,
        _reading(start.toLocal(), 100),
        first,
        _reading(start.subtract(const Duration(minutes: 85)), 100),
      ]),
      (count: 2, longest: const Duration(minutes: 85)),
    );
    expect(
      trendGaps([
        last,
        _reading(start.add(const Duration(microseconds: 1)), 100),
      ]),
      isNull,
    );
  });

  testWidgets('gap count and spoken duration follow the selected window', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app([
        _reading(now.subtract(const Duration(days: 2)), 100),
        _reading(now.subtract(const Duration(minutes: 96)), 110),
        _reading(now.subtract(const Duration(minutes: 95)), 100),
        _reading(
          now.subtract(const Duration(minutes: 50)),
          105,
        ).copyWith(isDisplayProvisional: true),
        _reading(now.add(const Duration(hours: 1)), 95),
        _reading(now, 115),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 gaps ≥ 30m · longest 46h 24m'), findsOneWidget);
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    const caption = '1 gap ≥ 30m · longest 1h 35m';
    expect(find.text(caption), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '1 gap of at least 30 minutes between readings. Longest gap 1 hour 35 minutes.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text(caption), findsOneWidget);
  });

  testWidgets('gap summary wraps at 200% text size in every language', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(_app(_history(), locale: locale, textScale: 2));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(locale);
      final minutes = l10n.timeframeMinutesShort(30);
      final caption = find.text(l10n.trendsGapSummary(671, minutes, minutes));
      await tester.ensureVisible(caption);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  test(
    'deduplicates timestamps and calibrates copies of eligible readings only',
    () {
      final recorded = _reading(now, 100);
      final result = trendReadings(
        [
          _reading(now.subtract(const Duration(days: 15)), 100),
          _reading(now.subtract(const Duration(minutes: 1)), double.nan),
          _reading(now.subtract(const Duration(minutes: 2)), 0),
          _reading(now.add(const Duration(seconds: 1)), 190),
          _reading(null, 99),
          recorded.copyWith(isDisplayProvisional: true),
          recorded,
          recorded.copyWith(recordedAt: now.toUtc(), valueMgdl: 190),
        ],
        const DisplayPreferences(calibrationScale: 1.1, calibrationOffset: 5),
        now,
      );
      expect(result.single.valueMgdl, closeTo(115, 1e-8));
      expect(recorded.valueMgdl, 100);
    },
  );

  test(
    'profile weights local dates equally and keeps empty intervals missing',
    () {
      final points = dailyProfile(
        [
          _reading(now, 100),
          _reading(now.add(const Duration(minutes: 5)), 110),
          _reading(now.add(const Duration(minutes: 10)).toUtc(), 120),
          _reading(now.subtract(const Duration(days: 1)), 160),
          _reading(now.subtract(const Duration(hours: 1)), 95),
        ],
        timeframe: AnalyticsTimeframe.last7d,
        now: now.add(const Duration(minutes: 10)),
      );
      expect(points.length, 48);
      expect(points[22]!.median, 95);
      expect(points[23], isNull);
      expect(points[24]!.median, 135);
      expect(points[24]!.p25, 122.5);
      expect(points[24]!.p75, 147.5);
      expect(points[25], isNull);
    },
  );

  test(
    'rolling day keeps both endpoints and does not wrap noon to midnight',
    () {
      final points = dailyProfile(
        [
          _reading(now.subtract(const Duration(days: 1)), 88),
          _reading(now.subtract(const Duration(hours: 12)), 115),
          _reading(now, 110),
        ],
        timeframe: AnalyticsTimeframe.last24h,
        now: now,
      );
      expect(points.first!.median, 88);
      expect(points[24]!.median, 115);
      expect(points.last!.median, 110);
      expect(points.nonNulls, hasLength(3));
    },
  );

  test('24h candles summarize each half hour without changing the median', () {
    final window = [
      for (final (i, value) in [100.0, 120.0, 80.0, 90.0, 110.0].indexed)
        _reading(now.subtract(Duration(minutes: 5 * i)), value),
      _reading(now.subtract(const Duration(hours: 2)), 99),
    ];
    final medians = dailyProfile(
      window,
      timeframe: AnalyticsTimeframe.last24h,
      now: now,
    );
    final candles = dailyProfile(
      window,
      timeframe: AnalyticsTimeframe.last24h,
      now: now,
      includeRollingSpread: true,
    );
    expect(candles.map((p) => p?.median), medians.map((p) => p?.median));
    expect(medians.last!.p05, medians.last!.p95);
    expect(candles.last, (
      p05: 82.0,
      p25: 90.0,
      median: 100.0,
      p75: 110.0,
      p95: 118.0,
    ));
    expect(candles[46], isNull);
    expect(candles[44], medians[44]);
  });

  testWidgets('style changes keep the summary and gaps in the daily profile', (
    tester,
  ) async {
    final window = [
      for (var day = 1; day <= 13; day++)
        for (var slot = 0; slot < 48; slot++)
          if (slot != 10)
            _reading(
              DateTime(now.year, now.month, now.day - day, 0, slot * 30),
              80.0 + day,
            ),
    ];
    final plot = find.byKey(const ValueKey('trendDailyProfile'));
    Future<void> show(ChartStyle style) async {
      await tester.pumpWidget(
        _app(window, preferences: DisplayPreferences(chartStyle: style)),
      );
      await tester.pumpAndSettle();
      expect(find.text('100%'), findsOneWidget);
    }

    await show(ChartStyle.line);
    // Two separate runs, each with two shaded bands and a median line.
    expect(plot, paintsExactlyCountTimes(#drawPath, 6));
    expect(plot, paintsExactlyCountTimes(#drawCircle, 0));
    await show(ChartStyle.dots);
    expect(plot, paintsExactlyCountTimes(#drawPath, 4));
    expect(plot, paintsExactlyCountTimes(#drawCircle, 47));
    await show(ChartStyle.candles);
    // The background contributes one range band and two reference lines.
    expect(plot, paintsExactlyCountTimes(#drawPath, 0));
    expect(plot, paintsExactlyCountTimes(#drawRect, 1 + 47));
    expect(plot, paintsExactlyCountTimes(#drawLine, 2 + 3 * 47));
    final l10n = AppLocalizations.of(tester.element(plot));
    expect(
      find.bySemanticsLabel(
        '${l10n.trendsProfile}. ${l10n.trendsDailyCandlesDescription}',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.trendsDailyCandlesDescription), findsOneWidget);
  });

  testWidgets('a lone median dot keeps its spread without filling gaps', (
    tester,
  ) async {
    final readings = _history().where((reading) {
      final at = reading.recordedAt!;
      return at.minute != 30 || (at.hour != 4 && at.hour != 5);
    }).toList();
    await tester.pumpWidget(
      _app(
        readings,
        preferences: const DisplayPreferences(chartStyle: ChartStyle.dots),
      ),
    );
    await tester.pumpAndSettle();
    final plot = find.byKey(const ValueKey('trendDailyProfile'));
    // 05:00 is the only occupied half hour between two missing buckets.
    // The two continuous runs have paths. The isolated bucket adds both
    // percentile bands to the single reference rectangle.
    expect(plot, paintsExactlyCountTimes(#drawCircle, 46));
    expect(plot, paintsExactlyCountTimes(#drawPath, 4));
    expect(plot, paintsExactlyCountTimes(#drawRect, 3));
  });

  testWidgets('24h candles show spread, flat medians and gaps in Chinese', (
    tester,
  ) async {
    final window = [
      for (var i = 0; i < 48; i++)
        if (i != 15)
          for (var j = 0; j < 3; j++)
            _reading(
              now.subtract(Duration(minutes: 30 * i + 10 * j + 1)),
              i == 0 ? 100 : 90.0 + j * 10,
            ),
    ];
    await tester.pumpWidget(
      _app(
        window,
        preferences: const DisplayPreferences(chartStyle: ChartStyle.candles),
        locale: const Locale('zh'),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(GlanceTrends)),
    );
    await tester.tap(find.text(l10n.timeframeHoursShort(24)));
    await tester.pumpAndSettle();
    final plot = find.byKey(const ValueKey('trendDailyProfile'));
    // A flat interval gets just its median mark. A missing one stays empty.
    expect(plot, paintsExactlyCountTimes(#drawRect, 1 + 46));
    expect(plot, paintsExactlyCountTimes(#drawLine, 2 + 3 * 46 + 1));
    expect(
      find.bySemanticsLabel(
        '${l10n.trendsProfile}. ${l10n.trendsDayCandlesDescription}',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.trendsDetails));
    await tester.pumpAndSettle();
    expect(find.text(l10n.trendsDayCandlesDescription), findsOneWidget);
  });

  testWidgets(
    'covers every window and opens isolated sample details and recap',
    (tester) async {
      await tester.pumpWidget(_app(_history(), sample: true));
      await tester.pumpAndSettle();
      expect(find.text('Readings in range'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      expect(find.text('100%'), findsOneWidget);
      await tester.tap(find.text('24h'));
      await tester.pumpAndSettle();
      expect(find.text('100%'), findsOneWidget);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(find.text('Sample data — not from a sensor'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboardPatternsSection')),
        findsOneWidget,
      );
      expect(find.text('24h'), findsOneWidget);
      await tester.tap(find.text('Open sample weekly recap'));
      await tester.pumpAndSettle();
      expect(find.text('Sample weekly recap'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('sampleWeeklyRecapBanner')),
        findsOneWidget,
      );
    },
  );

  testWidgets('uses adjusted units and target before computing summaries', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _history(),
        preferences: const DisplayPreferences(
          unit: GlucoseUnit.mmolL,
          calibrationOffset: 20,
          targetLowMgdl: 72,
          targetHighMgdl: 126,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('4.0–7.0 mmol/L'), findsOneWidget);
    expect(find.text('Display adjustment applied'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('100% above'), findsOneWidget);
  });

  testWidgets(
    'progress counts unique eligible readings in Trends and Details',
    (tester) async {
      await tester.pumpWidget(
        _app([
          ...List.filled(300, _reading(now, 110)),
          _reading(now.subtract(const Duration(days: 15)), 120),
          _reading(now.add(const Duration(minutes: 1)), 100),
          _reading(
            now.subtract(const Duration(days: 1)),
            110,
          ).copyWith(isDisplayProvisional: true),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('—'), findsNothing);
      expect(find.byKey(const ValueKey('trendRangeValue')), findsNothing);
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsNothing);
      expect(find.text('1 / 288'), findsOneWidget);
      expect(find.text('1 / 10'), findsOneWidget);
      expect(find.text('0h / 9d'), findsOneWidget);
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('patternsInsufficientData')),
        findsOneWidget,
      );
      expect(find.textContaining('1 reading'), findsWidgets);
      expect(find.text('1 / 288'), findsOneWidget);
      expect(find.text('0h / 9d'), findsOneWidget);
    },
  );

  testWidgets('the 24h view requires both the exact span and reading count', (
    tester,
  ) async {
    final first = now.subtract(const Duration(hours: 12));
    final recent = [
      for (var i = 0; i < 23; i++)
        _reading(now.subtract(Duration(minutes: 30 * i)), 100),
    ];
    await tester.pumpWidget(
      _app([
        ...recent,
        _reading(first.add(const Duration(microseconds: 1)), 100),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    final bars = find.byType(LinearProgressIndicator);
    expect(bars, findsNWidgets(2));
    expect(find.text('24 / 24'), findsOneWidget);
    expect(find.text('11h 59m / 12h'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(bars.last).value,
      lessThan(1),
    );
    final span = tester.getSemantics(
      find.bySemanticsLabel('First to last reading'),
    );
    expect(span.value, 'Recorded 11 hours 59 minutes. Minimum 12 hours.');
    expect(find.byKey(const ValueKey('trendDailyProfile')), findsNothing);

    await tester.pumpWidget(_app([...recent.take(22), _reading(first, 100)]));
    await tester.pumpAndSettle();
    expect(find.text('23 / 24'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(bars.last).value, 1);
    expect(find.byKey(const ValueKey('trendDailyProfile')), findsNothing);

    await tester.pumpWidget(_app([...recent, _reading(first, 100)]));
    await tester.pumpAndSettle();
    expect(bars, findsNothing);
    expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets(
    'dense readings across too few local dates still need more days',
    (tester) async {
      final history = [
        for (final day in [0, 1, 4])
          for (var i = 0; i < 50; i++)
            _reading(now.subtract(Duration(days: day, minutes: i)), 100),
      ];
      await tester.pumpWidget(_app(history));
      await tester.pumpAndSettle();
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 4'), findsOneWidget);
      final bars = tester.widgetList<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bars.map((bar) => bar.value), [1, 0.75, 1]);
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsNothing);
      await tester.pumpWidget(
        _app([
          ...history,
          _reading(now.subtract(const Duration(days: 2)), 100),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
    },
  );

  testWidgets('empty progress is localized and wraps at large text sizes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final locale in AppLocalizations.supportedLocales) {
      await tester.pumpWidget(
        _app([], locale: locale, brightness: Brightness.dark, textScale: 2),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(GlanceTrends)),
      );
      expect(find.text(l10n.trendsCoverageHint), findsOneWidget);
      expect(find.text(l10n.trendsCoverageSpan), findsOneWidget);
      final bars = tester.widgetList<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bars.map((bar) => bar.value), [0, 0, 0]);
      await tester.ensureVisible(find.text(l10n.trendsDetails));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.trendsDetails));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(l10n.trendsCoverageSpan), 220);
      expect(find.text('0 / 288'), findsOneWidget);
      final recap = find.byKey(const ValueKey('dashboardWeeklyRecapSection'));
      await tester.scrollUntilVisible(recap, -220);
      await tester.pumpAndSettle();
      await tester.tap(recap);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(l10n.trendsCoverageSpan), 220);
      expect(find.text('0 / 144'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('compact dark recap supports large text across both weeks', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        _history(),
        preferences: const DisplayPreferences(unit: GlucoseUnit.mmolL),
        brightness: Brightness.dark,
        textScale: 2,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    final recap = find.byKey(const ValueKey('dashboardWeeklyRecapSection'));
    await tester.scrollUntilVisible(recap, 260);
    await tester.pumpAndSettle();
    await tester.tap(recap);
    await tester.pumpAndSettle();
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Sun'), 280, scrollable: scroll);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small dark screen supports Chinese and large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        _history(),
        locale: const Locale('zh'),
        brightness: Brightness.dark,
        textScale: 1.8,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('14天'), findsOneWidget);
    await tester.ensureVisible(find.text('详情'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('详情'));
    await tester.pumpAndSettle();
    expect(find.text('每日概况'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
