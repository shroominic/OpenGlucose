import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/health_chart_reader.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:openglucose/src/sensor_activity_export.dart';
import 'package:openglucose/src/sensor_archive.dart';
import 'package:openglucose/src/sensor_archive_export.dart';

const _private = '=SYNTHETIC_PRIVATE("secret",1)';

DateTime _at(int minute) => DateTime.utc(2026, 1, 1, 8, minute);

CgmReading _reading(int minute) => CgmReading(
  recordedAt: _at(minute),
  valueMgdl: 90,
  source: CgmRecordSource.raw,
  rawValue: 123,
);

SensorExportSnapshot _active() => SensorExportSnapshot.active(
  readings: [
    _reading(60),
    const CgmReading(valueMgdl: 92, source: CgmRecordSource.vendor),
    _reading(0),
    _reading(30),
  ],
  startedAt: _at(-30),
);

SensorExportSnapshot _archived(List<CgmReading> readings) =>
    SensorExportSnapshot.archived(
      session: ArchivedSensorSession(
        id: _private,
        historyKey: _private,
        storageKey: _private,
        driverId: _private,
        deviceId: _private,
        displayName: _private,
        serial: _private,
        reason: SensorArchiveReason.expired,
        readingCount: 5,
        startedAt: _at(10),
        endedAt: _at(50),
        lastReadingAt: _at(45),
      ),
      readings: readings,
    );

HealthChartEvent _import(
  HealthChartKind kind, {
  int start = 10,
  int end = 10,
  DataSource source = DataSource.appleHealth,
  List<HealthChartSample> samples = const [],
  List<HealthChartSample> sleepIntervals = const [],
}) => HealthChartEvent(
  id: _private,
  timestamp: _at(start),
  end: _at(end),
  type: HealthEventType.custom,
  source: source,
  kind: kind,
  samples: samples,
  sleepIntervals: sleepIntervals,
  tags: const [_private],
  food: _private,
);

List<List<String>> _csv(SensorExportSnapshot data) {
  final text = utf8.decode(data.encode(ArchivedSensorExportFormat.csv));
  expect(text, isNot(contains('SYNTHETIC_PRIVATE')));
  expect(text, endsWith('\r\n'));
  return text.trimRight().split('\r\n').map((row) => row.split(',')).toList();
}

