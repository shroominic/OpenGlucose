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

  testWidgets('insufficient coverage hides the plot and numeric summary', (
    tester,
  ) async {
    await tester.pumpWidget(_app(List.filled(300, _reading(now, 110))));
    await tester.pumpAndSettle();
    expect(find.text('—'), findsOneWidget);
    expect(find.byKey(const ValueKey('trendDailyProfile')), findsNothing);
    expect(
      find.text('More history is needed for this window.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('patternsInsufficientData')),
      findsOneWidget,
    );
    expect(find.textContaining('1 reading'), findsWidgets);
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
