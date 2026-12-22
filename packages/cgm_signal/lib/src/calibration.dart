import 'dart:math' as math;

/// One raw sensor value. The unit is whatever the driver reports. A
/// calibration is only meaningful within the wear session that produced it.
final class RawSignal {
  const RawSignal({required this.minute, required this.value});

  /// Minutes on the sensor's own counter.
  final int minute;
  final double value;

  @override
  String toString() => 'RawSignal(<redacted>)';
}

/// A blood glucose meter check the user entered, on the same minute counter.
final class MeterCheck {
  const MeterCheck({required this.minute, required this.mgdl});

  final int minute;
  final double mgdl;

  @override
  String toString() => 'MeterCheck(<redacted>)';
}

enum CalibrationRejection {
  /// Fewer than [CalibrationRules.minimumChecks] checks could be paired.
  tooFewChecks,

  /// The checks are too similar to establish a slope.
  narrowRange,

  /// The signal does not rise with glucose.
  noResponse,

  /// The checks do not agree with one straight line.
  inconsistent,
}

/// Acceptance limits. They bound extrapolation. They are not accuracy claims.
final class CalibrationRules {
  const CalibrationRules({
    this.minimumChecks = 3,
    this.pairingMinutes = 5,
    this.maximumDrift = 0.15,
    this.minimumRangeMgdl = 30,
    this.maximumError = 0.20,
    this.validMinutes = Duration.minutesPerDay,
  }) : assert(minimumChecks >= 3),
       assert(pairingMinutes > 0),
       assert(validMinutes > 0);

  final int minimumChecks;

  /// Raw samples this close to a check are paired with it.
  final int pairingMinutes;

  /// A check is ignored if the paired signal moves by more than this fraction.
  /// Blood and interstitial glucose differ most while glucose changes quickly.
  final double maximumDrift;
  final double minimumRangeMgdl;

  /// Highest accepted mean leave-one-out relative error.
  final double maximumError;

  /// No estimate is produced further than this from the nearest check.
  final int validMinutes;
}

sealed class CalibrationResult {
  const CalibrationResult();
}

final class CalibrationRejected extends CalibrationResult {
  const CalibrationRejected(this.reason);
  final CalibrationRejection reason;
}

/// A straight line learned only from the user's own meter checks. It contains
/// no factory constants, vendor tables or model-specific corrections.
///
/// Every estimate is provisional. Do not export it, use it for alerts or store
/// it as a confirmed reading. Always keep the raw value.
final class SignalCalibration extends CalibrationResult {
  SignalCalibration._({
    required this.slope,
    required this.intercept,
    required this.meanRelativeError,
    required List<int> checkMinutes,
    required double low,
    required double high,
    required CalibrationRules rules,
  }) : _checkMinutes = checkMinutes,
       _low = low,
       _high = high,
       _rules = rules;

  static const reportableLowMgdl = 40.0;
  static const reportableHighMgdl = 400.0;

  final double slope;
  final double intercept;

  /// How well each check was predicted by the others. This measures agreement
  /// between the checks, not the accuracy of a future estimate.
  final double meanRelativeError;

  final List<int> _checkMinutes;
  final double _low;
  final double _high;
  final CalibrationRules _rules;

  int get checks => _checkMinutes.length;

  /// Null whenever the calibration cannot support an estimate. Callers must
  /// show a gap instead of substituting the raw or a previous value.
  double? estimate(RawSignal sample) {
    if (!sample.value.isFinite || sample.value <= 0) return null;
    if (!_checkMinutes.any(
      (minute) => (minute - sample.minute).abs() <= _rules.validMinutes,
    )) {
      return null;
    }
    final mgdl = slope * sample.value + intercept;
    final margin = math.max(30.0, (_high - _low) / 2);
    if (mgdl < math.max(reportableLowMgdl, _low - margin) ||
        mgdl > math.min(reportableHighMgdl, _high + margin)) {
      return null;
    }
    return mgdl;
  }

  @override
  String toString() => 'SignalCalibration(checks: $checks, <redacted>)';
}

