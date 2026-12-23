import 'package:cgm_signal/cgm_signal.dart';
import 'package:test/test.dart';

/// Synthetic response. No constants from any sensor.
double _signal(double mgdl) => (mgdl + 20) * 7;

List<RawSignal> _around(int minute, double mgdl, {double noise = 0}) => [
  for (var i = -2; i <= 2; i++)
    RawSignal(minute: minute + i, value: _signal(mgdl) * (1 + i * noise)),
];

CalibrationRejection _reason(CalibrationResult result) =>
    (result as CalibrationRejected).reason;

void main() {
  final samples = [
    ..._around(100, 80),
    ..._around(300, 120),
    ..._around(500, 180),
  ];
  const checks = [
    MeterCheck(minute: 500, mgdl: 180),
    MeterCheck(minute: 100, mgdl: 80),
    MeterCheck(minute: 300, mgdl: 120),
  ];

  test('recovers a linear response from meter checks in any order', () {
    final result =
        calibrateSignal(samples: samples.reversed, checks: checks)
            as SignalCalibration;
    expect(result.checks, 3);
    expect(result.slope, closeTo(1 / 7, 1e-9));
    expect(result.intercept, closeTo(-20, 1e-6));
    expect(result.meanRelativeError, closeTo(0, 1e-9));
    expect(
      result.estimate(RawSignal(minute: 600, value: _signal(150))),
      closeTo(150, 1e-6),
    );
  });

  test('raw units do not change the estimate', () {
    for (final scale in [1e-3, 1.0, 1e4]) {
      final result =
          calibrateSignal(
                samples: [
                  for (final s in samples)
                    RawSignal(minute: s.minute, value: s.value * scale),
                ],
                checks: checks,
              )
              as SignalCalibration;
      expect(
        result.estimate(RawSignal(minute: 400, value: _signal(100) * scale)),
        closeTo(100, 1e-6),
      );
    }
  });

  test('gives no estimate outside its evidence', () {
    final result =
        calibrateSignal(samples: samples, checks: checks) as SignalCalibration;
    double? at(int minute, double mgdl) =>
        result.estimate(RawSignal(minute: minute, value: _signal(mgdl)));
    expect(at(600, 229), isNotNull);
    expect(at(600, 231), isNull);
    expect(at(600, 39), isNull);
    expect(at(500 + 1440, 120), isNotNull);
    expect(at(501 + 1440, 120), isNull);
    for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
      expect(result.estimate(RawSignal(minute: 400, value: bad)), isNull);
    }
  });

  test('rejects too few, repeated, unpaired and drifting checks', () {
    CalibrationRejection reason(
      List<MeterCheck> checks, [
      List<RawSignal>? raw,
    ]) => _reason(calibrateSignal(samples: raw ?? samples, checks: checks));
    expect(reason(const []), CalibrationRejection.tooFewChecks);
    expect(
      reason([checks[0], checks[1], checks[1], checks[1]]),
      CalibrationRejection.tooFewChecks,
    );
    expect(
      reason([...checks.take(2), const MeterCheck(minute: 310, mgdl: 120)]),
      CalibrationRejection.tooFewChecks,
    );
    expect(
      reason([...checks.take(2), const MeterCheck(minute: 300, mgdl: 0)]),
      CalibrationRejection.tooFewChecks,
    );
    // One nearby sample cannot show whether the signal was steady.
    expect(
      reason(checks, [
        ..._around(100, 80),
        RawSignal(minute: 300, value: _signal(120)),
        ..._around(500, 180),
      ]),
      CalibrationRejection.tooFewChecks,
    );
    expect(
      reason(checks, [
        ..._around(100, 80),
        ..._around(300, 120, noise: .05),
        ..._around(500, 180),
      ]),
      CalibrationRejection.tooFewChecks,
    );
  });

  test('rejects a narrow range, a flat signal and a falling signal', () {
    CalibrationRejection fit(List<(double, double)> pairs) => _reason(
      calibrateSignal(
        samples: [
          for (final (i, pair) in pairs.indexed)
            for (final offset in [-1, 1])
              RawSignal(minute: i * 100 + offset, value: pair.$1),
        ],
        checks: [
          for (final (i, pair) in pairs.indexed)
            MeterCheck(minute: i * 100, mgdl: pair.$2),
        ],
      ),
    );
    expect(
      fit([(700, 100), (740, 110), (780, 120)]),
      CalibrationRejection.narrowRange,
    );
    expect(
      fit([(700, 80), (700, 120), (700, 180)]),
      CalibrationRejection.noResponse,
    );
    expect(
      fit([(900, 80), (800, 120), (700, 180)]),
      CalibrationRejection.noResponse,
    );
    // The third check alone supplies the slope.
    expect(
      fit([(700, 90), (700, 92), (1400, 180)]),
      CalibrationRejection.inconsistent,
    );
    expect(
      fit([(700, 80), (1000, 210), (1100, 95), (1500, 200)]),
      CalibrationRejection.inconsistent,
    );
  });

  test('never prints health data', () {
    final result = calibrateSignal(samples: samples, checks: checks);
    for (final value in [result, samples.first, checks.first]) {
      expect('$value', contains('<redacted>'));
      expect('$value', isNot(contains('180')));
    }
  });
}
