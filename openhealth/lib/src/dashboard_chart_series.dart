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

typedef _Trace = ({
  DisplayPreferences preferences,
  List<ChartSample> context,
  List<ChartSample> samples,
});

/// A single cleaned trace, scoped to one chart's lifetime. The time axis and
/// selection must still update when the clock advances between readings.
final class ChartTraceCache {
  _Trace? _entry;

  List<ChartSample>? _lookup(
    List<ChartSample> samples,
    List<ChartSample> context,
    DisplayPreferences preferences,
  ) {
    final cached = _entry;
    if (cached != null &&
        identical(cached.preferences, preferences) &&
        _sameReadings(cached.context, context) &&
        _sameReadings(cached.samples, samples)) {
      return cached.samples;
    }
    return null;
  }

  // Histories may be rebuilt or updated in place. Check each immutable
  // reading, including any backfill and the context just outside the window.
  static bool _sameReadings(List<ChartSample> a, List<ChartSample> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i].reading, b[i].reading) ||
          a[i].position != b[i].position) {
        return false;
      }
    }
    return true;
  }
}

class ChartSeries {
  factory ChartSeries({
    required List<CgmReading> readings,
    required DisplayPreferences preferences,
    required int minutes,
    DateTime? now,
    bool forDisplay = true,
    ChartTraceCache? traceCache,
  }) {
    final usesClock =
        readings.isEmpty || readings.any((r) => r.recordedAt != null);
    final cutoff = usesClock ? now?.microsecondsSinceEpoch : null;
    final window = minutes * Duration.microsecondsPerMinute;
    final liveStart = cutoff == null || minutes == 0 ? null : cutoff - window;
    final clean = forDisplay && _cleans(preferences);
    final collectFrom = liveStart == null || !clean
        ? liveStart
        : liveStart - _maxContextSpan;
    int? first;
    final samples = <ChartSample>[];
    final context = <ChartSample>[];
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
      if (collectFrom != null && position < collectFrom) continue;
      if (!reading.isChartReading(preferences)) continue;
      final sample = ChartSample(
        reading,
        position,
        reading.displayValue(preferences),
      );
      // Sort live context separately. A late backfill outside the window
      // must not reorder visible readings that have the same timestamp.
      if (liveStart != null && position < liveStart) {
        context.add(sample);
        continue;
      }
      if (samples.isNotEmpty && samples.last.position > position) {
        sorted = false;
      }
      samples.add(sample);
    }
    if (!sorted) samples.sort((a, b) => a.position.compareTo(b.position));
    final end = cutoff ?? samples.lastOrNull?.position ?? 0;
    final earliest = first ?? end;
    final start = minutes == 0 ? earliest : end - window;
    // Only the filter can see earlier samples. In particular, cadence,
    // selection, peaks and the chart scale use the same window as before.
    if (context.isNotEmpty) {
      context.sort((a, b) => a.position.compareTo(b.position));
      if (context.length > _maxContext) {
        context.removeRange(0, context.length - _maxContext);
      }
    } else if (liveStart == null && minutes > 0) {
      // Archive windows end at the last eligible observation.
      final hidden = samples.takeWhile((s) => s.position < start).length;
      if (clean && hidden < samples.length) {
        context.addAll(
          samples.getRange(math.max(0, hidden - _maxContext), hidden),
        );
      }
      samples.removeRange(0, hidden);
    }
    final cadence = _samplingInterval(samples);
    final isCleaned = clean && samples.isNotEmpty;
    if (!isCleaned) traceCache?._entry = null;
    return ChartSeries._(
      samples: isCleaned
          ? _traced(samples, context, preferences, cadence, traceCache)
          : samples,
      start: start,
      end: end,
      usesClock: usesClock,
      historyMinutes: (end - earliest) ~/ Duration.microsecondsPerMinute,
      cadence: cadence,
      isCleaned: isCleaned,
    );
  }

  /// Whether the drawn trace can differ from the observations.
  static bool _cleans(DisplayPreferences preferences) =>
      preferences.signalCleanup != SignalCleanup.off &&
      // Candles already summarize observed highs and lows. Keep them exact.
      preferences.chartStyle != ChartStyle.candles;

  // The smoother reaches ten minutes at one-minute cadence. Spike detection
  // needs three additional neighbours. Bound the live scan even at the
  // slowest supported cadence (15 minutes).
  static const int _maxContext = 10 + 3;
  static final int _maxContextSpan =
      _maxContext * _maxStep(15 * Duration.microsecondsPerMinute);

  static bool _sameRun(CgmReading before, CgmReading after) {
    if (before.isDisplayProvisional != after.isDisplayProvisional) return false;
    // A reset of the sensor clock can mark a different wear session.
    final a = before.sensorMinute;
    final b = after.sensorMinute;
    return a == null || b == null ? a == b : a <= b;
  }

  static List<ChartSample> _traced(
    List<ChartSample> samples,
    List<ChartSample> context,
    DisplayPreferences preferences,
    int cadence,
    ChartTraceCache? cache,
  ) {
    final cached = cache?._lookup(samples, context, preferences);
    if (cached != null) return cached;
    final points = <SignalPoint>[];
    CgmReading? previous;
    var run = 0;
    for (final sample in context.followedBy(samples)) {
      final reading = sample.reading;
      if (previous != null && !_sameRun(previous, reading)) run++;
      points.add(
        SignalPoint(
          time: sample.position,
          mgdl: preferences.calibrate(reading.valueMgdl),
          run: run,
        ),
      );
      previous = reading;
    }
    final clean = cleanSignal(
      points,
      mode: preferences.signalCleanup,
      maxGap: Duration(microseconds: _maxStep(cadence)),
      // A higher personal limit protects more values, never fewer.
      protectBelow: math.max(70, preferences.targetLowMgdl),
    );
    final traced = List<ChartSample>.unmodifiable([
      for (final (i, sample) in samples.indexed)
        ChartSample(
          sample.reading,
          sample.position,
          sample.value,
          preferences.unit.convertFromMgdl(clean.values[context.length + i]),
        ),
    ]);
    cache?._entry = (
      preferences: preferences,
      context: context,
      samples: traced,
    );
    return traced;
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
