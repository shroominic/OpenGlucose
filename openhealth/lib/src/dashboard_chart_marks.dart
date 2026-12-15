import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dashboard_chart_scale.dart';
import 'dashboard_chart_series.dart';
import 'display_preferences.dart';

const chartDotRadius = 2.0;
const chartEndpointHaloRadius = 6.4;

/// Indices of real observations, including the opening and closing samples.
typedef ChartInterval = ({int first, int last, int low, int high});

/// One inspection step per visible dot or candle, or per sample on a line.
/// Painting, hit testing and accessibility share this layout.
class ChartMarks {
  ChartMarks(this.series, this.scale, this.style);

  final ChartSeries series;
  final DashboardChartScale scale;
  final ChartStyle style;

  late final List<Offset> points = [
    for (final sample in series.samples)
      Offset(
        scale.plot.left + series.fraction(sample.position) * scale.plot.width,
        scale.y(sample.value),
      ),
  ];

  late final List<ChartInterval>? candles = style == ChartStyle.candles
      ? chartIntervals(
          series,
          candleInterval(series, scale.plot.width),
        ).toList(growable: false)
      : null;

  late final List<int>? dots = style == ChartStyle.dots ? _visibleDots() : null;

  List<int> _visibleDots() {
    // The thinning pass reserves space for excursions before ordinary dots.
    // Restore time order and include the separately painted endpoint.
    final indices = chartDots(
      series,
      points,
      width: scale.plot.width,
      low: scale.low,
      high: scale.high,
    ).toList()..sort();
    if (points.isNotEmpty && indices.lastOrNull != points.length - 1) {
      indices.add(points.length - 1);
    }
    return indices;
  }

  int get length => candles?.length ?? dots?.length ?? series.samples.length;

  int sampleFor(int mark) => candles?[mark].last ?? dots?[mark] ?? mark;

  int _lowerBound(bool Function(int sample) matches) {
    var left = 0;
    var right = length;
    while (left < right) {
      final mid = (left + right) ~/ 2;
      if (matches(sampleFor(mid))) {
        right = mid;
      } else {
        left = mid + 1;
      }
    }
    return left;
  }

  int firstAfter(int position) =>
      _lowerBound((sample) => series.samples[sample].position > position);

  bool _connected(int first, int last) {
    for (var i = first + 1; i <= last; i++) {
      if (!_sameRun(series, i)) return false;
    }
    return true;
  }

  int? markFor(int sample, {int? target}) {
    if (style == ChartStyle.line) return sample;
    final mark = _lowerBound((index) => index >= sample);
    final visible = dots;
    if (visible == null || visible[mark] == sample) return mark;
    final before = mark > 0 ? visible[mark - 1] : null;
    final after = visible[mark];
    // The endpoint halo can cover a whole run. Neither neighbor is a
    // valid substitute across an outage or change in provisional status.
    if (before == null || !_connected(before, sample)) {
      return _connected(sample, after) ? mark : null;
    }
    if (!_connected(sample, after)) return mark - 1;
    final samples = series.samples;
    final time = target ?? samples[sample].position;
    return time - samples[before].position < samples[after].position - time
        ? mark - 1
        : mark;
  }

  /// Test the original observations before snapping. Thin dots must not
  /// create artificial gaps, and no style may fill an actual outage.
  int? nearest(double fraction) {
    final sample = series.nearest(fraction);
    if (sample == null) return null;
    final mark = markFor(sample, target: series.positionAt(fraction));
    return mark == null ? null : sampleFor(mark);
  }

  /// The pin sits on the wick at the closing value. Keep the close's actual
  /// timestamp for the readout instead of inventing a midpoint observation.
  Offset anchor(int mark) {
    final candle = candles?[mark];
    if (candle == null) return points[sampleFor(mark)];
    final last = points[candle.last];
    return Offset((points[candle.first].dx + last.dx) / 2, last.dy);
  }
}

bool _sameRun(ChartSeries series, int index) {
  final previous = series.samples[index - 1];
  final current = series.samples[index];
  return current.position - previous.position <= series.maxStep &&
      current.reading.isDisplayProvisional ==
          previous.reading.isDisplayProvisional;
}

