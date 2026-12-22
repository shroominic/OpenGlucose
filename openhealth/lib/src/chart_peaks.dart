import 'dart:math' as math;

import 'dashboard_chart_series.dart';
import 'display_preferences.dart';

/// A completed run above the reference range, in chart display units.
class ChartPeak {
  const ChartPeak({
    required this.before,
    required this.highest,
    required this.after,
  });

  /// Last reading at or below the upper limit before the rise.
  final ChartSample before;

  /// First reading at the maximum observed during the run.
  final ChartSample highest;

  /// First reading back at or below the upper limit.
  final ChartSample after;
}

/// Use the original, time-ordered chart samples, independent of how the
/// chart groups them into candles or thins dots for display.
List<ChartPeak> chartPeaks(ChartSeries series, DisplayPreferences preferences) {
  final samples = series.samples;
  if (!series.usesClock || samples.length < 3) return const [];

  final high = preferences.unit.convertFromMgdl(preferences.targetHighMgdl);
  final maxStep = math.min(series.maxStep, 15 * Duration.microsecondsPerMinute);
  final peaks = <ChartPeak>[];
  ChartSample? before;
  ChartSample? highest;
  for (var i = 0; i < samples.length; i++) {
    final sample = samples[i];
    final previous = i == 0 ? null : samples[i - 1];
    // Look ahead as well as back. The first copy of a repeated instant
    // must not close a run before we discover that the instant is ambiguous.
    final skip =
        sample.reading.isDisplayProvisional ||
        previous?.position == sample.position ||
        (i + 1 < samples.length && samples[i + 1].position == sample.position);
    if (skip ||
        (previous != null && sample.position - previous.position > maxStep)) {
      before = null;
      highest = null;
      if (skip) continue;
    }
    if (sample.value <= high) {
      if (before != null && highest != null) {
        peaks.add(ChartPeak(before: before, highest: highest, after: sample));
      }
      before = sample;
      highest = null;
    } else if (before != null &&
        (highest == null || sample.value > highest.value)) {
      highest = sample;
    }
  }
  return peaks;
}
