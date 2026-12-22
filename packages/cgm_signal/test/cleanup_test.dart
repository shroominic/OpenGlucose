import 'dart:math' as math;

import 'package:cgm_signal/cgm_signal.dart';
import 'package:test/test.dart';

List<SignalPoint> _points(
  List<double> values, {
  int minutes = 5,
  Map<int, int> gapBefore = const {},
  int Function(int)? run,
}) {
  var time = 0;
  return [
    for (final (i, value) in values.indexed)
      SignalPoint(
        time:
            (time += (i == 0 ? 0 : minutes) + (gapBefore[i] ?? 0)) *
            Duration.microsecondsPerMinute,
        mgdl: value,
        run: run?.call(i) ?? 0,
      ),
  ];
}

CleanSignal _clean(List<SignalPoint> points, SignalCleanup mode) =>
    cleanSignal(points, mode: mode, maxGap: const Duration(minutes: 8));

double _roughness(List<double> values) {
  var sum = 0.0;
  for (var i = 2; i < values.length; i++) {
    sum += (values[i] - 2 * values[i - 1] + values[i - 2]).abs();
  }
  return sum;
}

void main() {
  test('off and short traces are returned exactly', () {
    final points = _points([100, 220, 100, 101, 99]);
    expect(_clean(points, SignalCleanup.off).values, [100, 220, 100, 101, 99]);
    for (final mode in SignalCleanup.values) {
      expect(_clean(const [], mode).values, isEmpty);
      expect(_clean(_points([100, 200]), mode).values, [100, 200]);
    }
  });

  test('replaces one isolated high or low spike and nothing else', () {
    for (final spike in [190.0, 80.0]) {
      final result = _clean(
        _points([118, 119, 120, spike, 122, 123, 124]),
        SignalCleanup.spikes,
      );
      expect(result.spikes, {3});
      expect(result.values, [118, 119, 120, 121, 122, 123, 124]);
    }
  });

  test('keeps meals, sustained drops and steps', () {
    for (final values in [
      <double>[100, 105, 125, 160, 190, 185, 170, 150],
      <double>[140, 138, 100, 85, 80, 82, 90, 110],
      <double>[100, 100, 100, 150, 150, 150, 150],
      <double>[100, 100, 100, 150, 152, 100, 100],
    ]) {
      final result = _clean(_points(values), SignalCleanup.spikes);
      expect(result.spikes, isEmpty);
      expect(result.values, values);
    }
  });

  test('never hides or changes a value below the protected limit', () {
    for (final mode in SignalCleanup.values) {
      for (final low in [40.0, 55.0, 69.9]) {
        final values = [118.0, 119.0, 120.0, low, 122.0, 123.0, 124.0];
        final result = _clean(_points(values), mode);
        expect(result.values[3], low);
        expect(result.spikes, isEmpty);
      }
    }
  });

  test('never draws a low that was not observed', () {
    for (final values in [
      [100.0, 90.0, 80.0, 71.0, 50.0, 48.0, 50.0, 72.0, 85.0],
      [60.0, 61.0, 60.0, 180.0, 61.0, 60.0, 60.0],
      [55.0, 55.0, 56.0, 76.0, 55.0, 54.0, 55.0],
    ]) {
      for (final mode in SignalCleanup.values) {
        final result = _clean(_points(values), mode);
        for (final (i, value) in values.indexed) {
          expect(result.values[i] < 70, value < 70, reason: '$mode $i');
        }
      }
    }
  });

  test('random traces never gain or lose a low', () {
    final random = math.Random(11);
    for (var trace = 0; trace < 5000; trace++) {
      final base = 50 + random.nextDouble() * 60;
      final values = [
        for (var i = 0; i < 12; i++)
          base + random.nextDouble() * 8 + (random.nextInt(6) == 0 ? 80 : 0),
      ];
      for (final mode in SignalCleanup.values) {
        final result = _clean(_points(values), mode);
        for (final (i, value) in values.indexed) {
          expect(result.values[i] < 70, value < 70);
          if (value < 70) expect(result.values[i], value);
        }
      }
    }
  });

  test('the newest value stays exact until later evidence arrives', () {
    for (final mode in SignalCleanup.values) {
      expect(_clean(_points([120, 121, 122, 123, 190]), mode).values.last, 190);
    }
    expect(
      _clean(
        _points([120, 121, 122, 123, 190, 125]),
        SignalCleanup.spikes,
      ).spikes,
      isEmpty,
    );
  });

  test('smoothing reduces noise and follows a ramp without delay', () {
    final random = math.Random(7);
    final truth = [for (var i = 0; i < 200; i++) 140 + 40 * math.sin(i / 25)];
    final noisy = [for (final v in truth) v + random.nextDouble() * 10 - 5];
    final result = _clean(_points(noisy, minutes: 1), SignalCleanup.smooth);
    double error(List<double> v) => [
      for (var i = 0; i < v.length; i++) (v[i] - truth[i]).abs(),
    ].reduce((a, b) => a + b);
    expect(_roughness(result.values), lessThan(_roughness(noisy) / 5));
    expect(error(result.values), lessThan(error(noisy) / 2));

    final ramp = [for (var i = 0; i < 20; i++) 80.0 + 4 * i];
    final straight = _clean(_points(ramp), SignalCleanup.smooth).values;
    for (var i = 0; i < ramp.length; i++) {
      expect(straight[i], closeTo(ramp[i], 1e-6));
    }
  });

  test('values never cross a gap or a change of run', () {
    final left = [100.0, 104.0, 99.0, 103.0, 100.0];
    final right = [200.0, 206.0, 198.0, 204.0, 200.0];
    final alone = _clean(
      _points([...left, 0]),
      SignalCleanup.smooth,
    ).values.take(5);
    expect(alone, isNot(left));
    for (final points in [
      _points([...left, ...right], gapBefore: {5: 30}),
      _points([...left, ...right], run: (i) => i < 5 ? 0 : 1),
    ]) {
      final values = _clean(points, SignalCleanup.smooth).values;
      expect(values.take(5).every((v) => v < 110), isTrue);
      expect(values.skip(5).every((v) => v > 190), isTrue);
    }
  });

  test('uneven and repeated timestamps stay finite', () {
    final points = [
      for (final (i, minute) in [0, 0, 0, 1, 5, 5, 6].indexed)
        SignalPoint(
          time: minute * Duration.microsecondsPerMinute,
          mgdl: 100.0 + i,
        ),
    ];
    for (final mode in SignalCleanup.values) {
      expect(_clean(points, mode).values.every((v) => v.isFinite), isTrue);
    }
  });
}
