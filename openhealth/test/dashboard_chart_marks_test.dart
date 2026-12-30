import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/dashboard_chart_marks.dart';
import 'package:openglucose/src/dashboard_chart_scale.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';

CgmReading _reading(int minute, double value, {bool provisional = false}) =>
    CgmReading(
      source: CgmRecordSource.vendor,
      sensorMinute: minute,
      isDisplayProvisional: provisional,
      valueMgdl: value,
    );

ChartMarks _marks(
  ChartSeries series,
  double width, {
  ChartStyle style = ChartStyle.candles,
  DisplayPreferences preferences = const DisplayPreferences(),
}) {
  final scale = DashboardChartScale(
    plot: Rect.fromLTWH(0, 0, width, 200),
    samples: series.samples,
    preferences: preferences,
    labelHeight: 16,
  );
  return ChartMarks(series, scale, style);
}

List<int> _dots(
  ChartSeries series,
  DisplayPreferences preferences,
  double width,
) => _marks(
  series,
  width,
  style: ChartStyle.dots,
  preferences: preferences,
).dots!;

void main() {
  final origin = DateTime.utc(2026);
  CgmReading feed(int minute, double value, {bool provisional = false}) =>
      _reading(minute, value, provisional: provisional).copyWith(
        source: provisional
            ? CgmRecordSource.vendor
            : CgmRecordSource.broadcast,
        recordedAt: origin.add(Duration(minutes: minute)),
      );

  test('only matching provisional copies disappear from the display', () {
    final confirmed = feed(1, 90);
    final copy = feed(1, 90, provisional: true);
    final conflict = feed(1, 115, provisional: true);
    for (final pair in [
      [copy, confirmed],
      [confirmed, copy],
    ]) {
      final readings = [...pair, conflict, feed(2, 96)];
      ChartSeries series({required bool display}) => ChartSeries(
        readings: readings,
        preferences: const DisplayPreferences(),
        minutes: 0,
        forDisplay: display,
      );
      final view = series(display: true);
      expect(view.samples.map((s) => s.reading), [
        confirmed,
        conflict,
        readings.last,
      ]);
      expect(series(display: false).samples.map((s) => s.reading), readings);
      for (final style in [ChartStyle.candles, ChartStyle.dots]) {
        final marks = _marks(view, 320, style: style);
        expect(marks.nearest(0, tap: marks.points[1]), 1);
        expect(marks.nearest(0, tap: marks.points[0]), 0);
      }
    }
  });

  test('interleaved minute history keeps extremes, gaps and muted candles', () {
    for (final hours in [3, 24]) {
      final view = ChartSeries(
        readings: [
          for (var i = 0; i <= hours * 60; i++)
            if (i != 21)
              feed(i, switch (i) {
                1 => 140,
                2 => 60,
                _ => 95,
              }, provisional: i.isOdd || i == 6),
        ],
        preferences: const DisplayPreferences(),
        minutes: hours * 60,
      );
      final candles = _marks(view, 300);
      expect(candles.length, lessThan(35));
      final first = candles.candles!.first;
      expect(first.high, 1);
      expect(first.low, 2);
      expect(candles.isProvisionalCandle(first), isTrue);
      expect(view.samples[first.first].reading.isDisplayProvisional, isFalse);
      for (final group in candles.candles!) {
        expect(group.first < 21 && group.last >= 21, isFalse);
      }
      final dots = _marks(view, 300, style: ChartStyle.dots);
      expect(dots.length, lessThan(65));
      expect(dots.dots, containsAll([1, 2]));
      for (final marks in [candles, dots]) {
        expect(marks.nearest(21 / (hours * 60)), isNull);
        expect(
          marks.nearest(1, tap: marks.anchor(marks.length - 1)),
          view.samples.length - 1,
        );
      }
      expect(dots.nearest(0, tap: dots.points[2]), 2);
    }
  });

  test('a sustained transition between feeds still splits a candle', () {
    final view = ChartSeries(
      readings: [for (var i = 0; i < 12; i++) feed(i, 92, provisional: i >= 6)],
      preferences: const DisplayPreferences(),
      minutes: 0,
    );
    // A 12-minute clock bucket puts the transition in its interior.
    final groups = chartIntervals(view, 12 * Duration.microsecondsPerMinute);
    expect(groups.map((c) => c.last), [5, 11]);
    expect(groups.map(_marks(view, 300).isProvisionalCandle), [false, true]);
  });

  test('duplicate timestamps do not hide a real gap in mixed cadence', () {
    final view = ChartSeries(
      readings: [
        for (final i in [0, 5, 10, 15, 20, 25, 26, 26, 28, 28, 29]) feed(i, 94),
      ],
      preferences: const DisplayPreferences(),
      minutes: 0,
    );
    expect(view.nearest(27 / 29), isNull);
  });

  test('a dense slot preserves short excursions and readings between them', () {
    for (final unit in GlucoseUnit.values) {
      final preferences = DisplayPreferences(unit: unit, calibrationOffset: 8);
      final series = ChartSeries(
        readings: [
          for (var i = 0; i <= 1440; i++)
            _reading(i, switch (i) {
              10 => 50,
              11 => 160,
              _ => 92,
            }),
        ],
        preferences: preferences,
        minutes: 0,
      );
      for (final width in [280.0, 820.0]) {
        final dots = _dots(series, preferences, width);
        expect(dots, containsAll([0, 10, 11]));
        expect(dots, hasLength(dots.toSet().length));
        final flat = dots.where((i) => i > 20).toList();
        expect(flat.length, greaterThan(width / 8));
        for (var i = 1; i < flat.length; i++) {
          expect((flat[i] - flat[i - 1]) * width / 1440, greaterThan(5));
        }
      }
      expect(series.nearest(11 / 1440), 11);
      expect(series.samples[11].value, unit.convertFromMgdl(168));
      expect(series.samples[11].reading.valueMgdl, 160);
    }
  });

  for (final lastSlow in [10, 60]) {
    test(
      'mixed cadence preserves history and live outages after $lastSlow min',
      () {
        const minute = Duration.microsecondsPerMinute;
        // Both a predominantly one-minute and a predominantly five-minute
        // window must display the same two runs.
        final times = [
          for (var i = 0; i <= lastSlow; i += 5) i,
          for (final offset in [1, 2, 3, 8, 9, 10, 11]) lastSlow + offset,
        ];
        final series = ChartSeries(
          readings: [for (final i in times) _reading(i, 100)],
          preferences: const DisplayPreferences(),
          minutes: 0,
        );
        expect(
          chartIntervals(series, 120 * minute).map((group) => group.last),
          [
            times.indexOf(lastSlow + 3),
            times.length - 1,
          ],
        );
        for (final style in ChartStyle.values) {
          final marks = _marks(series, 500, style: style);
          expect(
            marks.nearest(2.5 / times.last),
            isNotNull,
            reason: style.name,
          );
          expect(
            marks.nearest((lastSlow + 5.5) / times.last),
            isNull,
            reason: style.name,
          );
        }
      },
    );
  }

  test('sparse dots keep actual observations, including a single sample', () {
    const preferences = DisplayPreferences();
    for (final count in [1, 10]) {
      final series = ChartSeries(
        readings: [for (var i = 0; i < count; i++) _reading(i * 5, 100)],
        preferences: preferences,
        minutes: 0,
      );
      expect(_dots(series, preferences, 300), List.generate(count, (i) => i));
    }
  });

  test('dense dots snap in time order including extremes and the endpoint', () {
    final series = ChartSeries(
      readings: [
        for (var i = 0; i <= 179; i++)
          _reading(i, switch (i) {
            31 => 160,
            32 => 55,
            _ => 100,
          }),
      ],
      preferences: const DisplayPreferences(),
      minutes: 0,
    );
    final marks = _marks(series, 358, style: ChartStyle.dots);
    final visible = marks.dots!;
    expect(visible, containsAllInOrder([0, 31, 32, 179]));
    expect(visible, isNot(contains(177)));
    expect(visible.length, lessThan(series.samples.length));
    expect(marks.nearest(1), 179);
    expect(marks.nearest(177 / 179), 179);
    for (var i = 0; i < marks.length; i++) {
      if (i > 0) expect(visible[i], greaterThan(visible[i - 1]));
      expect(marks.anchor(i), marks.points[visible[i]]);
      expect(marks.nearest(visible[i] / 179), visible[i]);
    }
    for (var i = 0; i <= 179; i++) {
      expect(marks.nearest(i / 179), isIn(visible));
    }
  });

  test('thinning never snaps across a recording gap or quality change', () {
    final series = ChartSeries(
      readings: [
        for (var i = 0; i <= 30; i++)
          if (i != 11) _reading(i, 98, provisional: i >= 21),
      ],
      preferences: const DisplayPreferences(),
      minutes: 0,
    );
    final marks = _marks(series, 15, style: ChartStyle.dots);
    int? minute(int at) {
      final index = marks.nearest(at / 30);
      return index == null ? null : series.samples[index].reading.sensorMinute;
    }

    expect(minute(10), 0);
    expect(minute(11), isNull);
    expect(minute(12), 12);
    expect(minute(20), 12);
    expect(minute(21), 30);
  });

  test('the endpoint hides a whole run across a gap or quality split', () {
    for (final minute in [1438, 1439]) {
      ChartMarks layout(double priorValue) {
        final series = ChartSeries(
          readings: [
            for (final i in [0, 1, 2]) _reading(i, 96),
            _reading(minute, priorValue, provisional: minute == 1439),
            _reading(1440, 96),
          ],
          preferences: const DisplayPreferences(),
          minutes: 1440,
        );
        return _marks(series, 300, style: ChartStyle.dots);
      }

      final covered = layout(96);
      expect(covered.dots, [0, 4]);
      expect(covered.markFor(3), isNull);
      expect(covered.nearest(minute / 1440), isNull);
      expect(covered.nearest(1), 4);
      // The same horizontal distance with a visible vertical separation.
      final separate = layout(113);
      expect(separate.dots, [0, 3, 4]);
      expect(separate.nearest(minute / 1440), 3);
    }
  });

  test('no visible predecessor does not move a selection across a split', () {
    final series = ChartSeries(
      readings: [
        _reading(1438, 98),
        _reading(1439, 98, provisional: true),
        _reading(1440, 98),
      ],
      preferences: const DisplayPreferences(),
      minutes: 1440,
    );
    final marks = _marks(series, 300, style: ChartStyle.dots);
    expect(marks.dots, [2]);
    expect(marks.nearest(1438 / 1440), isNull);
    expect(marks.nearest(1439 / 1440), isNull);
    expect(marks.nearest(1), 2);
  });

  test(
    'archive candles split at outages, quality changes and clock boundaries',
    () {
      const minute = Duration.microsecondsPerMinute;
      final series = ChartSeries(
        readings: [
          _reading(0, 92),
          _reading(1, 154),
          _reading(2, 60),
          _reading(3, 100),
          _reading(4, 180, provisional: true),
          _reading(5, 181, provisional: true),
          _reading(6, 104),
          _reading(12, 98),
          _reading(13, 105),
          _reading(14, 110),
          _reading(15, 135),
        ].reversed.toList(),
        preferences: const DisplayPreferences(),
        minutes: 0,
      );
      expect(series.usesClock, isFalse);
      expect(series.nearest(9 / 15), isNull);
      expect(chartIntervals(series, 15 * minute), [
        (first: 0, last: 3, low: 2, high: 1),
        (first: 4, last: 5, low: 4, high: 5),
        (first: 6, last: 6, low: 6, high: 6),
        (first: 7, last: 9, low: 7, high: 9),
        (first: 10, last: 10, low: 10, high: 10),
      ]);
      expect(candleInterval(series, 300), 3 * minute);
      expect(candleInterval(series, 30), greaterThan(3 * minute));
      final marks = _marks(series, 11);
      expect(marks.length, 5);
      expect(marks.nearest(0), 3);
      expect(marks.nearest(3 / 15), 3);
      expect(marks.nearest(4 / 15), 5);
      expect(marks.nearest(6 / 15), 6);
      expect(marks.nearest(9 / 15), isNull);
      expect(marks.nearest(12 / 15), 9);
      expect(marks.nearest(1), 10);
      final raw = _marks(series, 11, style: ChartStyle.line);
      expect(raw.nearest(4 / 15), 4);
      expect(raw.nearest(9 / 15), isNull);
    },
  );

  test('a live candle cannot claim an empty window or the stale tail', () {
    final now = DateTime.utc(2026, 1, 1, 12);
    for (final count in [0, 1, 5]) {
      final series = ChartSeries(
        readings: [
          for (var i = 0; i < count; i++)
            _reading(i, 98).copyWith(
              recordedAt: now.subtract(Duration(minutes: 45 - i)),
            ),
        ],
        preferences: const DisplayPreferences(),
        minutes: 60,
        now: now,
      );
      final marks = _marks(series, 200);
      expect(marks.nearest(0), isNull);
      expect(marks.nearest(1), isNull);
      if (count == 0) {
        expect(marks.length, 0);
      } else {
        expect(marks.nearest(.25), isNotNull);
      }
    }
  });

  test(
    'candles stop at observed extremes and distinguish rise, fall and flat',
    () {
      void Function(Canvas) mark(double open, double close) =>
          (canvas) => paintCandle(
            canvas,
            x: 20,
            width: 10,
            openY: open,
            closeY: close,
            highY: 10,
            lowY: 50,
            color: Colors.black,
          );
      expect(
        mark(40, 20),
        paints
          ..line(p1: const Offset(20, 10), p2: const Offset(20, 20))
          ..line(p1: const Offset(20, 40), p2: const Offset(20, 50))
          ..rect(
            rect: const Rect.fromLTRB(15.75, 20.75, 24.25, 39.25),
            style: PaintingStyle.stroke,
          ),
      );
      expect(
        mark(20, 40),
        paints..rect(
          rect: const Rect.fromLTRB(15, 20, 25, 40),
          style: PaintingStyle.fill,
        ),
      );
      // Tiny rises must not look like a filled falling candle.
      for (final delta in [0.0, 2.0, 3.0]) {
        final draw = mark(30 + delta, 30);
        expect(draw, paintsExactlyCountTimes(#drawRect, 0));
        expect(
          draw,
          paints..something(
            (method, args) =>
                method == #drawLine &&
                args.first == Offset(15, 30 + delta / 2) &&
                args[1] == Offset(25, 30 + delta / 2),
          ),
        );
      }
    },
  );
}
