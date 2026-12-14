import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dashboard_chart_series.dart';

/// Indices into the original series. Selection and accessibility always use
/// individual observations, even when several fit in a single painted mark.
typedef ChartInterval = ({int first, int last, int low, int high});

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
  for (final group in chartIntervals(series, interval)) {
    final first = group.first;
    if (first > 0 && !_sameRun(series, first)) nearby.clear();
    nearby.removeWhere((i) => points[first].dx - points[i].dx >= spacing);
    bool add(int index) {
      final p = points[index];
      final value = samples[index].value;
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