void main() {
  test('opt-in CSV preserves raw readings and interleaves activity rows', () {
    final raw = _active();
    final journal = [
      JournalKind.note.create(start: _at(60), text: ' +SYNTHETIC_PRIVATE'),
      JournalKind.meal
          .create(start: _at(30), id: _private)
          .copyWith(
            payload: const MealPayload(
              caloriesKcal: 310,
              carbsGrams: 45.5,
              proteinGrams: 9,
              fatGrams: 0,
              description: _private,
            ),
            tags: const [_private],
          ),
      JournalKind.exercise.create(start: _at(20), end: _at(40)),
      JournalKind.sleep.create(start: _at(-15), end: _at(5)),
      JournalKind.mood.create(start: _at(60), text: '@SYNTHETIC_PRIVATE'),
      JournalKind.coffee.create(start: _at(65)),
    ];
    final enriched = raw.withActivities(
      sensorActivities(journal: journal, chart: const []),
    );
    journal.clear();
    expect(enriched.activities.clear, throwsUnsupportedError);
    expect(enriched.activities, hasLength(5));
    expect(raw.activities, isEmpty);
    final rows = _csv(enriched);
    final plain = _csv(raw);
    expect(rows.first, [
      ...activeSensorCsvColumns,
      ...sensorActivityCsvColumns,
    ]);
    expect(rows.every((r) => r.length == rows.first.length), isTrue);
    expect(rows.skip(1).map((row) => row[14]), [
      'sleep',
      '',
      'exercise',
      'meal',
      '',
      'note',
      'mood',
      '',
      '',
    ]);
    expect(rows[1].skip(13), [
      'activity',
      'sleep',
      'journal',
      _at(0).toIso8601String(),
      _at(5).toIso8601String(),
      '',
      '',
      '',
      '',
    ]);
    expect(rows[4].skip(13), [
      'activity',
      'meal',
      'journal',
      _at(30).toIso8601String(),
      '',
      '310',
      '45.5',
      '9',
      '0',
    ]);
    final readings = rows.where((row) => row[13] == 'reading');
    expect(readings.map((r) => r.take(13)), plain.skip(1));
    expect(readings.expand((r) => r.skip(14)), everyElement(isEmpty));
    for (final activity in rows.where((row) => row[13] == 'activity')) {
      expect(activity.take(5), plain[1].take(5));
      expect(activity.skip(5).take(8), everyElement(isEmpty));
    }
    for (final format in [
      ArchivedSensorExportFormat.txt,
      ArchivedSensorExportFormat.xlsx,
    ]) {
      expect(enriched.encode(format), raw.encode(format));
    }
  });

  test('archive uses the intersection of session and reading windows', () {
    final events = sensorActivities(
      journal: [
        for (final minute in [0, 9, 10, 50, 51, 60])
          JournalKind.coffee.create(start: _at(minute)),
        JournalKind.sleep.create(start: _at(5), end: _at(10)),
        JournalKind.exercise.create(start: _at(50), end: _at(51)),
        JournalKind.sleep.create(start: _at(-5), end: _at(75)),
      ],
      chart: const [],
    );
    final data = _archived([_reading(0), _reading(60)]).withActivities(events);
    final csv = _csv(data);
    expect(csv.first, [
      ...archivedSensorCsvColumns,
      ...sensorActivityCsvColumns,
    ]);
    expect(csv.skip(1).map((r) => r[4]), everyElement('5'));
    expect(data.activities.map((a) => (a.start, a.end)), [
      (_at(10), null),
      (_at(50), null),
      (_at(10), _at(50)),
    ]);
    final tighter = _archived([
      _reading(15),
      _reading(40),
    ]).withActivities(events);
    expect(tighter.activities.single.start, _at(15));
    expect(tighter.activities.single.end, _at(40));
  });

  test('no timestamped readings means no activities or schema change', () {
    for (final data in [
      _archived([]),
      _archived(const [CgmReading(valueMgdl: 94, source: CgmRecordSource.raw)]),
      _archived([_reading(55), _reading(60)]),
    ]) {
      final result = data.withActivities(
        sensorActivities(
          journal: [JournalKind.meal.create(start: _at(30))],
          chart: const [],
        ),
      );
      expect(result.activities, isEmpty);
      expect(_csv(result), _csv(data));
    }
  });

  test('only supported journal categories and sources produce markers', () {
    final exercise = JournalKind.exercise.create(start: _at(5), end: _at(8));
    final journal = [
      for (final tag in ['walk', 'meditate', 'squats'])
        exercise.copyWith(tags: ['experiment.activity.$tag', _private]),
      exercise.copyWith(source: DataSource.healthConnect),
      for (final type in [
        HealthEventType.insulin,
        HealthEventType.medication,
        HealthEventType.custom,
      ])
        HealthEvent(id: _private, timestamp: _at(5), type: type),
      JournalKind.meal
          .create(start: _at(15))
          .copyWith(
            payload: const MealPayload(
              caloriesKcal: double.nan,
              carbsGrams: -4,
              proteinGrams: double.infinity,
              description: _private,
            ),
          ),
    ];
    final rows = _csv(
      _active().withActivities(
        sensorActivities(journal: journal, chart: const []),
      ),
    );
    final markers = rows.where((r) => r[13] == 'activity');
    expect(markers.map((r) => r[14]), [
      'walk',
      'mindfulness',
      'squats',
      'meal',
    ]);
    expect(markers.expand((r) => r.skip(18)), everyElement(isEmpty));
  });

  test(
    'imports keep approved activity categories and unambiguous meal values',
    () {
      final chart = [
        _import(
          HealthChartKind.nutrition,
          source: DataSource.healthConnect,
          samples: [
            for (final (metric, value) in [
              ('calories', 250.0),
              ('carbs', 12.5),
              ('protein', 9.0),
              ('protein', 9.0),
              ('sugar', 42.0),
              (_private, 42.0),
            ])
              HealthChartSample(
                start: _at(10),
                end: _at(10),
                metric: metric,
                value: value,
                food: _private,
              ),
            HealthChartSample(
              start: _at(-20),
              end: _at(-20),
              metric: 'fat',
              value: 42,
            ),
          ],
        ),
        _import(HealthChartKind.workout, end: 80),
        _import(HealthChartKind.mindful, end: 25),
        _import(HealthChartKind.caffeine),
        _import(HealthChartKind.water),
        _import(HealthChartKind.heartRate),
        _import(HealthChartKind.steps),
        _import(HealthChartKind.water, source: DataSource.manual),
        _import(HealthChartKind.workout, end: 5),
      ];
      final data = _active().withActivities(
        sensorActivities(
          journal: const [],
          chart: chart,
          lastSyncedAt: (_) => _at(100),
        ),
      );
      final rows = _csv(data).where((r) => r[13] == 'activity');
      expect(rows.map((r) => r[14]), [
        'meal',
        'exercise',
        'mindfulness',
        'caffeine',
        'water',
      ]);
      expect(rows.first[15], 'health_connect');
      expect(rows.first.skip(18), ['250', '12.5', '', '']);
      expect(rows.elementAt(1)[15], 'apple_health');
      expect(rows.elementAt(1)[17], _at(60).toIso8601String());
      expect(rows.skip(1).expand((r) => r.skip(18)), everyElement(isEmpty));
    },
  );

  test('partial meal intervals do not attribute whole-meal totals', () {
    final data = _active().withActivities(
      sensorActivities(
        journal: const [],
        lastSyncedAt: (_) => _at(100),
        chart: [
          _import(
            HealthChartKind.nutrition,
            start: -10,
            end: 5,
            samples: [
              HealthChartSample(
                start: _at(-10),
                end: _at(5),
                metric: 'calories',
                value: 300,
              ),
            ],
          ),
        ],
      ),
    );
    final row = _csv(data).singleWhere((r) => r[14] == 'meal');
    expect(row.sublist(16, 18), [
      _at(0).toIso8601String(),
      _at(5).toIso8601String(),
    ]);
    expect(row.skip(18), everyElement(isEmpty));
  });

  test(
    'sleep intervals stay separate across gaps and clamp to the preview',
    () {
      final data = _active().withActivities(
        sensorActivities(
          journal: const [],
          lastSyncedAt: (_) => _at(100),
          chart: [
            _import(
              HealthChartKind.sleep,
              start: -10,
              end: 90,
              sleepIntervals: [
                HealthChartSample(start: _at(-10), end: _at(15)),
                HealthChartSample(start: _at(25), end: _at(90)),
              ],
            ),
          ],
        ),
      );
      final rows = _csv(data).where((r) => r[14] == 'sleep');
      expect(rows.map((r) => r.sublist(16, 18)), [
        [_at(0).toIso8601String(), _at(15).toIso8601String()],
        [_at(25).toIso8601String(), _at(60).toIso8601String()],
      ]);
    },
  );

  test('imported intervals cannot escape the per-category query window', () {
    final chart = [
      _import(
        HealthChartKind.sleep,
        start: -20,
        end: 40,
        sleepIntervals: [
          HealthChartSample(start: _at(-20), end: _at(40)),
        ],
      ),
      _import(
        HealthChartKind.nutrition,
        start: 10,
        end: 40,
        samples: [
          HealthChartSample(
            start: _at(10),
            end: _at(40),
            metric: 'calories',
            value: 320,
          ),
        ],
      ),
      _import(HealthChartKind.workout, start: 0, end: 10),
      _import(HealthChartKind.water, start: 40, end: 40),
    ];
    final activities = sensorActivities(
      journal: [JournalKind.coffee.create(start: _at(5))],
      chart: chart,
      lastSyncedAt: (kind) => switch (kind) {
        HealthChartKind.water => null,
        HealthChartKind.sleep => _at(1440 + 25),
        _ => _at(1440 + 20),
      },
    );
    final result = _active().withActivities(activities).activities;
    expect(result.map((a) => a.start), [_at(5), _at(25), _at(20)]);
    expect(result.last.kcal, isNull);
    expect(sensorActivities(journal: const [], chart: chart), isEmpty);
  });
}
