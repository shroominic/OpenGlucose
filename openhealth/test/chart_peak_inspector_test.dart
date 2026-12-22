import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/chart_peak_inspector.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/health_chart_reader.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/mock_scenarios.dart';

final _now = DateTime.utc(2026, 1, 6, 12);
DateTime _ago(int minutes) => _now.subtract(Duration(minutes: minutes));

CgmReading _sample(int ago, double value) => CgmReading(
  recordedAt: _ago(ago),
  valueMgdl: value,
  source: CgmRecordSource.vendor,
);
final List<CgmReading> _readings = [
  for (var i = 180; i >= 0; i -= 5) _sample(i, i == 90 ? 153 : 101),
];
const _sync = CgmSessionSnapshot(
  stage: CgmSyncStage.ready,
  statusText: '',
  sensor: MockScenarioCatalog.sensor,
  capabilities: CgmCapabilities(supportsHistory: true),
  sessionInfo: CgmSessionInfo(elapsedMinutes: 300),
  historySync: CgmHistorySyncState(inProgress: true),
);
final Finder _open = find.byKey(const ValueKey('chart-peaks'));
final Finder _plot = find
    .descendant(
      of: find.byType(CgmDashboardChart),
      matching: find.byType(CustomPaint),
    )
    .first;

Widget _app(Widget child, {String language = 'en', double scale = 1}) =>
    MaterialApp(
      theme: glanceTheme(Brightness.dark),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      locale: Locale(language),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            textScaler: TextScaler.linear(scale),
          ),
          child: child,
        ),
      ),
    );

Widget _screen({
  List<CgmReading>? readings,
  ChartStyle style = ChartStyle.line,
}) => _app(
  GlanceDashboard(
    sample: true,
    clock: _now,
    snapshot: _sync,
    preferences: DisplayPreferences(chartStyle: style),
    readings: readings ?? _readings,
    latest: _readings.last,
  ),
);

