import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  DateTime? selectedGap,
  ValueChanged<DateTime>? onGap,
  List<HealthEvent> events = const [],
  ValueChanged<List<HealthEvent>>? onEventTap,
  bool showEvents = true,
  bool eventColors = true,
  bool showRangeColors = true,
  bool muted = false,
  bool alwaysUse24HourFormat = false,
  ChartStyle style = ChartStyle.line,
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
        data: MediaQueryData(
          textScaler: TextScaler.linear(scale),
          alwaysUse24HourFormat: alwaysUse24HourFormat,
        ),
        child: SizedBox(
          width: width,
          height: 300,
          child: CgmDashboardChart(
            readings:
                readings ?? List.generate(37, (i) => _sample(180 - i * 5)),
            historySync: const CgmHistorySyncState(),
            preferences: DisplayPreferences(chartStyle: style),
            compact: true,
            now: _now,
            selectedReading: selected,
            onReadingSelected: onSelect,
            selectedGap: selectedGap,
            onGapSelected: onGap,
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

Finder get _trace => find
    .descendant(
      of: find.byType(CgmDashboardChart),
      matching: find.byType(CustomPaint),
    )
    .first;

PaintPatternPredicate _ring(double x, {double? y, double radius = 6}) =>
    (method, args) {
      if (method != #drawCircle || args[1] != radius) return false;
      final center = args.first as Offset;
      return (center.dx - x).abs() < .001 &&
          (y == null || (center.dy - y).abs() < .001);
    };

void main() {
  testWidgets('Now stays tappable when the event list is absent', (
    tester,
  ) async {
    final recent = JournalKind.coffee.create(start: _now);
    final earlier = JournalKind.meal.create(
      start: _now.subtract(const Duration(minutes: 90)),
    );
    final simultaneous = JournalKind.meal.create(start: _now);
    for (final group in [false, true]) {
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(
          width: 340,
          events: [if (group) simultaneous else earlier, recent],
          onEventTap: (items) => opened = items,
        ),
      );
      expect(find.byKey(const ValueKey('chart-window-events')), findsNothing);
      final strip = find.byType(DashboardChartEvents);
      final plot = tester.widget<DashboardChartEvents>(strip).plot;
      final nowX = tester.getTopLeft(strip).dx + plot.right;
      final badge = find.byIcon(
        group ? Icons.layers_outlined : Icons.coffee_outlined,
      );
      expect(tester.getCenter(badge).dx, closeTo(nowX, .01));
      await tester.tapAt(Offset(nowX, tester.getCenter(badge).dy));
      expect(opened, unorderedEquals([if (group) simultaneous, recent]));
    }
  });

  testWidgets('reserving the list cannot force badges into a group', (
    tester,
  ) async {
    final earlier = _now.subtract(const Duration(minutes: 30));
    final recent = JournalKind.coffee.create(start: _now);
    final meal = JournalKind.meal.create(start: earlier);
    // These are 50 px apart. Reserving 44 px for a list would merge them.
    for (final together in [false, true]) {
      final note = JournalKind.note.create(
        start: together ? earlier : _now.subtract(const Duration(minutes: 90)),
        text: 'x',
      );
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(
          width: 340,
          events: [meal, recent, note],
          onEventTap: (items) => opened = items,
        ),
      );
      expect(find.byKey(const ValueKey('chart-window-events')), findsNothing);
      await tester.tap(find.byIcon(Icons.coffee_outlined));
      expect(opened, [recent]);
      await tester.tap(
        find.byIcon(
          together ? Icons.layers_outlined : Icons.restaurant_rounded,
        ),
      );
      expect(opened, unorderedEquals([meal, if (together) note]));
    }
  });

  testWidgets(
    'window list includes overlapping intervals and ignores hidden events',
    (tester) async {
      DateTime ago(int minutes) => _now.subtract(Duration(minutes: minutes));
      final sleep = JournalKind.sleep.create(start: ago(360), end: ago(179));
      final recent = JournalKind.coffee.create(start: _now);
      final events = [
        JournalKind.sleep.create(start: ago(480), end: ago(180)),
        JournalKind.meal.create(start: ago(181)),
        sleep,
        recent,
        JournalKind.coffee.create(start: ago(-1)),
      ];
      // Two entries at nearly the same time share a marker.
      final crowd = [
        for (final minute in [90, 89])
          JournalKind.note.create(start: ago(minute), text: 'x'),
      ];
      List<HealthEvent>? opened;
      final list = find.byKey(const ValueKey('chart-window-events'));
      await tester.pumpWidget(_app(events: events, onEventTap: (_) {}));
      expect(list, findsNothing, reason: 'each icon opens its own event');
      events.addAll(crowd);
      await tester.pumpWidget(
        _app(events: events, onEventTap: (items) => opened = items),
      );
      expect(
        tester
            .getRect(list)
            .overlaps(tester.getRect(find.byIcon(Icons.coffee_outlined))),
        isFalse,
      );
      await tester.tap(list);
      expect(opened, unorderedEquals([sleep, recent, ...crowd]));
      await tester.pumpWidget(
        _app(events: events, showEvents: false, onEventTap: (_) {}),
      );
      expect(list, findsNothing);
      await tester.pumpWidget(_app(events: [sleep], onEventTap: (_) {}));
      expect(list, findsNothing);
    },
  );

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

  testWidgets('time axis follows the same clock as the peak inspector', (
    tester,
  ) async {
    for (final use24Hours in [false, true]) {
      await tester.pumpWidget(_app(alwaysUse24HourFormat: use24Hours));
      final context = tester.element(find.byType(CgmDashboardChart));
      final start = _now.subtract(const Duration(hours: 3)).toLocal();
      final label = TimeOfDay.fromDateTime(start).format(context);
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('dense mixed history uses a finer trace with one real gap', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        readings: [
          for (var i = 1440; i >= 0; i--)
            if ((i <= 550 || i % 5 == 0) && (i >= 206 || i <= 200)) _sample(i),
        ],
        initialHours: 24,
      ),
    );
    expect(
      _trace,
      paints..something((method, args) {
        if (method != #drawPath) return false;
        final runs = (args.first as Path).computeMetrics().toList();
        return (args.last as Paint).strokeWidth == 2.25 &&
            runs.length == 2 &&
            runs.first.getTangentForOffset(runs.first.length)!.position.dx <
                runs.last.getTangentForOffset(0)!.position.dx;
      }),
    );
  });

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
      // Three hours of history make every longer period look the same.
      expect(find.byType(GlanceSegments<int>), findsNothing);
      readings.insert(0, _sample(1440));
      await tester.pumpWidget(app());
      for (final hours in [3, 6, 12, 24]) {
        expect(find.text('${hours}h'), findsOneWidget);
      }
      expect(find.text('Now'), findsOneWidget);
      final chartRect = tester.getRect(find.byType(CgmDashboardChart));
      await tester.tapAt(chartRect.topLeft + const Offset(145, 90));
      await tester.pumpWidget(app());
      expect(result, same(readings[19]));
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

  testWidgets(
    'dense dots pin a sample and candles pin the close on the wick',
    (tester) async {
      final readings = [
        for (var i = 180; i >= 0; i--) _sample(i, value: 90.0 + (i % 4) * 3),
      ];
      for (final style in [ChartStyle.dots, ChartStyle.candles]) {
        CgmReading? selected;
        Widget chart() => _app(
          readings: readings,
          style: style,
          selected: selected,
          onSelect: (reading) => selected = reading,
        );
        await tester.pumpWidget(chart());
        expect(_trace, paintsExactlyCountTimes(#drawPath, 0));
        if (style == ChartStyle.dots) {
          expect(
            _trace,
            paints
              ..circle(radius: 2)
              ..circle(radius: 2),
          );
          expect(_trace, paintsExactlyCountTimes(#drawLine, 2));
        } else {
          expect(
            _trace,
            paints
              ..rect()
              ..rect(),
          );
          expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
        }
        await tester.tapAt(tester.getTopLeft(_trace) + const Offset(145, 90));
        await tester.pumpWidget(chart());
        // The plot spans x=5..285. In this window an eight-minute candle
        // contains samples 88..95, so its wick is at minute 91.5.
        final candle = style == ChartStyle.candles;
        final expected = readings[candle ? 95 : 90];
        final x = candle ? 5 + 280 * 91.5 / 180 : 145.0;
        expect(selected, same(expected));
        final origin = tester.getTopLeft(_trace);
        final high = tester.getCenter(find.text('120')).dy - origin.dy;
        final low = tester.getCenter(find.text('70')).dy - origin.dy;
        final y = low - (expected.valueMgdl - 70) * (low - high) / 50;
        expect(
          _trace,
          paints
            ..something(
              (method, args) => method == #drawCircle && args[1] == 6.4,
            )
            ..circle(radius: 4.5)
            ..something((method, args) {
              if (method != #drawLine) return false;
              final start = args[0] as Offset;
              final end = args[1] as Offset;
              return (start.dx - x).abs() < .001 && end.dx == start.dx;
            })
            ..something(_ring(x, y: y))
            ..something(_ring(x, y: y, radius: 3.8)),
        );
      }
    },
  );

  testWidgets('drag, arrow keys and VoiceOver step by whole candles', (
    tester,
  ) async {
    final readings = [
      for (var i = 0; i <= 36; i++) _sample(180 - 5 * i, value: 80.0 + i),
    ];
    CgmReading? selected;
    Widget chart() => _app(
      width: 400,
      readings: readings,
      style: ChartStyle.candles,
      selected: selected,
      onSelect: (reading) => selected = reading,
    );
    await tester.pumpWidget(chart());
    final origin = tester.getTopLeft(_trace);
    final gesture = await tester.startGesture(origin + const Offset(75, 90));
    await gesture.moveTo(origin + const Offset(185, 90));
    await tester.pumpWidget(chart());
    // The open, middle and close all select the last reading in 18..20.
    for (final x in [185.0, 195.0, 205.0]) {
      await gesture.moveTo(origin + Offset(x, 90));
      await tester.pumpWidget(chart());
      expect(selected, same(readings[20]));
      expect(_trace, paints..something(_ring(195)));
    }
    await gesture.moveTo(origin + const Offset(215, 90));
    await gesture.up();
    await tester.pumpWidget(chart());
    expect(selected, same(readings[23]));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpWidget(chart());
    expect(selected, same(readings[20]));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpWidget(chart());
    expect(selected, same(readings[23]));
    final slider = find.semantics.byLabel('Glucose history');
    tester.semantics.decrease(slider);
    await tester.pumpWidget(chart());
    expect(selected, same(readings[20]));
    tester.semantics.increase(slider);
    await tester.pumpWidget(chart());
    expect(selected, same(readings[23]));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpWidget(chart());
    expect(selected, isNull);
  });

  testWidgets('only drawn dots respond to taps, keys and VoiceOver', (
    tester,
  ) async {
    final readings = [for (var i = 180; i >= 0; i--) _sample(i)];
    CgmReading? selected;
    Widget chart(ChartStyle style) => StatefulBuilder(
      builder: (context, update) => _app(
        width: 400,
        readings: readings,
        selected: selected,
        style: style,
        onSelect: (reading) => update(() => selected = reading),
      ),
    );
    await tester.pumpWidget(chart(ChartStyle.dots));
    final origin = tester.getTopLeft(_trace);
    // Samples are 2 pixels apart. On a flat trace, only every third dot
    // fits. Minute 91 must resolve to 90, and minute 92 to 93.
    await tester.tapAt(origin + const Offset(187, 90));
    await tester.pumpAndSettle();
    expect(selected, same(readings[90]));
    expect(
      _trace,
      paints
        ..something(_ring(185, radius: 2))
        ..something(_ring(185)),
    );
    await tester.tapAt(origin + const Offset(189, 90));
    await tester.pumpAndSettle();
    expect(selected, same(readings[93]));
    final slider = find.semantics.byLabel('Glucose history');
    tester.semantics.decrease(slider);
    await tester.pumpAndSettle();
    expect(selected, same(readings[90]));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(selected, same(readings[87]));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(selected, same(readings[90]));
    tester.semantics.increase(slider);
    await tester.pumpAndSettle();
    expect(selected, same(readings[93]));
    await tester.pumpWidget(chart(ChartStyle.line));
    await tester.tapAt(origin + const Offset(187, 90));
    await tester.pumpAndSettle();
    expect(selected, same(readings[91]));
  });

  testWidgets('a gap has no pin and steps to the nearest dot on each side', (
    tester,
  ) async {
    final readings = [
      for (var i = 180; i >= 0; i--)
        if (i > 92 || i < 88) _sample(i),
    ];
    CgmReading? selected;
    DateTime? gap;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, update) => _app(
          width: 400,
          readings: readings,
          selected: selected,
          selectedGap: gap,
          style: ChartStyle.dots,
          onSelect: (reading) => update(() {
            selected = reading;
            gap = null;
          }),
          onGap: (time) => update(() {
            selected = null;
            gap = time;
          }),
        ),
      ),
    );
    for (final direction in [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
    ]) {
      await tester.tapAt(tester.getTopLeft(_trace) + const Offset(185, 90));
      await tester.pumpAndSettle();
      expect(gap, _sample(90).recordedAt);
      expect(selected, isNull);
      await tester.sendKeyEvent(direction);
      await tester.pumpAndSettle();
      expect(gap, isNull);
      expect(
        selected?.recordedAt,
        _sample(direction == LogicalKeyboardKey.arrowLeft ? 93 : 87).recordedAt,
      );
    }
  });

  testWidgets('taps and keyboard skip a run hidden under the latest marker', (
    tester,
  ) async {
    final readings = [
      for (final m in [1440, 1439, 1438, 2, 0]) _sample(m),
    ];
    CgmReading? selected;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, update) => _app(
          width: 340,
          initialHours: 24,
          readings: readings,
          selected: selected,
          style: ChartStyle.dots,
          onSelect: (reading) => update(() => selected = reading),
        ),
      ),
    );
    final origin = tester.getTopLeft(_trace);
    await tester.tapAt(origin + const Offset(305, 90));
    await tester.pumpAndSettle();
    expect(selected, same(readings.last));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(selected, same(readings.first));
    tester.semantics.increase(find.semantics.byLabel('Glucose history'));
    await tester.pumpAndSettle();
    expect(selected, same(readings.last));
    await tester.tapAt(origin + const Offset(305 - 300 * 2 / 1440, 90));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    expect(_trace, paintsExactlyCountTimes(#drawCircle, 4));
  });

  testWidgets('resizing regroups a pinned candle and refreshes its readout', (
    tester,
  ) async {
    final readings = [
      _sample(400),
      for (var i = 180; i >= 0; i--) _sample(i),
    ];
    CgmReading? selected;
    Widget chart(double width) => StatefulBuilder(
      builder: (context, update) => _app(
        width: width,
        readings: readings,
        selected: selected,
        style: ChartStyle.candles,
        onSelect: (reading) => update(() => selected = reading),
      ),
    );
    await tester.pumpWidget(chart(760));
    await tester.tapAt(tester.getTopLeft(_trace) + const Offset(125, 90));
    await tester.pumpAndSettle();
    expect(selected, same(readings[33]));
    await tester.pumpWidget(chart(320));
    await tester.pumpAndSettle();
    expect(selected, same(readings[40]));
    expect(_trace, paints..something(_ring(5 + 280 * 35.5 / 180)));
    await tester.tap(find.text('6h'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });

  testWidgets('archive tooltip and endpoint use the same partial candle', (
    tester,
  ) async {
    final readings = [
      for (var i = 0; i <= 7; i++)
        CgmReading(
          source: CgmRecordSource.vendor,
          sensorMinute: i,
          valueMgdl: 100.0 + i,
        ),
    ];
    Widget chart(ChartStyle style) => _app(
      width: 390,
      initialHours: 0,
      readings: readings,
      style: style,
    );
    await tester.pumpWidget(chart(ChartStyle.candles));
    final origin = tester.getTopLeft(_trace);
    final gesture = await tester.startGesture(origin + const Offset(55, 90));
    await tester.pump();
    expect(find.text('102 mg/dL · Minute 2'), findsOneWidget);
    await gesture.moveTo(origin + const Offset(305, 90));
    await tester.pump();
    expect(find.text('107 mg/dL · Minute 7'), findsOneWidget);
    expect(
      _trace,
      paints
        ..something(_ring(330, radius: 6.4))
        ..something(_ring(330)),
    );
    await tester.pumpWidget(chart(ChartStyle.line));
    expect(find.textContaining('Minute 7'), findsNothing);
    await gesture.moveTo(origin + const Offset(306, 90));
    await tester.pump();
    expect(find.text('106 mg/dL · Minute 6'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.textContaining('Minute 6'), findsNothing);
  });

  testWidgets('only confirmed candles use range colors on crossing wicks', (
    tester,
  ) async {
    // Within a single time bucket both wicks cross a limit. The body stays
    // in range. The final observation remains a separate endpoint.
    final readings = [
      _sample(8, value: 90),
      _sample(7, value: 170),
      _sample(6, value: 50),
      _sample(5, value: 110),
      _sample(0),
    ];
    Widget candles({
      bool muted = false,
      bool colors = true,
      bool provisional = false,
    }) => _app(
      readings: [
        for (final r in readings) r.copyWith(isDisplayProvisional: provisional),
      ],
      style: ChartStyle.candles,
      showRangeColors: colors,
      muted: muted,
    );
    await tester.pumpWidget(candles());
    expect(_trace, paintsExactlyCountTimes(#clipRect, 2));
    for (final chart in [candles(muted: true), candles(provisional: true)]) {
      await tester.pumpWidget(chart);
      expect(_trace, paintsExactlyCountTimes(#clipRect, 0));
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 3));
    }
    await tester.pumpWidget(candles(colors: false));
    expect(_trace, paintsExactlyCountTimes(#clipRect, 0));
    expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
  });

  testWidgets('color overlays respect the preference and the session state', (
    tester,
  ) async {
    final readings = [
      _sample(10, value: 55),
      _sample(5),
      _sample(0, value: 202),
    ];
    final plot = _trace;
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
    'round trace stays within the observed extremes and outlines the endpoint',
    (tester) async {
      final readings = [
        for (final (i, value) in [95.0, 115.0, 77.0, 105.0, 103.0].indexed)
          _sample(20 - i * 5, value: value),
      ];
      await tester.pumpWidget(
        _app(
          readings: readings,
          events: [JournalKind.meal.create(start: _now)],
          onEventTap: (_) {},
        ),
      );
      final origin = tester.getTopLeft(_trace);
      final high = tester.getCenter(find.text('120')).dy - origin.dy;
      final low = tester.getCenter(find.text('70')).dy - origin.dy;
      double y(int value) => low - (value - 70) * (low - high) / 50;
      expect(
        _trace,
        paints
          ..something((method, args) {
            if (method != #drawPath) return false;
            final bounds = (args.first as Path).getBounds();
            final paint = args.last as Paint;
            return (bounds.top - y(115)).abs() < .01 &&
                (bounds.bottom - y(77)).abs() < .01 &&
                paint.strokeWidth == 3 &&
                paint.strokeJoin == StrokeJoin.round &&
                paint.strokeCap == StrokeCap.round;
          })
          ..circle(radius: 6.4)
          ..circle(radius: 4.5),
      );
      expect(_trace, paintsExactlyCountTimes(#clipRect, 0));
    },
  );

  testWidgets(
    'a badge below the plot opens the event without changing the trace',
    (tester) async {
      final readings = List.generate(
        37,
        (i) => _sample(180 - i * 5, value: 95),
      );
      final meal = JournalKind.meal.create(
        start: _now.subtract(const Duration(minutes: 89)),
      );
      CgmReading? selected;
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(
          readings: readings,
          events: [meal],
          onSelect: (reading) => selected = reading,
          onEventTap: (items) => opened = items,
        ),
      );
      final badge = find.byIcon(Icons.restaurant_rounded);
      final layer = tester.widget<DashboardChartEvents>(
        find.byType(DashboardChartEvents),
      );
      final origin = tester.getTopLeft(_trace);
      expect(
        tester.getTopLeft(badge).dy,
        greaterThan(origin.dy + layer.plot.bottom),
      );
      expect(
        tester.getBottomLeft(badge).dy,
        lessThan(tester.getTopLeft(find.text('Now')).dy),
      );
      // Only the two boundaries and the outlined endpoint are on the trace.
      expect(_trace, paintsExactlyCountTimes(#drawLine, 2));
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
      expect(_trace, paintsExactlyCountTimes(#drawRect, 1));
      await tester.tap(badge);
      expect(opened, [meal]);
      expect(selected, isNull);
      opened = null;
      await tester.tapAt(tester.getCenter(badge) + const Offset(65, 0));
      expect(selected, isNull);
      expect(opened, isNull);
      await tester.tapAt(origin + layer.plot.center);
      expect(selected, same(readings[18]));
      expect(opened, isNull);
      await tester.pumpWidget(
        _app(
          readings: readings,
          selected: selected,
          onSelect: (reading) => selected = reading,
          events: [meal],
          onEventTap: (_) {},
        ),
      );
      // A selected reading has its own ring, independent of activities.
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 4));
    },
  );

  testWidgets(
    'gaps, provisional samples, groups and the final endpoint get no extra dot',
    (tester) async {
      final meal = JournalKind.meal.create(
        start: _now.subtract(const Duration(minutes: 90)),
      );
      final coffee = JournalKind.coffee.create(start: meal.timestamp);
      final now = JournalKind.meal.create(start: _now);
      final readings = List.generate(37, (i) => _sample(180 - i * 5));
      final gap = [...readings.take(16), ...readings.skip(21)];
      final provisional = [...readings];
      provisional[18] = provisional[18].copyWith(isDisplayProvisional: true);
      for (final (history, events) in [
        (gap, [meal]),
        (provisional, [meal]),
        (readings, [meal, coffee]),
        (readings, [now]),
      ]) {
        await tester.pumpWidget(
          _app(readings: history, events: events, onEventTap: (_) {}),
        );
        expect(find.byType(DashboardChartEvents), findsOneWidget);
        expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
      }
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(
          readings: const [],
          events: [meal],
          onEventTap: (items) => opened = items,
        ),
      );
      expect(find.text('No readings in this period'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.restaurant_rounded));
      expect(opened, [meal]);
    },
  );

  testWidgets(
    'a nearby activity leaves the muted endpoint hollow on a dense chart',
    (tester) async {
      final meal = JournalKind.meal.create(
        start: _now.subtract(const Duration(minutes: 5)),
      );
      await tester.pumpWidget(
        _app(
          initialHours: 24,
          muted: true,
          events: [meal],
          onEventTap: (_) {},
        ),
      );
      expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 3));
    },
  );

  testWidgets('a duration spanning a gap leaves two separate trace paths', (
    tester,
  ) async {
    final sleep = JournalKind.sleep.create(
      start: _now.subtract(const Duration(minutes: 65)),
      end: _now,
    );
    await tester.pumpWidget(
      _app(
        readings: [
          for (final m in [60, 55, 50, 25, 20, 15]) _sample(m),
        ],
        events: [sleep],
        onEventTap: (_) {},
      ),
    );
    expect(_trace, paintsExactlyCountTimes(#drawLine, 2));
    expect(_trace, paintsExactlyCountTimes(#drawCircle, 3));
    expect(
      _trace,
      paints..something((method, args) {
        if (method != #drawPath) return false;
        final paths = (args.first as Path).computeMetrics().toList();
        return paths.length == 2 &&
            paths.first.getTangentForOffset(paths.first.length)!.position.dx <
                paths.last.getTangentForOffset(0)!.position.dx;
      }),
    );
  });

  testWidgets(
    'small badge offsets preserve separate taps and exact duration bars',
    (tester) async {
      final sleep = JournalKind.sleep.create(
        start: _now.subtract(const Duration(hours: 6)),
        end: _now.subtract(const Duration(minutes: 90)),
      );
      final meal = JournalKind.meal.create(
        start: _now.subtract(const Duration(minutes: 64)),
      );
      List<HealthEvent>? opened;
      await tester.pumpWidget(
        _app(events: [meal, sleep], onEventTap: (items) => opened = items),
      );
      final moon = find.byIcon(Icons.bedtime_outlined);
      final food = find.byIcon(Icons.restaurant_rounded);
      final bar = find.byKey(ValueKey(('chart-period', sleep.id)));
      final plot = tester
          .widget<DashboardChartEvents>(
            find.byType(DashboardChartEvents),
          )
          .plot;
      expect(tester.getSize(bar).width, closeTo(plot.width / 2, .01));
      expect(tester.getCenter(moon).dx, lessThan(tester.getTopRight(bar).dx));
      expect(
        tester.getCenter(food).dx - tester.getCenter(moon).dx,
        closeTo(44, .01),
      );
      await tester.tap(moon);
      expect(opened, [sleep]);
      await tester.tap(food);
      expect(opened, [meal]);
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
    },
  );

  testWidgets(
    'meal and coffee use neutral icons with or without event colors',
    (tester) async {
      final events = [
        JournalKind.coffee.create(
          start: _now.subtract(const Duration(minutes: 45)),
        ),
        JournalKind.meal.create(
          start: _now.subtract(const Duration(minutes: 135)),
        ),
      ];
      Color? tint() => tester
          .widget<CircleAvatar>(find.byType(CircleAvatar).first)
          .foregroundColor;
      await tester.pumpWidget(_app(events: events, onEventTap: (_) {}));
      final accent = tint();
      expect(accent, isNotNull);
      expect(
        tester
            .widget<CircleAvatar>(find.byType(CircleAvatar).last)
            .foregroundColor,
        accent,
      );
      await tester.pumpWidget(
        _app(events: events, onEventTap: (_) {}, eventColors: false),
      );
      expect(tint(), accent);
      expect(_trace, paintsExactlyCountTimes(#drawRect, 1));
      expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
      expect(find.byIcon(Icons.coffee_outlined), findsOneWidget);
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
    },
  );

  testWidgets(
    'an interval spanning the whole window shades the entire plot',
    (tester) async {
      final sleep = JournalKind.sleep.create(
        start: _now.subtract(const Duration(hours: 8)),
        end: _now.add(const Duration(minutes: 30)),
      );
      await tester.pumpWidget(_app(events: [sleep], onEventTap: (_) {}));
      final layer = tester.widget<DashboardChartEvents>(
        find.byType(DashboardChartEvents),
      );
      final track = find.byKey(ValueKey(('chart-period', sleep.id)));
      expect(tester.getSize(track).width, closeTo(layer.plot.width, .01));
      expect(_trace, paints..rect(rect: layer.plot));
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
    },
  );

  testWidgets(
    'nearby interval edges share a badge but keep both duration tracks',
    (tester) async {
      final sleep = JournalKind.sleep.create(
        start: _now.subtract(const Duration(hours: 8)),
        end: _now.subtract(const Duration(minutes: 60)),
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
      for (final event in events) {
        expect(
          find.byKey(ValueKey(('chart-period', event.id))),
          findsOneWidget,
        );
      }
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
      await tester.tap(find.byIcon(Icons.layers_outlined));
      expect(opened, unorderedEquals(events));
    },
  );

  testWidgets(
    'sleep and exercise duration tracks clip at opposite ends of the window',
    (tester) async {
      final sleep = JournalKind.sleep.create(
        start: _now.subtract(const Duration(hours: 8)),
        end: _now.subtract(const Duration(minutes: 90)),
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
        closeTo(layer.plot.width / 2, .01),
      );
      expect(
        tester.getSize(exerciseTrack).width,
        closeTo(layer.plot.width / 4, .01),
      );
      final sleepIcon = find.byIcon(Icons.bedtime_outlined);
      final runIcon = find.byIcon(Icons.directions_run_rounded);
      expect(
        tester.getTopLeft(sleepIcon).dy,
        greaterThan(tester.getBottomLeft(sleepTrack).dy),
      );
      expect(
        tester.getTopLeft(exerciseTrack).dy,
        greaterThanOrEqualTo(tester.getTopLeft(_trace).dy + layer.plot.bottom),
      );
      expect(_trace, paintsExactlyCountTimes(#drawCircle, 2));
      expect(_trace, paintsExactlyCountTimes(#drawLine, 2));
      final plot = layer.plot;
      expect(
        _trace,
        paints
          ..rect(
            rect: Rect.fromLTRB(
              plot.left,
              plot.top,
              plot.center.dx,
              plot.bottom,
            ),
          )
          ..rect(
            rect: Rect.fromLTRB(
              plot.right - plot.width / 4,
              plot.top,
              plot.right,
              plot.bottom,
            ),
          ),
      );
      expect(tester.getCenter(sleepIcon).dy, tester.getCenter(runIcon).dy);
      expect(
        tester.getCenter(sleepIcon).dx,
        closeTo(tester.getTopRight(sleepTrack).dx, .01),
      );
      expect(
        tester.getCenter(runIcon).dx,
        closeTo(tester.getTopLeft(exerciseTrack).dx, .01),
      );
      await tester.tapAt(tester.getCenter(sleepTrack));
      expect(opened, [sleep]);
      await tester.tap(runIcon);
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
      expect(_trace, paintsExactlyCountTimes(#drawRect, 1));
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
    'all available periods share a row and retain the selected range',
    (tester) async {
      final readings = [_sample(7 * 1440), _sample(0)];
      await tester.pumpWidget(_app(readings: readings, width: 480));
      final controls = find.byType(GlanceSegments<int>);
      expect(find.byType(MenuAnchor), findsNothing);
      for (final label in ['3h', '6h', '12h', '24h', '3d', '7d', 'All']) {
        final button = find.descendant(
          of: controls,
          matching: find.text(label),
        );
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.getCenter(button).dy, tester.getCenter(controls).dy);
      }
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      expect(tester.widget<GlanceSegments<int>>(controls).selected, 7 * 1440);
      // A partial sync must not leave the chart with no visible selection.
      await tester.pumpWidget(_app(readings: [_sample(0)], width: 480));
      expect(find.text('7d'), findsOneWidget);
      expect(find.text('3d'), findsNothing);
      await tester.tap(find.text('3h'));
      await tester.pumpAndSettle();
      expect(controls, findsNothing, reason: 'one choice needs no control');
    },
  );

  testWidgets('narrow charts keep the active overflow range inside the row', (
    tester,
  ) async {
    final readings = [_sample(8 * 1440), _sample(30), _sample(0)];
    final controls = find.byType(GlanceSegments<int>);
    await tester.pumpWidget(_app(readings: readings, width: 240));
    final more = find.bySemanticsLabel('More time ranges');
    expect(more.hitTestable(), findsOneWidget);
    final bounds = tester.getRect(controls);
    expect(bounds.contains(tester.getCenter(more)), isTrue);
    expect(tester.getSize(more).shortestSide, greaterThanOrEqualTo(44));
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('3 days'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    await tester.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('7 days, More time ranges'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    expect(tester.getRect(controls), bounds);
    expect(bounds.contains(tester.getCenter(find.text('7d'))), isTrue);
    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    await tester.tap(find.text('7d'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.text('7d').hitTestable(), findsOneWidget);
    await tester.pumpWidget(_app(readings: readings, width: 480));
    expect(find.byType(MenuAnchor), findsNothing);
    expect(tester.widget<GlanceSegments<int>>(controls).selected, 7 * 1440);
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    expect(tester.widget<GlanceSegments<int>>(controls).selected, 1440);
  });

  testWidgets('large Chinese text keeps all ranges reachable in a single row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        readings: [_sample(7 * 1440), _sample(0)],
        width: 272,
        locale: const Locale('zh'),
        scale: 2,
      ),
    );
    final more = find.bySemanticsLabel(RegExp('更多时间范围'));
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 天'));
    await tester.pumpAndSettle();
    expect(find.text('7天').hitTestable(), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    expect(
      tester.getSize(find.byType(GlanceSegments<int>)).height,
      lessThan(75),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'an empty latest window can open older data without claiming freshness',
    (tester) async {
      await tester.pumpWidget(
        _app(readings: [_sample(60 * 48), _sample(60 * 47)]),
      );
      expect(find.text('No readings in this period'), findsOneWidget);
      expect(find.byType(MenuAnchor), findsNothing);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('No readings in this period'), findsNothing);
      expect(find.text('All'), findsOneWidget);
    },
  );
}