/// Fit [samples] to [checks]. Order does not matter. Both lists must come from
/// one wear session and use the same minute counter.
CalibrationResult calibrateSignal({
  required Iterable<RawSignal> samples,
  required Iterable<MeterCheck> checks,
  CalibrationRules rules = const CalibrationRules(),
}) {
  final raw = [
    for (final sample in samples)
      if (sample.value.isFinite && sample.value > 0) sample,
  ];
  // A repeated entry at one minute must not count as independent evidence.
  final byMinute = <int, List<double>>{};
  for (final check in checks) {
    if (check.mgdl.isFinite && check.mgdl >= 20 && check.mgdl <= 600) {
      (byMinute[check.minute] ??= []).add(check.mgdl);
    }
  }
  final pairs = <_Pair>[];
  for (final MapEntry(key: minute, value: values) in byMinute.entries) {
    final near = [
      for (final sample in raw)
        if ((sample.minute - minute).abs() <= rules.pairingMinutes)
          sample.value,
    ];
    // One sample cannot show whether the signal was changing.
    if (near.length < 2) continue;
    final signal = median(near);
    final drift = near.reduce(math.max) - near.reduce(math.min);
    if (drift > signal * rules.maximumDrift) continue;
    pairs.add(_Pair(minute, signal, median(values)));
  }
  if (pairs.length < rules.minimumChecks) {
    return const CalibrationRejected(CalibrationRejection.tooFewChecks);
  }
  final glucose = pairs.map((pair) => pair.mgdl);
  final low = glucose.reduce(math.min);
  final high = glucose.reduce(math.max);
  if (high - low < rules.minimumRangeMgdl) {
    return const CalibrationRejected(CalibrationRejection.narrowRange);
  }
  final line = _fit(pairs);
  if (line == null || line.slope <= 0) {
    return const CalibrationRejected(CalibrationRejection.noResponse);
  }
  var error = 0.0;
  for (final pair in pairs) {
    final other = _fit([
      for (final item in pairs)
        if (!identical(item, pair)) item,
    ]);
    // One check alone defines the slope. Another check is needed.
    if (other == null || other.slope <= 0) {
      return const CalibrationRejected(CalibrationRejection.inconsistent);
    }
    error +=
        (other.slope * pair.signal + other.intercept - pair.mgdl).abs() /
        pair.mgdl;
  }
  error /= pairs.length;
  if (!(error <= rules.maximumError)) {
    return const CalibrationRejected(CalibrationRejection.inconsistent);
  }
  return SignalCalibration._(
    slope: line.slope,
    intercept: line.intercept,
    meanRelativeError: error,
    checkMinutes: [for (final pair in pairs) pair.minute],
    low: low,
    high: high,
    rules: rules,
  );
}

final class _Pair {
  const _Pair(this.minute, this.signal, this.mgdl);
  final int minute;
  final double signal;
  final double mgdl;
}

/// Weighted least squares. Meter error grows with glucose, so each check is
/// weighted by the inverse square of its value.
({double slope, double intercept})? _fit(List<_Pair> pairs) {
  var weight = 0.0, meanX = 0.0, meanY = 0.0;
  for (final pair in pairs) {
    final w = 1 / (pair.mgdl * pair.mgdl);
    weight += w;
    meanX += w * pair.signal;
    meanY += w * pair.mgdl;
  }
  meanX /= weight;
  meanY /= weight;
  var xx = 0.0, xy = 0.0;
  for (final pair in pairs) {
    final w = 1 / (pair.mgdl * pair.mgdl);
    final dx = pair.signal - meanX;
    xx += w * dx * dx;
    xy += w * dx * (pair.mgdl - meanY);
  }
  // Relative to the signal size, so the test does not depend on raw units.
  if (xx <= weight * meanX * meanX * 1e-6) return null;
  final slope = xy / xx;
  return (slope: slope, intercept: meanY - slope * meanX);
}

/// Middle value, or the mean of the two middle values. [values] must not be
/// empty.
double median(Iterable<double> values) {
  final sorted = values.toList()..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}
