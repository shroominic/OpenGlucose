import 'dart:math' as math;

import 'dashboard_chart_series.dart';
import 'display_preferences.dart';

/// A completed run above the reference range, in chart display units.
class ChartPeak {
  const ChartPeak({
    required this.before,
    required this.highest,
    required this.after,
    this.previous,
  });

  /// Last reading at or below the upper limit before the rise.
  final ChartSample before;

  /// First reading at the maximum observed during the run.
  final ChartSample highest;

  /// First reading back at or below the upper limit.
  final ChartSample after;

  /// The run before this one in the same series.
  final ChartPeak? previous;
}

/// Use the original, time-ordered chart samples, independent of how the
/// chart groups them into candles or thins dots for display.
List<ChartPeak> chartPeaks(
  ChartSeries series,
  DisplayPreferences preferences,
) => _scan(series, preferences).peaks;

/// A run that is still above the limit at the last reading. Its maximum can
/// change, so the chart does not mark it. [ChartPeak.after] is that reading.
ChartPeak? openRise(ChartSeries series, DisplayPreferences preferences) =>
    _scan(series, preferences).open;

/// Runs above the limit that a gap, a provisional reading or a repeated time
/// cut off. Their start or end is unknown, so the chart does not mark them.
List<ChartPeak> brokenRises(
  ChartSeries series,
  DisplayPreferences preferences,
) => _scan(series, preferences).broken;

({List<ChartPeak> peaks, List<ChartPeak> broken, ChartPeak? open}) _scan(
  ChartSeries series,
  DisplayPreferences preferences,
) {
  final samples = series.samples;
  if (!series.usesClock || samples.length < 2) {
    return (peaks: const [], broken: const [], open: null);
  }

  final high = preferences.unit.convertFromMgdl(preferences.targetHighMgdl);
  final maxStep = math.min(series.maxStep, 15 * Duration.microsecondsPerMinute);
  final peaks = <ChartPeak>[];
  final broken = <ChartPeak>[];
  ChartPeak? last;
  ChartSample? before;
  ChartSample? highest;

  ChartPeak run(ChartSample after) => last = ChartPeak(
    before: before ?? highest!,
    highest: highest!,
    after: after,
    previous: last,
  );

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
      if (highest != null) broken.add(run(previous!));
      before = null;
      highest = null;
      if (skip) continue;
    }
    if (sample.value <= high) {
      if (highest != null) (before == null ? broken : peaks).add(run(sample));
      before = sample;
      highest = null;
    } else if (highest == null || sample.value > highest.value) {
      highest = sample;
    }
  }
  ChartPeak? open;
  if (highest != null) {
    final rest = run(samples.last);
    before == null ? broken.add(rest) : open = rest;
  }
  return (peaks: peaks, broken: broken, open: open);
}
