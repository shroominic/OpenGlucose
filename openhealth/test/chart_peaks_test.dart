import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';

final _start = DateTime.utc(2026, 1, 1, 23, 50);

CgmReading _reading(
  int minute,
  double value, {
  bool provisional = false,
  int micros = 0,
  CgmRecordSource source = CgmRecordSource.vendor,
}) => CgmReading(
  source: source,
  recordedAt: _start.add(Duration(minutes: minute, microseconds: micros)),
  valueMgdl: value,
  isDisplayProvisional: provisional,
);

List<ChartPeak> _peaks(
  List<CgmReading> readings, {
  DisplayPreferences preferences = const DisplayPreferences(),
  DateTime? now,
  int minutes = 0,
}) => chartPeaks(
  ChartSeries(
    readings: readings,
    preferences: preferences,
    minutes: minutes,
    now: now,
  ),
  preferences,
);

void main() {
  test('a late conflicting sensor minute invalidates the earlier maximum', () {
    expect(
      _peaks([
        _reading(0, 100).copyWith(sensorMinute: 0),
        _reading(1, 140).copyWith(sensorMinute: 1),
        _reading(2, 100).copyWith(sensorMinute: 2),
        _reading(3, 95).copyWith(sensorMinute: 1),
      ]),
      isEmpty,
    );
  });

  test('a numbered backfill cannot mask or supply a confirmed rise', () {
    final confirmed = [
      for (final (minute, value) in [
        90.0,
        90.0,
        100.0,
        109.0,
        112.0,
        105.0,
        95.0,
      ].indexed)
        _reading(
          2 * minute,
          value,
          source: CgmRecordSource.broadcast,
        ).copyWith(sensorMinute: 2 * minute),
    ];
    final backfill = [
      for (var m = 0; m <= 12; m++)
        _reading(
          m,
          m == 5 ? 180 : 97,
          provisional: true,
          micros: m % 3 == 0 ? 1000000 : 0,
        ).copyWith(sensorMinute: m),
    ];
    for (final unit in GlucoseUnit.values) {
      final prefs = DisplayPreferences(unit: unit, targetHighMgdl: 170);
      final peak = _peaks([
        ...backfill,
        ...confirmed,
      ], preferences: prefs).single;
      expect(peak.sustained, isTrue);
      expect(peak.highest.reading, same(confirmed[4]));
      expect(_peaks(backfill, preferences: prefs), isEmpty);
      final conflict = confirmed[4].copyWith(
        recordedAt: confirmed[4].recordedAt!.add(const Duration(seconds: 1)),
        valueMgdl: 97,
      );
      expect(
        _peaks([...backfill, ...confirmed, conflict], preferences: prefs),
        isEmpty,
      );
    }
  });

  test('a brief in-range outlier or gradual drift cannot start a rise', () {
    for (final value in [72.0, 119.0]) {
      expect(
        _peaks([
          for (var m = 0; m < 40; m++) _reading(m, m == 6 ? value : 98),
        ]),
        isEmpty,
      );
    }
    expect(
      _peaks([for (var m = 0; m < 150; m++) _reading(m, 90 + m / 6)]),
      isEmpty,
    );
  });

  test('real gaps interrupt a climb even with a provisional stream', () {
    final readings = [
      for (var m = 0; m < 36; m++)
        _reading(m, 90, provisional: true).copyWith(sensorMinute: m),
      for (var m = 0; m < 36; m++)
        if (m < 10 || m > 20)
          _reading(
            m,
            m > 20 && m < 30 ? 114 : 92,
            source: CgmRecordSource.broadcast,
          ).copyWith(sensorMinute: m),
    ];
    expect(_peaks(readings), isEmpty);
  });

  test('a distant duplicate cannot hide a local outage', () {
    final stream = [
      for (final m in [0, 1, 2, 3, 8, 9])
        _reading(
          m,
          m == 3 || m == 8 ? 110 : 90,
          source: CgmRecordSource.broadcast,
        ).copyWith(sensorMinute: m),
    ];
    final extra = _reading(0, 90, provisional: true).copyWith(sensorMinute: 0);
    expect(_peaks(stream), isEmpty);
    expect(_peaks([extra, ...stream]), isEmpty);
  });

  test('uses the nearest boundaries and first maximum of each run', () {
    final samples = [
      _reading(0, 100),
      _reading(5, 120),
      _reading(10, 125),
      _reading(15, 140),
      _reading(20, 130),
      _reading(25, 140),
      _reading(30, 120),
      _reading(35, 121),
      _reading(40, 98),
    ];
    final peaks = _peaks(samples.reversed.toList());
    expect(peaks, hasLength(2));
    expect(peaks.first.before.reading, same(samples[1]));
    expect(peaks.first.highest.reading, same(samples[3]));
    expect(peaks.first.after.reading, same(samples[6]));
    expect(peaks.last.before, same(peaks.first.after));
    expect(peaks.last.highest.reading, same(samples[7]));
    expect(peaks.last.after.reading, same(samples[8]));
  });

  test('compares unrounded, adjusted values with the chosen upper limit', () {
    for (final unit in GlucoseUnit.values) {
      final preferences = DisplayPreferences(
        unit: unit,
        calibrationOffset: 10,
        targetHighMgdl: 135,
      );
      final samples = [_reading(0, 125), _reading(5, 125.1), _reading(10, 125)];
      final peak = _peaks(samples, preferences: preferences).single;
      expect(peak.before.value, unit.convertFromMgdl(135));
      expect(peak.highest.value, unit.convertFromMgdl(135.1));
      expect(peak.highest.reading.valueMgdl, 125.1);
      expect(peak.after.value, unit.convertFromMgdl(135));
      expect(_peaks(samples), isEmpty);
    }
  });

  test('requires both boundaries in the window and ignores the future', () {
    final samples = [_reading(0, 119), _reading(5, 121), _reading(10, 120)];
    final end = samples.last.recordedAt!;
    expect(_peaks(samples, now: end, minutes: 10), hasLength(1));
    expect(_peaks(samples, now: end, minutes: 9), isEmpty);
    expect(
      _peaks(samples, now: end.subtract(const Duration(microseconds: 1))),
      isEmpty,
    );
    expect(
      _peaks([_reading(0, 150), _reading(5, 100), _reading(10, 130)]),
      isEmpty,
    );
  });

  test('a backfill can complete a run broken by a missing sample', () {
    final samples = [
      _reading(0, 119),
      _reading(5, 130),
      _reading(15, 135),
      _reading(20, 110),
    ];
    expect(_peaks(samples), isEmpty);
    final backfill = _reading(10, 145);
    expect(
      _peaks([...samples, backfill]).single.highest.reading,
      same(backfill),
    );
  });

  test('allows a gap up to the chart step, capped at 15 minutes', () {
    for (final cadence in [5, 15]) {
      final limit = cadence == 5
          ? const Duration(minutes: 7, seconds: 30).inMicroseconds
          : const Duration(minutes: 15).inMicroseconds;
      List<ChartPeak> withGap(int micros) => _peaks([
        _reading(0, 110),
        _reading(cadence, 115),
        _reading(cadence * 2, 135),
        _reading(cadence * 2, 110, micros: micros),
      ]);
      expect(withGap(limit), hasLength(1));
      expect(withGap(limit + 1), isEmpty);
    }
  });

  test('provisional samples break a run at either boundary or inside', () {
    final samples = [
      _reading(0, 110),
      _reading(5, 125),
      _reading(10, 140),
      _reading(15, 120),
    ];
    for (var i = 0; i < samples.length; i++) {
      final changed = [...samples];
      changed[i] = samples[i].copyWith(isDisplayProvisional: true);
      expect(_peaks(changed), isEmpty);
    }
  });

  test('a valid reading after an outage can start a new run', () {
    final samples = [
      _reading(0, 100),
      _reading(5, 130),
      _reading(60, 110),
      _reading(65, 125),
      _reading(70, 120),
    ];
    final peak = _peaks(samples).single;
    expect(peak.before.reading, same(samples[2]));
    expect(peak.highest.reading, same(samples[3]));
  });

  test('rejects all copies of a duplicate instant and resumes after it', () {
    final samples = [
      _reading(0, 110),
      _reading(5, 130),
      _reading(10, 120),
      _reading(15, 100),
      _reading(20, 150),
      _reading(25, 120),
    ];
    for (final sample in samples.take(3)) {
      for (final duplicate in [sample, sample.copyWith(valueMgdl: 160)]) {
        final peak = _peaks([...samples, duplicate]).single;
        expect(peak.highest.reading, same(samples[4]));
      }
    }
  });

  test('untimed, diagnostic and invalid readings cannot supply a peak', () {
    expect(_peaks([]), isEmpty);
    expect(
      _peaks([_reading(0, 0), _reading(5, 150), _reading(10, -1)]),
      isEmpty,
    );
    expect(
      _peaks([
        for (final (i, value) in [100.0, 140.0, 110.0].indexed)
          CgmReading(
            valueMgdl: value,
            source: CgmRecordSource.vendor,
            sensorMinute: i,
          ),
      ]),
      isEmpty,
    );
    expect(
      _peaks([
        _reading(0, 100),
        _reading(1, double.infinity),
        _reading(2, double.nan),
        _reading(3, 150, source: CgmRecordSource.raw),
        _reading(4, 150, source: CgmRecordSource.calibration),
        _reading(5, 120),
      ]),
      isEmpty,
    );
  });
}