/// Anchor buckets to clock time (or sensor minute zero for untimed archives).
/// Scrolling the window must not regroup all its interior observations.
Iterable<ChartInterval> chartIntervals(ChartSeries series, int interval) sync* {
  final samples = series.samples;
  for (var first = 0; first < samples.length;) {
    final start = samples[first];
    final end = start.position - start.position % interval + interval;
    var high = first;
    var low = first;
    var last = first;
    while (last + 1 < samples.length) {
      final next = samples[last + 1];
      if (next.position >= end || !_sameRun(series, last + 1)) break;
      last++;
      if (next.value > samples[high].value) high = last;
      if (next.value < samples[low].value) low = last;
    }
    yield (first: first, last: last, low: low, high: high);
    first = last + 1;
  }
}

/// Reserve room for excursions, then fill the remaining space with real
/// observations, including intermediate values on a long time window.
/// Only nearby dots can overlap, so the search stays bounded by plot height.
Iterable<int> chartDots(
  ChartSeries series,
  List<Offset> points, {
  required double width,
  required double low,
  required double high,
}) sync* {
  const spacing = 5.8;
  final span = series.end - series.start;
  final interval = math.max(1, (span * spacing / width).round());
  final nearby = <int>[];
  final samples = series.samples;
  // The endpoint is painted even when ordinary thinning would omit it.
  // Reserve its space so a dot underneath it cannot be selected separately.
  // Across run boundaries, suppress only dots fully covered by its halo.
  const occluded = chartEndpointHaloRadius - chartDotRadius;
  final last = points.length - 1;
  var tail = last;
  while (tail > 0 &&
      points.last.dx - points[tail - 1].dx < spacing &&
      _sameRun(series, tail)) {
    tail--;
  }
  for (final group in chartIntervals(series, interval)) {
    final first = group.first;
    if (first > 0 && !_sameRun(series, first)) nearby.clear();
    nearby.removeWhere((i) => points[first].dx - points[i].dx >= spacing);
    bool add(int index) {
      final p = points[index];
      final value = samples[index].value;
      if (index != last && points.last.dx - p.dx < spacing) {
        final distance = (p - points.last).distanceSquared;
        if (distance <= occluded * occluded ||
            (index >= tail && distance < spacing * spacing)) {
          return false;
        }
      }
      for (final i in nearby) {
        if ((points[i] - p).distanceSquared >= spacing * spacing) continue;
        // A dot just over a limit must remain visible even if an in-range
        // neighbour would normally occupy that space.
        if (value > high && samples[i].value <= high) continue;
        if (value < low && samples[i].value >= low) continue;
        return false;
      }
      nearby.add(index);
      return true;
    }

    if (samples[group.low].value < low && add(group.low)) yield group.low;
    if (samples[group.high].value > high && add(group.high)) yield group.high;
    for (var i = first; i <= group.last; i++) {
      if (add(i)) yield i;
    }
  }
}

/// Use at least three sampling periods when possible, then widen the time
/// interval as needed to keep neighbouring bodies separate on small plots.
int candleInterval(ChartSeries series, double width) {
  final cadence = series.cadence;
  final fit = ((series.end - series.start) * 11 / (width * cadence)).ceil();
  return math.max(3, fit) * cadence;
}

/// The wick ends are the observed high and low. A rising body is hollow.
/// A flat or single reading is a horizontal tick at the actual value.
void paintCandle(
  Canvas canvas, {
  required double x,
  required double width,
  required double openY,
  required double closeY,
  required double highY,
  required double lowY,
  required Color color,
}) {
  final ink = Paint()
    ..color = color
    ..strokeWidth = 1.5;
  final top = math.min(openY, closeY);
  final bottom = math.max(openY, closeY);
  if (highY < top) canvas.drawLine(Offset(x, highY), Offset(x, top), ink);
  if (lowY > bottom) canvas.drawLine(Offset(x, bottom), Offset(x, lowY), ink);
  final body = Rect.fromLTRB(x - width / 2, top, x + width / 2, bottom);
  if (body.height < 4) {
    // Two outline strokes would meet and turn a small rise into a solid
    // falling body. Use a neutral tick and keep the observed vertical span.
    if (top < bottom) canvas.drawLine(Offset(x, top), Offset(x, bottom), ink);
    canvas.drawLine(body.centerLeft, body.centerRight, ink);
  } else if (closeY < openY) {
    canvas.drawRect(
      body.deflate(.75),
      ink..style = PaintingStyle.stroke,
    );
  } else {
    canvas.drawRect(body, ink);
  }
}
