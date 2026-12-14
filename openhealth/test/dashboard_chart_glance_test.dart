import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_events.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal_event.dart';

final _now = DateTime.utc(2026, 1, 2, 1);

CgmReading _sample(int minutesAgo, {double value = 100}) => CgmReading(
  source: CgmRecordSource.vendor,
  valueMgdl: value,
  recordedAt: _now.subtract(Duration(minutes: minutesAgo)),
);

Widget _app({
  List<CgmReading>? readings,
  CgmReading? selected,
  ValueChanged<CgmReading?>? onSelect,
  List<HealthEvent> events = const [],
  ValueChanged<List<HealthEvent>>? onEventTap,
  bool showEvents = true,
  bool eventColors = true,
  bool showRangeColors = true,
  bool muted = false,
  int initialHours = 3,
  double width = 320,
  double scale = 1,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: glanceTheme(Brightness.dark),
  home: Scaffold(
    body: Center(
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: SizedBox(
          width: width,
          height: 300,
          child: CgmDashboardChart(
            readings:
                readings ?? List.generate(37, (i) => _sample(180 - i * 5)),
            historySync: const CgmHistorySyncState(),
            preferences: const DisplayPreferences(),
            compact: true,
            now: _now,
            selectedReading: selected,
            onReadingSelected: onSelect,
            initialHours: initialHours,
            events: events,
            showEvents: showEvents,
            eventColors: eventColors,
            showRangeColors: showRangeColors,
            muted: muted,
            onEventTap: onEventTap,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  test(
    'orders raw timestamps and leaves outages, stale tails and future readings unselectable',
    () {
      final event = _sample(40, value: 190);
      final series = ChartSeries(
        now: _now,
        minutes: 180,
        preferences: const DisplayPreferences(),
        readings: [
          _sample(30),
          _sample(170),
          _sample(165),
          event,
          _sample(35),
          _sample(-1),
          _sample(181),
        ],
      );
      expect(
        series.samples.map((p) => p.reading.recordedAt),
        orderedEquals([
          for (final m in [170, 165, 40, 35, 30]) _sample(m).recordedAt,
        ]),
      );
      expect(series.nearest(.5), isNull);
      expect(series.nearest(1), isNull);
      expect(series.nearest(0), isNull);
      expect(series.samples[series.nearest(140 / 180)!].reading, same(event));
      expect(
        series.maxStep,
        lessThan(const Duration(minutes: 10).inMicroseconds),
      );
    },
  );

  test('dense history keeps exact peaks, calibration and unit conversion', () {
    final series = ChartSeries(
      readings: [
        for (var i = 1440; i >= 0; i--) _sample(i, value: i == 346 ? 223 : 110),
      ],
      preferences: const DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationOffset: 9,
      ),
      minutes: 1440,
      now: _now,
    );
    final point = series.samples[series.nearest((1440 - 346) / 1440)!];
    expect(point.reading.valueMgdl, 223);
    expect(point.value, GlucoseUnit.mmolL.convertFromMgdl(232));
  });

  test('sensor minute archives do not fabricate wall-clock times', () {
    final series = ChartSeries(
      readings: [
        for (final minute in [0, 10, 20])
          CgmReading(
            source: CgmRecordSource.vendor,
            valueMgdl: 100,
            sensorMinute: minute,
          ),
      ],
      preferences: const DisplayPreferences(),
      minutes: 0,
    );
    expect(series.usesClock, isFalse);
    expect(series.nearest(.5), 1);
    expect(series.historyMinutes, 20);
  });

  testWidgets(
    'a dashboard tap pins an exact sample and a window change clears it',
    (tester) async {
      final readings = List.generate(37, (i) => _sample(180 - i * 5));
      CgmReading? result;
      Widget app() => _app(
        readings: readings,
        selected: result,
        onSelect: (reading) => result = reading,
      );
      await tester.pumpWidget(app());
      for (final hours in [3, 6, 12, 24]) {
        expect(find.text('${hours}h'), findsOneWidget);
      }
      expect(find.text('Now'), findsOneWidget);
      final chartRect = tester.getRect(find.byType(CgmDashboardChart));
      await tester.tapAt(chartRect.topLeft + const Offset(145, 90));
      await tester.pumpWidget(app());
      expect(result, same(readings[18]));
      await tester.tap(find.text('6h'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(
        tester
            .widget<GlanceSegments<int>>(find.byType(GlanceSegments<int>))
            .selected,
        360,
      );
      await tester.pumpWidget(_app(initialHours: 12));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<GlanceSegments<int>>(find.byType(GlanceSegments<int>))
            .selected,
        720,
      );
    },
  );

  testWidgets('color overlays respect the preference and the session state', (
    tester,
  ) async {
    final readings = [
      _sample(10, value: 55),
      _sample(5),
      _sample(0, value: 202),
    ];
    final plot = find
        .descendant(
          of: find.byType(CgmDashboardChart),
          matching: find.byType(CustomPaint),
        )
        .first;
    await tester.pumpWidget(_app(readings: readings));
    expect(plot, paintsExactlyCountTimes(#clipRect, 2));
    expect(plot, paintsExactlyCountTimes(#drawCircle, 2));
    await tester.pumpWidget(_app(readings: readings, showRangeColors: false));
    expect(plot, paintsExactlyCountTimes(#clipRect, 0));
    await tester.pumpWidget(_app(readings: readings, muted: true));
    expect(plot, paintsExactlyCountTimes(#clipRect, 0));
    expect(plot, paintsExactlyCountTimes(#drawCircle, 3));
    await tester.pumpWidget(
      _app(
        readings: [
          for (final reading in readings)
            reading.copyWith(isDisplayProvisional: true),
        ],
      ),
    );
    // Only the last provisional sample gets a hollow marker.
    expect(plot, paintsExactlyCountTimes(#drawCircle, 3));
  });

  testWidgets(
    'sleep and exercise duration tracks clip at opposite ends of the window',
    (tester) async {
      final sleep = JournalKind.sleep.create(
        start: _now.subtract(const Duration(hours: 8)),
        end: _now.subtract(const Duration(hours: 1)),
        id: 'sleep',
      );
      final exercise = JournalKind.exercise.create(
        start: _now.subtract(const Duration(minutes: 45)),
        end: _now.add(const Duration(minutes: 5)),
        id: 'exercise',
      );
      final events = [exercise, sleep];
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(events: events, onEventTap: (items) => opened = items),
      );
      final layer = tester.widget<DashboardChartEvents>(
        find.byType(DashboardChartEvents),
      );
      final sleepTrack = find.byKey(const ValueKey(('chart-period', 'sleep')));
      final exerciseTrack = find.byKey(
        const ValueKey(('chart-period', 'exercise')),
      );
      expect(
        tester.getSize(sleepTrack).width,
        closeTo(layer.plot.width * 2 / 3, .01),
      );
      expect(
        tester.getSize(exerciseTrack).width,
        closeTo(layer.plot.width / 4, .01),
      );
      await tester.tapAt(tester.getCenter(sleepTrack));
      expect(opened, [sleep]);
      await tester.tap(find.byIcon(Icons.directions_run_rounded));
      expect(opened, [exercise]);
      final avatars = tester.widgetList<CircleAvatar>(
        find.byType(CircleAvatar),
      );
      expect(avatars.map((a) => a.foregroundColor).toSet(), hasLength(2));
      await tester.pumpWidget(
        _app(events: events, onEventTap: (_) {}, eventColors: false),
      );
      expect(
        tester
            .widgetList<CircleAvatar>(find.byType(CircleAvatar))
            .map((a) => a.foregroundColor)
            .toSet(),
        hasLength(1),
      );
      await tester.pumpWidget(
        _app(events: events, onEventTap: (_) {}, showEvents: false),
      );
      expect(find.byType(DashboardChartEvents), findsNothing);
    },
  );

  testWidgets(
    'coincident markers share a target, hide out-of-window events, and work in Chinese',
    (tester) async {
      final events = [
        for (final minute in [50, 51, 400])
          JournalKind.meal.create(
            id: 'event-$minute',
            start: _now.subtract(Duration(minutes: minute)),
          ),
      ];
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(
          events: events,
          onEventTap: (items) => opened = items,
          locale: const Locale('zh'),
          scale: 1.5,
          width: 272,
        ),
      );
      expect(find.byTooltip('2 个事件'), findsOneWidget);
      expect(find.byIcon(Icons.restaurant_rounded), findsNothing);
      await tester.tap(find.byTooltip('2 个事件'));
      expect(opened, unorderedEquals(events.take(2)));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an empty latest window can open older data without claiming freshness',
    (tester) async {
      await tester.pumpWidget(
        _app(readings: [_sample(60 * 48), _sample(60 * 47)]),
      );
      expect(find.text('No readings in this period'), findsOneWidget);
      await tester.tap(find.byTooltip('More time ranges'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ALL'));
      await tester.pumpAndSettle();
      expect(find.text('No readings in this period'), findsNothing);
      expect(find.text('ALL'), findsOneWidget);
    },
  );
}
