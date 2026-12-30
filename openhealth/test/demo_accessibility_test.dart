import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/mock_scenarios.dart';

Widget _app(Widget child, {String language = 'en'}) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  locale: Locale(language),
  home: Scaffold(body: SafeArea(child: child)),
);

Widget _demo(VoidCallback onDemo, {String language = 'en'}) {
  final snapshot = MockScenarioCatalog().buildSnapshot(
    MockScenario.activeNormal,
  );
  return _app(
    GlanceDashboard(
      sample: true,
      snapshot: snapshot,
      preferences: const DisplayPreferences(),
      readings: snapshot.history,
      latest: snapshot.history.last,
      onSettings: () async => null,
      onDemo: onDemo,
    ),
    language: language,
  );
}

final Finder _rings = find.bySemanticsLabel(RegExp('^Peak, '));

Widget _chart(int hours, List<int> selected) {
  final snapshot = MockScenarioCatalog().buildSnapshot(
    MockScenario.activeNormal,
  );
  return _app(
    CgmDashboardChart(
      readings: snapshot.history,
      preferences: const DisplayPreferences(),
      historySync: snapshot.historySync,
      initialHours: hours,
      onReadingSelected: (_) {},
      onInspectPeaks: (peak) => selected.add(peak.highest.position),
      askAbout: (_) => false,
    ),
  );
}

void _phone(WidgetTester tester, Size size, {double scale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.display.size = tester.view.physicalSize;
  tester.view.padding = const FakeViewPadding(top: 40);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  for (final language in ['fr', 'es']) {
    testWidgets(
      'small phone retains the full $language demo warning for VoiceOver',
      (tester) async {
        _phone(tester, const Size(320, 568), scale: 2.5);
        var taps = 0;
        await tester.pumpWidget(_demo(() => taps++, language: language));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final l = AppLocalizations.of(
          tester.element(find.byType(GlanceDashboard)),
        );
        expect(find.text(l.glanceSample), findsOneWidget);
        expect(find.bySemanticsLabel(l.demoDataWarning), findsOneWidget);
        await tester.tap(find.text(l.glanceSample));
        expect(taps, 1);
      },
    );
  }

  testWidgets('demo picker and peak actions meet iOS tap target sizes', (
    tester,
  ) async {
    _phone(tester, const Size(375, 667));
    await tester.pumpWidget(_demo(() {}));
    await tester.pumpAndSettle();
    expect(find.text('DEMO DATA — NOT REAL GLUCOSE'), findsOneWidget);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });

  testWidgets('a tap near the edge of a ring action opens its peak', (
    tester,
  ) async {
    _phone(tester, const Size(375, 667));
    final selected = <int>[];
    await tester.pumpWidget(_chart(3, selected));
    await tester.pumpAndSettle();
    final rect = tester.getRect(_rings.first);
    expect(rect.size, const Size(44, 44));
    await tester.tapAt(rect.center + const Offset(0, 20));
    expect(selected, hasLength(1));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });

  testWidgets('a question never intercepts a nearby taller ring', (
    tester,
  ) async {
    _phone(tester, const Size(375, 667));
    final now = DateTime.utc(2026, 1, 10);
    final readings = [
      for (var i = 1440; i >= 0; i -= 5)
        CgmReading(
          source: CgmRecordSource.vendor,
          valueMgdl: i == 300
              ? 148
              : i == 240
              ? 141
              : 100,
          recordedAt: now.subtract(Duration(minutes: i)),
        ),
    ];
    const prefs = DisplayPreferences();
    final samples = ChartSeries(
      readings: readings,
      preferences: prefs,
      minutes: 1440,
    ).samples;
    final peaks = [
      for (final i in [228, 240])
        ChartPeak(
          before: samples[i - 1],
          highest: samples[i],
          after: samples[i + 1],
        ),
    ];
    final selected = <ChartPeak>[];
    await tester.pumpWidget(
      _app(
        SizedBox(
          height: 300,
          child: CgmDashboardChart(
            readings: readings,
            preferences: prefs,
            historySync: const CgmHistorySyncState(),
            initialHours: 24,
            reviewPeaks: peaks,
            onReadingSelected: (_) {},
            onInspectPeaks: selected.add,
            askAbout: (_) => true,
          ),
        ),
      ),
    );
    final ring = find.bySemanticsLabel(RegExp('^Rise to 148 '));
    final badge = find.byIcon(Icons.question_mark_rounded);
    expect(badge, findsOneWidget);
    await tester.tapAt(tester.getCenter(ring));
    await tester.tap(badge);
    expect(selected, peaks);
  });

  testWidgets('a tap between close rings opens only the nearer peak', (
    tester,
  ) async {
    _phone(tester, const Size(375, 667));
    final selected = <int>[];
    await tester.pumpWidget(_chart(24, selected));
    await tester.pumpAndSettle();
    expect(_rings, findsNWidgets(2));
    final centers = [
      tester.getCenter(_rings.first),
      tester.getCenter(_rings.last),
    ]..sort((a, b) => a.dx.compareTo(b.dx));
    final [a, b] = centers;
    expect((a - b).distance, lessThan(36));
    await tester.tapAt(Offset.lerp(a, b, 0.4)!);
    await tester.tapAt(Offset.lerp(a, b, 0.6)!);
    expect(selected, hasLength(2));
    expect(selected.first, lessThan(selected.last));
  });
}