Offset _circle(WidgetTester tester, double radius) {
  late Offset center;
  expect(
    _plot,
    paints..something((method, args) {
      if (method != #drawCircle || args[1] != radius) return false;
      center = args.first as Offset;
      return true;
    }),
  );
  return tester.getTopLeft(_plot) + center;
}

void main() {
  for (final style in ChartStyle.values) {
    testWidgets(
      'a ${style.name} ring opens the actual peak, and back returns to Now',
      (tester) async {
        await tester.pumpWidget(_screen(style: style));
        expect(find.byTooltip('Inspect peaks'), findsOneWidget);
        await tester.tapAt(_circle(tester, 5));
        await tester.pumpAndSettle();
        expect(find.text('Peak'), findsOneWidget);
        expect(find.byTooltip('Previous peak'), findsNothing);
        expect(find.byTooltip('Next peak'), findsNothing);
        expect(find.text('153 mg/dL'), findsOneWidget);
        expect(find.text('+52'), findsOneWidget);
        expect(find.textContaining('Syncing'), findsOneWidget);
        final change = find.textContaining('+52 mg/dL from 101 mg/dL');
        expect(change, findsNothing);
        expect(find.textContaining('A peak is'), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(r'\+52 mg/dL from 101 mg/dL')),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('Details'));
        await tester.pumpAndSettle();
        expect(change, findsOneWidget);
        expect(find.textContaining('A peak is'), findsOneWidget);
        expect(find.textContaining('1h 30m since this peak'), findsOneWidget);
        await tester.tap(find.byTooltip('Details'));
        await tester.pumpAndSettle();
        expect(change, findsNothing);
        final chart = tester.widget<CgmDashboardChart>(
          find.byType(CgmDashboardChart),
        );
        expect(chart.focusAt!.isAtSameMomentAs(_ago(90)), isTrue);
        expect(chart.preferences.chartStyle, ChartStyle.line);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ChartPeakInspector), findsNothing);
        expect(
          tester
              .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
              .preferences
              .chartStyle,
          style,
        );
      },
    );
  }

  testWidgets(
    'a dense endpoint still selects the latest reading, even over a peak',
    (tester) async {
      final history = [
        _sample(10080, 90),
        _sample(10, 118),
        _sample(5, 121),
        _sample(0, 120),
      ];
      CgmReading? selected;
      ChartPeak? opened;
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 330,
              height: 290,
              child: CgmDashboardChart(
                initialHours: 168,
                compact: true,
                now: _now,
                preferences: const DisplayPreferences(),
                readings: history,
                historySync: const CgmHistorySyncState(),
                onReadingSelected: (reading) => selected = reading,
                onInspectPeaks: (peak) => opened = peak,
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(_circle(tester, 4.5));
      await tester.pumpAndSettle();
      expect(selected, same(history.last));
      expect(opened, isNull);
      await tester.tap(_open);
      expect(opened!.highest.reading, same(history[2]));
    },
  );

  testWidgets('zoom and a two-finger pinch keep the same instant in focus', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await tester.tap(_open);
    await tester.pumpAndSettle();
    CgmDashboardChart chart() =>
        tester.widget<CgmDashboardChart>(find.byType(CgmDashboardChart));
    expect(chart().initialHours, 3);
    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pumpAndSettle();
    expect(chart().initialHours, 6);
    final center = tester.getCenter(_plot);
    final a = await tester.startGesture(center - const Offset(30, 0));
    final b = await tester.startGesture(center + const Offset(30, 0));
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(-12, 0));
      await b.moveBy(const Offset(12, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(chart().initialHours, 3);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(chart().initialHours, 1);
    expect(chart().focusAt!.isAtSameMomentAs(_ago(90)), isTrue);
    expect(find.text('153 mg/dL'), findsOneWidget);
  });

  testWidgets(
    'narrow split view keeps peak navigation and all earlier events',
    (
      tester,
    ) async {
      const prefs = DisplayPreferences();
      final readings = [
        for (final sample in _readings)
          if (sample.recordedAt == _ago(30)) _sample(30, 145) else sample,
      ];
      final peaks = chartPeaks(
        ChartSeries(
          readings: readings,
          preferences: prefs,
          minutes: 180,
          now: _now,
        ),
        prefs,
      );
      final events = [
        for (final m in [50, 60, 70, 80])
          JournalKind.coffee.create(start: _ago(m)),
      ];
      ChartPeak? selected;
      List<HealthEvent>? opened;
      // A 320-point iPad window leaves 256 points after the navigation rail.
      await tester.binding.setSurfaceSize(const Size(256, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _app(
          ChartPeakInspector(
            peaks: peaks,
            index: 1,
            readings: readings,
            preferences: prefs,
            design: const DesignPreferences(),
            now: _now,
            sync: null,
            events: events,
            onEventTap: (items) => opened = items,
            onSelect: (peak) => selected = peak,
            onAdd: () {},
          ),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(_plot).dy, lessThan(500));
      await tester.tap(find.byTooltip('Previous peak'));
      expect(selected, same(peaks.first));
      final row = find.byKey(const ValueKey('peak-events'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: row, matching: find.text('+2')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('4 events')), findsOneWidget);
      await tester.tap(row);
      expect(opened, events);
    },
  );

  testWidgets('a backfill that invalidates the maximum exits detail', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await tester.tap(_open);
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsOneWidget);
    await tester.pumpWidget(
      _screen(readings: [..._readings, _sample(90, 102)]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GlanceReadout), findsOneWidget);
    expect(_open, findsNothing);
  });

  testWidgets(
    'only visible point events and overlapping intervals enter the two-hour list',
    (tester) async {
      const prefs = DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationOffset: 9,
      );
      final peaks = chartPeaks(
        ChartSeries(
          readings: _readings,
          preferences: prefs,
          minutes: 180,
          now: _now,
        ),
        prefs,
      );
      final meal = JournalKind.meal.create(start: _ago(210));
      final sleep = JournalKind.sleep.create(start: _ago(240), end: _ago(189));
      final events = [
        meal,
        sleep,
        JournalKind.coffee.create(start: _ago(211)),
        JournalKind.note.create(start: _ago(85), text: 'Example'),
        HealthChartEvent(
          id: 'hour',
          source: DataSource.healthConnect,
          kind: HealthChartKind.steps,
          type: HealthEventType.custom,
          timestamp: _ago(130),
          end: _ago(70),
        ),
      ];
      List<HealthEvent>? opened;
      Widget detail({required bool show}) => _app(
        ChartPeakInspector(
          peaks: peaks,
          index: 0,
          readings: _readings,
          preferences: prefs,
          design: DesignPreferences(showEvents: show),
          now: _now,
          sync: null,
          events: events,
          onEventTap: (events) => opened = events,
          onSelect: (_) {},
          onAdd: () {},
        ),
        language: 'de',
        scale: 1.6,
      );
      await tester.binding.setSurfaceSize(const Size(320, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(detail(show: true));
      await tester.pumpAndSettle();
      expect(find.text('9,0 mmol/L'), findsOneWidget);
      final summary = find.byKey(const ValueKey('peak-events'));
      expect(find.byType(JournalEventRow), findsNothing);
      expect(summary, findsOneWidget);
      await tester.ensureVisible(summary);
      await tester.pumpAndSettle();
      await tester.tap(summary);
      expect(opened, [meal, sleep], reason: 'most recent entry first');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(detail(show: false));
      await tester.pumpAndSettle();
      expect(summary, findsNothing);
      expect(find.byType(JournalEventRow), findsNothing);
    },
  );
}
