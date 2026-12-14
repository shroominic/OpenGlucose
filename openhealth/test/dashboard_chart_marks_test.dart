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

List<int> _dots(
  ChartSeries series,
  DisplayPreferences preferences,
  double width,
) {
  final scale = DashboardChartScale(
    plot: Rect.fromLTWH(0, 0, width, 200),
    samples: series.samples,
    preferences: preferences,
    labelHeight: 16,
  );
  return chartDots(
    series,
    [
      for (final s in series.samples)
        Offset(series.fraction(s.position) * width, scale.y(s.value)),
    ],
    width: width,
    low: scale.low,
    high: scale.high,
  ).toList();
}

void main() {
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
    },
  );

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
