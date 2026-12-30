import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';

ChartSeries _trace(
  List<int> minutes,
  double Function(int) value, {
  SignalCleanup mode = SignalCleanup.spikes,
  int start = 0,
}) {
  final origin = DateTime.utc(2026, 1, 1);
  return ChartSeries(
    readings: [
      for (final minute in minutes)
        CgmReading(
          source: CgmRecordSource.vendor,
          sensorMinute: minute,
          recordedAt: origin.add(Duration(minutes: minute)),
          valueMgdl: value(minute),
        ),
    ],
    now: origin.add(Duration(minutes: minutes.last)),
    minutes: minutes.last - start,
    preferences: DisplayPreferences(signalCleanup: mode),
  );
}

void main() {
  final mixed = [
    for (var i = 0; i <= 90; i += 5) i,
    91,
    92,
    93,
    99,
    100,
    101,
    102,
  ];

  test('spike removal never looks across a six-minute live outage', () {
    for (final peak in [93, 99]) {
      final series = _trace(mixed, (minute) => minute == peak ? 160 : 100);
      expect(series.cadence, 5 * Duration.microsecondsPerMinute);
      expect(series.connects(mixed.indexOf(99)), isFalse);
      final sample = series.samples[mixed.indexOf(peak)];
      expect(sample.trace, sample.value);
    }
  });

  test('smoothing preserves independent levels on each side of an outage', () {
    final series = _trace(
      mixed,
      (minute) => minute < 99 ? 100 : 150,
      mode: SignalCleanup.smooth,
    );
    for (final sample in series.samples) {
      expect(sample.trace, closeTo(sample.value, 1e-8));
    }
  });

  test('cleanup follows repeated five-minute history on a live chart', () {
    final series = _trace(
      [0, 5, 10, 15, for (var i = 20; i <= 60; i++) i],
      (minute) => minute == 10 ? 160 : 100,
    );
    expect(series.cadence, Duration.microsecondsPerMinute);
    expect(series.connects(2), isTrue);
    expect(series.samples[2].trace, 100);
    expect(series.samples[2].value, 160);
  });

  test('offscreen context cannot clean across a gap at the left edge', () {
    final series = _trace(
      [0, 1, 2, 3, 4, 10, 11, for (var i = 12; i <= 102; i += 5) i],
      (minute) => minute == 10 ? 160 : 100,
      start: 10,
    );
    expect(series.samples.first.trace, 160);
  });

  test('offscreen context never joins visibly separate observations', () {
    final series = _trace(
      [0, 5, 10, for (var i = 15; i <= 60; i++) i],
      (minute) => minute == 15 ? 160 : 100,
      start: 10,
    );
    expect(series.connects(1), isFalse);
    expect(series.samples[1].trace, 160);
  });
}
