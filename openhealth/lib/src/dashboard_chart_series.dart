import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart';

import 'display_preferences.dart';

/// Chart coordinates are elapsed microseconds. Time-zone conversion happens
/// only when formatting labels. Untimed archives use sensor minutes instead.
class ChartSample {
  const ChartSample(this.reading, this.position, this.value, [double? trace])
    : trace = trace ?? value;

  final CgmReading reading;
  final int position;
  final double value;

  /// Height of the drawn mark. It differs from [value] only with optional
  /// signal cleanup. Labels and selection always report [value].
  final double trace;
}

class ChartSeries {
  factory ChartSeries({
    required List<CgmReading> readings,
    required DisplayPreferences preferences,
    required int minutes,
    DateTime? now,
  }) {
    final usesClock =
        readings.isEmpty || readings.any((r) => r.recordedAt != null);
    final cutoff = usesClock ? now?.microsecondsSinceEpoch : null;
    final window = minutes * Duration.microsecondsPerMinute;
    final liveStart = cutoff == null || minutes == 0 ? null : cutoff - window;
    int? first;
    final samples = <ChartSample>[];
    var sorted = true;
    for (final reading in readings) {
      // Never invent a wall-clock timestamp for an unanchored sample. These
      // can still be inspected on a sensor-minute-only historical chart.
      final position = usesClock
          ? reading.recordedAt?.microsecondsSinceEpoch
          : reading.sensorMinute == null
          ? null
          : reading.sensorMinute! * Duration.microsecondsPerMinute;
      if (position == null || (cutoff != null && position > cutoff)) {
        continue;
      }
      first = math.min(first ?? position, position);
      // A live session can contain weeks of history. Avoid allocating or
      // calibrating every old observation during each pointer movement.
      if (liveStart != null && position < liveStart) continue;
      if (!reading.isChartReading(preferences)) continue;
      final value = reading.displayValue(preferences);
      if (samples.isNotEmpty && samples.last.position > position) {
        sorted = false;
      }
      samples.add(ChartSample(reading, position, value));
    }
    if (!sorted) samples.sort((a, b) => a.position.compareTo(b.position));
    final end = cutoff ?? samples.lastOrNull?.position ?? 0;
    final earliest = first ?? end;
    final start = minutes == 0 ? earliest : end - window;
    if (liveStart == null && minutes > 0) {
      samples.removeWhere((s) => s.position < start);
    }
    final cadence = _samplingInterval(samples);
    return ChartSeries._(
      samples: _traced(samples, preferences, cadence),
      start: start,
      end: end,
      usesClock: usesClock,
      historyMinutes: (end - earliest) ~/ Duration.microsecondsPerMinute,
      cadence: cadence,
      isCleaned: samples.isNotEmpty && _cleans(preferences),
    );
  }

  /// Whether the drawn trace can differ from the observations.
  static bool _cleans(DisplayPreferences preferences) =>
      preferences.signalCleanup != SignalCleanup.off &&
      // Candles already summarize observed highs and lows. Keep them exact.
      preferences.chartStyle != ChartStyle.candles;

  static List<ChartSample> _traced(
    List<ChartSample> samples,
    DisplayPreferences preferences,
    int cadence,
  ) {
    if (!_cleans(preferences)) return samples;
    final clean = cleanSignal(
      [
        for (final sample in samples)
          SignalPoint(
            time: sample.position,
            mgdl: preferences.calibrate(sample.reading.valueMgdl),
            run: sample.reading.isDisplayProvisional ? 1 : 0,
          ),
      ],
      mode: preferences.signalCleanup,
      maxGap: Duration(microseconds: _maxStep(cadence)),
      // A higher personal limit protects more values, never fewer.
      protectBelow: math.max(70, preferences.targetLowMgdl),
    );
    return [
      for (final (i, sample) in samples.indexed)
        ChartSample(
          sample.reading,
          sample.position,
          sample.value,
          preferences.unit.convertFromMgdl(clean.values[i]),
        ),
    ];
  }

  static int _maxStep(int cadence) => cadence * 3 ~/ 2;

  const ChartSeries._({
    required this.samples,
    required this.start,
    required this.end,
    required this.usesClock,
    required this.historyMinutes,
    required this.cadence,
    required this.isCleaned,
  });

  final List<ChartSample> samples;
  final int start;
  final int end;
  final bool usesClock;
  final int historyMinutes;
  final int cadence;

  /// The chart must say when its line is not the plain observations.
  final bool isCleaned;
  int get maxStep => _maxStep(cadence);

  /// Use the observed sampling cadence, never treating a long outage as
  /// the regular interval. Native, demo and sample datasets differ in cadence.
  static int _samplingInterval(List<ChartSample> samples) {
    final counts = List<int>.filled(16, 0);
    var cadence = 5;
    for (var i = 1; i < samples.length; i++) {
      final delta = samples[i].position - samples[i - 1].position;
      final step = (delta / Duration.microsecondsPerMinute).round();
      if (step < 1 || step > 15) continue;
      counts[step]++;
      if (counts[step] > counts[cadence] ||
          (counts[step] == counts[cadence] && step < cadence)) {
        cadence = step;
      }
    }
    if (counts[cadence] < 2) cadence = math.min(5, cadence);
    return cadence * Duration.microsecondsPerMinute;
  }

  double fraction(int position) =>
      start == end ? 0.5 : (position - start) / (end - start);

  int positionAt(double fraction) =>
      start + ((end - start) * fraction.clamp(0, 1)).round();

  /// Lookup uses original observations, including short excursions on dense
  /// charts. A pointer inside a recording gap must not select a distant value.
  int? nearest(double fraction) {
    if (samples.isEmpty) return null;
    final target = positionAt(fraction);
    var left = 0;
    var right = samples.length - 1;
    while (left < right) {
      final mid = (left + right) ~/ 2;
      if (samples[mid].position < target) {
        left = mid + 1;
      } else {
        right = mid;
      }
    }
    if (left > 0 &&
        (samples[left - 1].position - target).abs() <
            (samples[left].position - target).abs()) {
      left--;
    }
    return (samples[left].position - target).abs() <= maxStep ~/ 2
        ? left
        : null;
  }
}
