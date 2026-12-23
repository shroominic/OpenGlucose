import 'dart:math' as math;

import 'calibration.dart' show median;

enum SignalCleanup {
  /// Return every value unchanged.
  off,

  /// Replace isolated single-sample spikes.
  spikes,

  /// Replace spikes, then reduce noise.
  smooth,
}

/// One observation in time order. [run] separates data that must not influence
/// each other, such as provisional and confirmed values.
final class SignalPoint {
  const SignalPoint({required this.time, required this.mgdl, this.run = 0});

  /// Elapsed microseconds.
  final int time;
  final double mgdl;
  final int run;
}

final class CleanSignal {
  const CleanSignal(this.values, this.spikes);

  /// Same length and order as the input.
  final List<double> values;

  /// Indices whose observation was treated as an artifact.
  final Set<int> spikes;
}

/// Clean a time-ordered trace for display. Keep and show the original
/// observations elsewhere. Never store, export or alert on the result.
///
/// The filter cannot hide a low. A value below [protectBelow] is returned
/// exactly and is never classified as a spike. The newest value is also exact,
/// because no later evidence can confirm or reject it. An observation at or
/// above [protectBelow] is never drawn below that limit. Values never cross a
/// gap longer than [maxGap] or a change of [SignalPoint.run].
CleanSignal cleanSignal(
  List<SignalPoint> points, {
  required SignalCleanup mode,
  required Duration maxGap,
  double protectBelow = 70,
}) {
  final values = [for (final point in points) point.mgdl];
  if (mode == SignalCleanup.off || points.length < 3) {
    return CleanSignal(values, const {});
  }
  final limit = maxGap.inMicroseconds;
  final spikes = <int>{};
  final segments = <(int, int)>[];
  for (var first = 0; first < points.length;) {
    var last = first;
    while (last + 1 < points.length &&
        points[last + 1].run == points[last].run &&
        points[last + 1].time - points[last].time <= limit) {
      last++;
    }
    segments.add((first, last));
    first = last + 1;
  }

  for (final (first, last) in segments) {
    for (var i = first + 2; i <= last - 2; i++) {
      if (points[i].mgdl < protectBelow || !_isSpike(points, i, first, last)) {
        continue;
      }
      // The neighbours are observations, never earlier replacements. Two
      // adjacent samples cannot both be isolated.
      final before = points[i - 1];
      final after = points[i + 1];
      final span = after.time - before.time;
      final at = span == 0 ? 0.5 : (points[i].time - before.time) / span;
      final bridge = before.mgdl + (after.mgdl - before.mgdl) * at;
      // Keep the observation when bridging would draw an unobserved low.
      if (bridge < protectBelow) continue;
      spikes.add(i);
      values[i] = bridge;
    }
  }
  if (mode == SignalCleanup.spikes) return CleanSignal(values, spikes);

  final despiked = List.of(values);
  for (final (first, last) in segments) {
    final count = last - first;
    if (count < 2) continue;
    final cadence = (points[last].time - points[first].time) / count;
    final sigma = math.max(4.0 * Duration.microsecondsPerMinute, cadence);
    for (var i = first; i <= last; i++) {
      if (i == points.length - 1 || points[i].mgdl < protectBelow) continue;
      // Smoothing must not draw a low that was not observed either.
      values[i] = math.max(
        protectBelow,
        _localLine(points, despiked, i, first, last, sigma),
      );
    }
  }
  return CleanSignal(values, spikes);
}

/// A single sample far from the neighbours on both sides, while those
/// neighbours agree with each other. A real rise or fall changes the next
/// samples too, so it does not match.
bool _isSpike(List<SignalPoint> points, int i, int first, int last) {
  final around = [
    for (var j = math.max(first, i - 3); j <= math.min(last, i + 3); j++)
      if (j != i) points[j].mgdl,
  ];
  final center = median(around);
  final spread = 1.4826 * median(around.map((v) => (v - center).abs()));
  final limit = math.max(3 * spread, math.max(12.0, center * .15));
  final before = points[i - 1].mgdl;
  final after = points[i + 1].mgdl;
  final value = points[i].mgdl;
  return (value - center).abs() > limit &&
      (value - before) * (value - after) > 0 &&
      math.min((value - before).abs(), (value - after).abs()) > limit &&
      (before - after).abs() <= limit / 2;
}

/// Gaussian-weighted straight line at one point. Unlike a moving average it
/// follows a steady rise without delay, including at the ends of a segment.
double _localLine(
  List<SignalPoint> points,
  List<double> values,
  int i,
  int first,
  int last,
  double sigma,
) {
  final reach = 2.5 * sigma;
  final time = points[i].time;
  var w0 = 0.0, w1 = 0.0, w2 = 0.0, y0 = 0.0, y1 = 0.0;
  void add(int j) {
    final x = (points[j].time - time) / sigma;
    final w = math.exp(-x * x / 2);
    w0 += w;
    w1 += w * x;
    w2 += w * x * x;
    y0 += w * values[j];
    y1 += w * x * values[j];
  }

  add(i);
  for (var j = i - 1; j >= first && time - points[j].time <= reach; j--) {
    add(j);
  }
  for (var j = i + 1; j <= last && points[j].time - time <= reach; j++) {
    add(j);
  }
  final determinant = w0 * w2 - w1 * w1;
  if (determinant <= 1e-9) return values[i];
  return (w2 * y0 - w1 * y1) / determinant;
}
