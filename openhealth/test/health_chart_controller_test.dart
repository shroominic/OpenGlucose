import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/health_chart.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:shared_preferences/shared_preferences.dart';

const HealthChartKind _sleep = HealthChartKind.sleep;
const HealthChartKind _workout = HealthChartKind.workout;
const _sleepKey = 'openHealth.appleHealthChart.v1.sleep';
const _workoutKey = 'openHealth.appleHealthChart.v1.workout';
final _now = DateTime.utc(2026, 11, 1, 17);

HealthChartSample _past(int fromMinutesAgo, int toMinutesAgo) =>
    HealthChartSample(
      start: _now.subtract(Duration(minutes: fromMinutesAgo)),
      end: _now.subtract(Duration(minutes: toMinutesAgo)),
    );

class _Reader implements HealthChartReader {
  @override
  bool isSupported = true;

  @override
  DataSource source = DataSource.appleHealth;

  int settingsCalls = 0;
  Exception? settingsError;

  @override
  Future<bool> openSettings() async {
    settingsCalls++;
    final error = settingsError;
    if (error != null) throw error;
    return true;
  }

  final requests = <HealthChartKind>[];
  final scopes = <Set<HealthChartKind>>[];
  final cancelled = <HealthChartKind>[];
  @override
  Future<void> cancel(HealthChartKind kind) async => cancelled.add(kind);
  final reads = <HealthChartKind>[];
  final windows = <(DateTime, DateTime)>[];
  final samples = <HealthChartKind, List<HealthChartSample>>{};
  final pending = <HealthChartKind, Completer<List<HealthChartSample>>>{};
  final errors = <HealthChartKind, Exception>{};

  Completer<bool>? requesting;

  @override
  Future<bool> authorize(Set<HealthChartKind> kinds) async {
    scopes.add(kinds);
    requests.addAll(kinds);
    return requesting?.future ?? Future.value(true);
  }

  @override
  Future<List<HealthChartSample>> read(
    HealthChartKind kind, {
    required DateTime start,
    required DateTime end,
  }) async {
    reads.add(kind);
    windows.add((start, end));
    final error = errors[kind];
    if (error != null) throw error;
    final delayed = pending.remove(kind);
    if (delayed != null) return delayed.future;
    return samples[kind] ?? const [];
  }
}

class _FailingPreferences extends Fake implements SharedPreferences {
  bool saved = false;
  bool fail = true;

  @override
  Object? get(String key) => null;

  @override
  Future<bool> setBool(String key, bool value) async {
    saved = value;
    return !fail;
  }

  @override
  Future<bool> remove(String key) async {
    saved = false;
    throw StateError('Write unavailable.');
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late _Reader reader;
  late SharedPreferences preferences;

  setUp(() async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    reader = _Reader();
  });

  HealthChartController create({
    bool readsAllowed = true,
    SharedPreferences? store,
  }) => HealthChartController(
    preferences: store ?? preferences,
    readsAllowed: readsAllowed,
    reader: reader,
    clock: () => _now,
  )..initialize();

  test(
    'off by default, even with glucose export on and malformed flags',
    () async {
      await preferences.setBool('openHealth.healthExport.enabled', true);
      await preferences.setString(_workoutKey, 'true');
      final chart = create();
      addTearDown(chart.dispose);
      await chart.refresh();
      expect(chart.enabled(_sleep), isFalse);
      expect(chart.enabled(_workout), isFalse);
      expect(reader.requests, isEmpty);
      expect(reader.reads, isEmpty);
      expect(chart.events, isEmpty);
    },
  );

  test(
    'unsupported platforms and simulated data never request or read',
    () async {
      await preferences.setBool(_sleepKey, true);
      for (final demo in [true, false]) {
        reader.isSupported = demo;
        final chart = create(readsAllowed: !demo);
        await chart.setEnabled(_workout, enabled: true);
        await chart.refresh();
        expect(chart.events, isEmpty);
        expect(chart.busy, isFalse);
        chart.dispose();
      }
      expect(reader.requests, isEmpty);
      expect(reader.reads, isEmpty);
    },
  );

  test('one opt-in reads only that type, using a rolling UTC window', () async {
    final chart = create();
    addTearDown(chart.dispose);
    reader.samples[_sleep] = [_past(1500, 1200)];
    await chart.setEnabled(_sleep, enabled: true);
    expect(reader.requests, [_sleep]);
    expect(reader.reads, [_sleep]);
    expect(reader.windows.single, (
      _now.subtract(const Duration(hours: 24)),
      _now,
    ));
    expect(chart.events.single.timestamp, _past(1500, 1200).start);
    expect(chart.status(_sleep), HealthChartStatus.ready);
    expect(chart.lastSyncedAt(_sleep), _now);
    expect(chart.status(_workout), HealthChartStatus.off);
    expect(chart.busy, isFalse);
    expect(preferences.getKeys(), {_sleepKey});
    expect(preferences.getBool(_sleepKey), isTrue);

    final nextLaunch = create();
    addTearDown(nextLaunch.dispose);
    await nextLaunch.refresh();
    expect(reader.requests, [_sleep]);
    expect(reader.reads, [_sleep, _sleep]);
    expect(nextLaunch.events, hasLength(1));
  });

  test(
    'merge overlapping and adjacent sleep stages but preserve time awake',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      reader.samples[_sleep] = [
        _past(180, 160),
        _past(420, 300),
        _past(500, 480),
        _past(480, 400),
        _past(400, 340),
        _past(180, 160),
      ];
      await chart.setEnabled(_sleep, enabled: true);
      final events = chart.events;
      expect(events, hasLength(2));
      expect(events.every(isHealthChartEvent), isTrue);
      expect(events.map(JournalKind.of), everyElement(JournalKind.sleep));
      expect(events.first.timestamp, _past(500, 300).start);
      expect(journalEventEnd(events.first), _past(500, 300).end);
      expect(events.first.sleepDuration, const Duration(minutes: 200));
      expect(events.first.sleepGaps, Duration.zero);
      expect(events.first.sleepIntervals, [_past(500, 300)]);
      expect(events.last.timestamp, _past(180, 160).start);
      expect(journalEventEnd(events.last), _past(180, 160).end);
      expect(events.last.sleepDuration, const Duration(minutes: 20));
      expect(events.map((e) => e.id).toSet(), hasLength(2));
      expect(events.first.id, matches(RegExp(r'^[a-f0-9]{32}$')));
      await chart.refresh();
      expect(chart.events, events);
      expect(chart.events.clear, throwsUnsupportedError);
    },
  );

  for (final provider in [DataSource.appleHealth, DataSource.healthConnect]) {
    test(
      'group fragmented sleep and keep a later nap separate on ${provider.name}',
      () async {
        reader.source = provider;
        final chart = create();
        addTearDown(chart.dispose);
        // These cross UTC midnight. Short interruptions remain visible in
        // the elapsed-versus-recorded duration, even with overlapping stages.
        final stages = [
          _past(1180, 1120),
          _past(1125, 1090),
          _past(1085, 1020),
          _past(1085, 1020),
          _past(1040, 1030),
          _past(990, 840),
          _past(809, 775),
        ];
        reader.samples[_sleep] = stages.reversed.toList();
        await chart.setEnabled(_sleep, enabled: true);

        expect(chart.events, hasLength(2));
        final night = chart.events.first;
        final nap = chart.events.last;
        expect(night.timestamp, stages.first.start);
        expect(night.end, stages[5].end);
        expect(night.sleepDuration, const Duration(minutes: 305));
        expect(nap.sleepDuration, const Duration(minutes: 34));
        expect(night.sleepGaps, const Duration(minutes: 35));
        expect(nap.sleepGaps, Duration.zero);
        expect(night.source, provider);
        expect(night.samples, isEmpty);
        expect(night.sleepIntervals, [
          _past(1180, 1090),
          _past(1085, 1020),
          _past(990, 840),
        ]);
        expect(nap.sleepIntervals, [_past(809, 775)]);
        expect(night.sleepIntervals.clear, throwsUnsupportedError);

        reader.samples[_sleep] = stages;
        await chart.refresh();
        expect(chart.events.first, same(night));
        // Correcting a break changes only the duration, not the endpoints.
        reader.samples[_sleep] = [...stages, _past(1090, 1085)];
        await chart.refresh();
        expect(chart.eventById(night.id), isNull);
        expect(chart.events.first.sleepDuration, const Duration(minutes: 310));
        expect(chart.events.first.sleepGaps, const Duration(minutes: 30));
        expect(chart.events.first.sleepIntervals, [
          _past(1180, 1020),
          _past(990, 840),
        ]);
        expect(chart.events.last, same(nap));
        // An equal-duration correction must still retire the exported intervals.
        final corrected = chart.events.first;
        reader.samples[_sleep] = [...stages, _past(1020, 1015)];
        await chart.refresh();
        expect(chart.eventById(corrected.id), isNull);
        expect(chart.events.first.sleepDuration, corrected.sleepDuration);
        expect(chart.events.first.sleepIntervals, [
          _past(1180, 1090),
          _past(1085, 1015),
          _past(990, 840),
        ]);
      },
    );
  }

  test(
    'workout duplicates collapse, distinct overlapping workouts do not',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      reader.samples[_workout] = [
        _past(40, 20),
        _past(60, 40),
        _past(50, 30),
        _past(40, 20),
        _past(10, 0),
      ];
      await chart.setEnabled(_workout, enabled: true);
      final events = chart.events;
      expect(events, hasLength(4));
      expect(events.map(JournalKind.of), everyElement(JournalKind.exercise));
      expect(events.map((e) => e.source), everyElement(DataSource.appleHealth));
      expect(events.map(journalEventEnd), [
        for (final minutes in [40, 30, 20, 0])
          _now.subtract(Duration(minutes: minutes)),
      ]);
      expect(
        isHealthChartEvent(
          JournalKind.exercise.create(start: _past(20, 0).start, end: _now),
        ),
        isFalse,
      );
    },
  );

  test(
    'denied or empty reads do not imply access and clear previous rows',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      await chart.setEnabled(_sleep, enabled: true);
      expect(chart.enabled(_sleep), isTrue);
      expect(chart.status(_sleep), HealthChartStatus.empty);
      reader.samples[_sleep] = [_past(300, 120)];
      await chart.refresh();
      expect(chart.events, hasLength(1));
      reader.samples.clear();
      await chart.refresh();
      expect(chart.events, isEmpty);
      expect(chart.status(_sleep), HealthChartStatus.empty);
      expect(chart.lastSyncedAt(_sleep), _now);
    },
  );

  test(
    'snapshot replacement, failure and revocation are per category',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      reader.samples[_sleep] = [_past(100, 10)];
      reader.samples[_workout] = [_past(200, 150)];
      await chart.setEnabled(_sleep, enabled: true);
      await chart.setEnabled(_workout, enabled: true);
      expect(chart.events, hasLength(2));
      reader.samples[_sleep] = [_past(300, 210)];
      reader.errors[_workout] = PlatformException(code: 'unavailable');
      await chart.refresh();
      expect(chart.lastSyncedAt(_workout), isNull);
      expect(chart.status(_workout), HealthChartStatus.unavailable);
      expect(chart.events.single.timestamp, _past(300, 210).start);
      reader.errors[_workout] = PlatformException(code: 'read_failed');
      await chart.refresh();
      expect(chart.status(_workout), HealthChartStatus.failed);
      reader.errors.clear();
      await chart.refresh();
      expect(chart.events, hasLength(2));
      final revoke = chart.setEnabled(_sleep, enabled: false);
      expect(JournalKind.of(chart.events.single), JournalKind.exercise);
      await revoke;
      expect(preferences.getBool(_sleepKey), isFalse);
      expect(preferences.getBool(_workoutKey), isTrue);
      reader.reads.clear();
      await chart.refresh();
      expect(reader.reads, [_workout]);
    },
  );

  test(
    'invalid batches fail closed even when a valid interval is present',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      await chart.setEnabled(_sleep, enabled: true);
      for (final bad in [
        _past(5, 5),
        _past(5, 10),
        _past(10, -1),
        _past(1500, 1440),
      ]) {
        reader.samples[_sleep] = [_past(180, 120), bad];
        await chart.refresh();
        expect(chart.events, isEmpty);
        expect(chart.status(_sleep), HealthChartStatus.failed);
      }
    },
  );

  test('a group shares a sheet and respects individual withdrawals', () async {
    final chart = create();
    addTearDown(chart.dispose);
    final response = reader.requesting = Completer<bool>();
    const group = {_sleep, _workout};
    final pending = chart.setSelection(group, enabled: true);
    expect(chart.status(_sleep), HealthChartStatus.authorizing);
    expect(chart.status(_workout), HealthChartStatus.authorizing);
    await chart.setSelection(group, enabled: true);
    expect(reader.scopes.single, group);
    expect(reader.reads, isEmpty);
    await chart.setEnabled(_sleep, enabled: false);
    response.complete(true);
    await pending;
    expect(reader.reads, [_workout]);
    expect(preferences.getBool(_workoutKey), isTrue);
    expect(preferences.getBool(_sleepKey), isFalse);
    expect(chart.busy, isFalse);
    await chart.setSelection(group, enabled: true);
    expect(reader.scopes.last, {_sleep});
    expect(reader.reads, [_workout, _sleep]);
    await chart.setSelection(group, enabled: false);
    expect(reader.scopes, hasLength(2));
    expect(preferences.getBool(_workoutKey), isFalse);
    expect(preferences.getBool(_sleepKey), isFalse);
  });

  test('an incomplete allow-all request preserves existing choices', () async {
    final chart = create();
    addTearDown(chart.dispose);
    await chart.setEnabled(_sleep, enabled: true);
    final all = HealthChartKind.values.toSet();
    reader.requesting = Completer<bool>()..complete(false);
    await chart.setSelection(all, enabled: true);
    expect(reader.scopes, [
      {_sleep},
      all.difference({_sleep}),
    ]);
    expect(reader.reads, [_sleep]);
    expect(preferences.getKeys(), {_sleepKey});
    expect(chart.enabled(_sleep), isTrue);
    expect(chart.status(_sleep), HealthChartStatus.empty);
    expect(chart.status(_workout), HealthChartStatus.failed);
    final next = reader.requesting = Completer<bool>();
    final pending = chart.setSelection(all, enabled: true);
    chart.setSampleMode(sample: true);
    chart.setSampleMode(sample: false);
    // Join the automatic foreground refresh of the previous selection.
    final resumed = chart.refresh();
    next.complete(true);
    await pending;
    await resumed;
    expect(preferences.getKeys(), {_sleepKey});
    expect(reader.reads, [_sleep, _sleep]);
    expect(reader.scopes, hasLength(3));
    expect(chart.busy, isFalse);
  });

  test(
    'allow all only stores per-type choices, with no prompt on startup',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      final all = HealthChartKind.values.toSet();
      await chart.setSelection(all, enabled: true);
      expect(reader.scopes.single, all);
      expect(reader.reads, unorderedEquals(all));
      expect(preferences.getKeys(), {
        for (final kind in all) 'openHealth.appleHealthChart.v1.${kind.name}',
      });
      reader.reads.clear();
      final restored = create();
      addTearDown(restored.dispose);
      await restored.refresh();
      expect(reader.scopes, hasLength(1));
      expect(reader.reads, unorderedEquals(all));
      await restored.setSelection(all, enabled: false);
      expect(restored.events, isEmpty);
      expect(all.any(restored.enabled), isFalse);
      expect(reader.scopes, hasLength(1));
    },
  );

  test('a late permission response cannot undo an opt-out', () async {
    final chart = create();
    addTearDown(chart.dispose);
    final permission = reader.requesting = Completer<bool>();
    final request = chart.setEnabled(_sleep, enabled: true);
    await chart.setEnabled(_sleep, enabled: false);
    expect(reader.cancelled, [_sleep]);
    permission.complete(true);
    await request;
    expect(chart.enabled(_sleep), isFalse);
    expect(preferences.getBool(_sleepKey), isFalse);
    expect(chart.status(_sleep), HealthChartStatus.off);
    expect(reader.reads, isEmpty);
    expect(chart.busy, isFalse);
  });

  test('unfinished permission request is not an opt-in', () async {
    final chart = create();
    addTearDown(chart.dispose);
    reader.requesting = Completer<bool>()..complete(false);
    await chart.setEnabled(_sleep, enabled: true);
    expect(chart.enabled(_sleep), isFalse);
    expect(chart.status(_sleep), HealthChartStatus.failed);
    expect(reader.reads, isEmpty);
    expect(preferences.getKeys(), isEmpty);
  });

  testWidgets(
    'stalled consent unlocks controls and a late grant cannot enable a retry',
    (
      tester,
    ) async {
      for (final source in [DataSource.appleHealth, DataSource.healthConnect]) {
        reader = _Reader()..source = source;
        final chart = create();
        try {
          final pending = reader.requesting = Completer<bool>();
          final attempt = chart.setEnabled(_sleep, enabled: true);
          expect(chart.status(_sleep), HealthChartStatus.authorizing);
          expect(chart.busy, isTrue);
          await tester.pump(const Duration(seconds: 95));
          await attempt;
          expect(chart.busy, isFalse);
          expect(chart.status(_sleep), HealthChartStatus.authorizationTimeout);
          expect(reader.cancelled, [_sleep]);
          expect(chart.enabled(_sleep), isFalse);
          final next = reader.requesting = Completer<bool>();
          final retry = chart.setEnabled(_sleep, enabled: true);
          pending.complete(true);
          await tester.pump();
          expect(chart.status(_sleep), HealthChartStatus.authorizing);
          expect(chart.enabled(_sleep), isFalse);
          expect(preferences.getKeys(), isEmpty);
          expect(reader.reads, isEmpty);
          next.complete(true);
          await retry;
          expect(reader.requests, [_sleep, _sleep]);
          expect(reader.reads, [_sleep]);
          expect(chart.busy, isFalse);
          expect(chart.enabled(_sleep), isTrue);
        } finally {
          chart.dispose();
          await preferences.clear();
        }
      }
    },
  );

  test(
    'sample preview invalidates consent even after returning to live data',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      final pending = reader.requesting = Completer<bool>();
      final attempt = chart.setEnabled(_sleep, enabled: true);
      chart.setSampleMode(sample: true);
      expect(reader.cancelled, [_sleep]);
      chart.setSampleMode(sample: false);
      pending.complete(true);
      await attempt;
      expect(chart.status(_sleep), HealthChartStatus.off);
      expect(chart.busy, isFalse);
      expect(chart.enabled(_sleep), isFalse);
      expect(reader.reads, isEmpty);
      expect(preferences.getKeys(), isEmpty);
    },
  );

  test('a permission reply after disposal cannot save or read', () async {
    final chart = create();
    final pending = reader.requesting = Completer<bool>();
    final attempt = chart.setEnabled(_sleep, enabled: true);
    chart.dispose();
    expect(reader.cancelled, [_sleep]);
    pending.complete(true);
    await attempt;
    expect(reader.reads, isEmpty);
    expect(preferences.getKeys(), isEmpty);
  });

  test('Android reads only Android flags and handles revoked access', () async {
    const androidKey = 'openHealth.healthConnectChart.v1.workout';
    await preferences.setBool(_sleepKey, true);
    await preferences.setBool(androidKey, true);
    reader.source = DataSource.healthConnect;
    reader.samples[_workout] = [_past(30, 15)];
    final chart = create();
    addTearDown(chart.dispose);
    await chart.refresh();
    expect(chart.source, DataSource.healthConnect);
    expect(chart.enabled(_sleep), isFalse);
    expect(reader.reads, [_workout]);
    expect(reader.requests, isEmpty);
    final event = chart.events.single;
    expect(event.source, DataSource.healthConnect);
    expect(chart.eventById(event.id), same(event));

    reader.errors[_workout] = PlatformException(code: 'denied');
    await chart.refresh();
    expect(chart.events, isEmpty);
    expect(chart.eventById(event.id), isNull);
    expect(chart.status(_workout), HealthChartStatus.denied);
    expect(chart.lastSyncedAt(_workout), isNull);
    expect(await chart.openSettings(), isTrue);
    reader.errors.clear();
    await chart.refresh();
    expect(chart.status(_workout), HealthChartStatus.ready);
    expect(chart.events.single.id, isNot(event.id));
    expect(reader.requests, isEmpty);
    await chart.setEnabled(_workout, enabled: false);
    expect(preferences.getBool(androidKey), isFalse);
    expect(preferences.getBool(_sleepKey), isTrue);
    expect(preferences.getKeys(), {_sleepKey, androidKey});
  });

  test('Android denial does not save a flag or start a read', () async {
    reader.source = DataSource.healthConnect;
    reader.requesting = Completer<bool>()..complete(false);
    final chart = create();
    addTearDown(chart.dispose);
    await chart.setEnabled(_sleep, enabled: true);
    expect(chart.status(_sleep), HealthChartStatus.denied);
    expect(chart.enabled(_sleep), isFalse);
    expect(reader.reads, isEmpty);
    expect(preferences.getKeys(), isEmpty);
    reader.settingsError = PlatformException(code: 'unavailable');
    expect(await chart.openSettings(), isFalse);
    chart.setSampleMode(sample: true);
    expect(await chart.openSettings(), isFalse);
    expect(reader.settingsCalls, 1);
  });

  test('iOS does not infer denial or open Android settings', () async {
    final chart = create();
    addTearDown(chart.dispose);
    reader.errors[_sleep] = PlatformException(code: 'denied');
    await chart.setEnabled(_sleep, enabled: true);
    expect(chart.status(_sleep), HealthChartStatus.failed);
    expect(await chart.openSettings(), isFalse);
    expect(reader.settingsCalls, 0);
  });

  test(
    'nutrition keeps each amount, food and time without aggregation',
    () async {
      const kind = HealthChartKind.nutrition;
      HealthChartSample nutrient(String metric, double value, String? food) =>
          HealthChartSample(
            start: _now,
            end: _now,
            food: food,
            metric: metric,
            value: value,
          );
      final chart = create();
      addTearDown(chart.dispose);
      final meal = [
        nutrient('protein', 8, 'A'),
        nutrient('carbs', 12, 'A'),
        nutrient('carbs', 12, 'A'),
        nutrient('carbs', 14.5, 'A'),
        nutrient('carbs', 10, 'B'),
        nutrient('calories', 20, null),
      ];
      reader.samples[kind] = meal;
      await chart.setEnabled(kind, enabled: true);
      final events = chart.events;
      expect(events.map((e) => e.food), [null, 'A', 'B']);
      expect(events.map((e) => e.type), everyElement(HealthEventType.meal));
      final first = events[1];
      expect(first.samples.map((s) => s.value), [12, 12, 14.5, 8]);
      expect(first.samples.clear, throwsUnsupportedError);
      expect(journalEventEnd(first), isNull);
      expect(chart.eventById(first.id), same(first));
      expect(preferences.getKeys(), {
        'openHealth.appleHealthChart.v1.nutrition',
      });

      reader.samples[kind] = meal.reversed.toList();
      await chart.refresh();
      expect(chart.events, same(events));
      expect(chart.eventById(first.id), same(first));
      reader.samples[kind] = [
        nutrient('protein', 9, 'A'),
        ...meal.sublist(1, 5),
      ];
      await chart.refresh();
      expect(chart.events, hasLength(2));
      expect(chart.events.first.id, isNot(first.id));
      expect(chart.eventById(first.id), isNull);
      expect(chart.eventById(events.first.id), isNull);
      expect(chart.eventById(events.last.id), same(events.last));
      final updated = chart.events.first.id;
      chart.setSampleMode(sample: true);
      expect(chart.eventById(updated), isNull);
    },
  );

  test(
    'hourly amounts and mindful periods keep their original windows',
    () async {
      const steps = HealthChartKind.steps;
      const mindful = HealthChartKind.mindful;
      final window = _past(1500, 1410);
      final chart = create();
      addTearDown(chart.dispose);
      reader.samples[steps] = [
        HealthChartSample(
          start: window.start,
          end: window.end,
          metric: steps.name,
          value: 45,
        ),
      ];
      reader.samples[mindful] = [_past(20, 10), _past(10, 0)];
      await chart.setEnabled(steps, enabled: true);
      await chart.setEnabled(mindful, enabled: true);
      expect(reader.reads, [steps, mindful]);
      expect(chart.events.map((e) => e.kind), [steps, mindful, mindful]);
      final hourly = chart.events.first;
      expect(hourly.timestamp, window.start);
      expect(journalEventEnd(hourly), window.end);
      expect(hourly.samples.single.value, 45);
      expect(chart.events.last.samples, isEmpty);
      expect(journalEventEnd(chart.events.last), _now);
      reader.samples[mindful] = [_past(5, 5)];
      await chart.refresh();
      expect(chart.status(mindful), HealthChartStatus.failed);
      expect(chart.events.single, same(hourly));
    },
  );

  test('invalid quantities retire a previously displayed snapshot', () async {
    const oxygen = HealthChartKind.oxygenSaturation;
    final chart = create();
    addTearDown(chart.dispose);
    HealthChartSample sample(double value) => HealthChartSample(
      start: _now,
      end: _now,
      metric: oxygen.name,
      value: value,
    );
    reader.samples[oxygen] = [sample(99)];
    await chart.setEnabled(oxygen, enabled: true);
    final id = chart.events.single.id;
    for (final value in [100.01, -1.0, double.nan, double.infinity]) {
      reader.samples[oxygen] = [sample(99), sample(value)];
      await chart.refresh();
      expect(chart.eventById(id), isNull);
      expect(chart.events, isEmpty);
      expect(chart.status(oxygen), HealthChartStatus.failed);
    }
  });

  test(
    'failed preferences cannot start a read or prevent opt-out in memory',
    () async {
      final store = _FailingPreferences();
      final chart = create(store: store);
      addTearDown(chart.dispose);
      await chart.setEnabled(_sleep, enabled: true);
      expect(chart.enabled(_sleep), isFalse);
      expect(chart.status(_sleep), HealthChartStatus.saveFailed);
      expect(reader.reads, isEmpty);
      expect(store.saved, isFalse);

      store.fail = false;
      reader.samples[_sleep] = [_past(180, 100)];
      await chart.setEnabled(_sleep, enabled: true);
      expect(chart.events, hasLength(1));
      store.fail = true;
      await chart.setEnabled(_sleep, enabled: false);
      expect(chart.status(_sleep), HealthChartStatus.saveFailed);
      await chart.refresh();
      expect(chart.enabled(_sleep), isFalse);
      expect(chart.events, isEmpty);
      expect(reader.reads, [_sleep]);
    },
  );

  test(
    'late reads after revocation and disposal cannot repopulate events',
    () async {
      final chart = create();
      final delayed = reader.pending[_sleep] = Completer();
      final initial = chart.setEnabled(_sleep, enabled: true);
      await Future<void>.delayed(Duration.zero);
      expect(reader.reads, [_sleep]);
      await chart.setEnabled(_sleep, enabled: false);
      expect(reader.cancelled, [_sleep]);
      delayed.complete([_past(300, 190)]);
      await initial;
      expect(chart.events, isEmpty);
      expect(chart.lastSyncedAt(_sleep), isNull);
      final second = reader.pending[_sleep] = Completer();
      final enable = chart.setEnabled(_sleep, enabled: true);
      await Future<void>.delayed(Duration.zero);
      chart.dispose();
      expect(reader.cancelled, [_sleep, _sleep]);
      second.complete([_past(300, 190)]);
      await enable;
      expect(chart.events, isEmpty);
    },
  );

  testWidgets('a timeout stops the native query and ignores late records', (
    tester,
  ) async {
    final chart = create();
    try {
      final delayed = reader.pending[_sleep] = Completer();
      final enabling = chart.setEnabled(_sleep, enabled: true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await enabling;
      expect(reader.cancelled, [_sleep]);
      expect(chart.status(_sleep), HealthChartStatus.failed);
      delayed.complete([_past(150, 90)]);
      await tester.pump();
      expect(chart.events, isEmpty);
    } finally {
      chart.dispose();
    }
  });

  test(
    'HealthKit sheet can suspend the app without a background read',
    () async {
      final chart = create();
      addTearDown(chart.dispose);
      final response = reader.requesting = Completer<bool>();
      final on = chart.setEnabled(_sleep, enabled: true);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(reader.cancelled, isEmpty);
      response.complete(true);
      await on;
      expect(reader.reads, isEmpty);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await chart.refresh();
      expect(reader.reads, [_sleep]);
      expect(reader.requests, [_sleep]);
    },
  );

  testWidgets(
    'periodic updates pause in sample and background, resume replaces late reads',
    (tester) async {
      final chart = create();
      try {
        reader.samples[_sleep] = [_past(250, 150)];
        await chart.setEnabled(_sleep, enabled: true);
        expect(reader.reads, [_sleep]);
        final stale = reader.pending[_sleep] = Completer();
        await tester.pump(const Duration(minutes: 5));
        expect(reader.reads, [_sleep, _sleep]);
        expect(chart.busy, isTrue);
        final joined = chart.refresh();
        await tester.pump();
        expect(reader.reads, hasLength(2));
        chart.setSampleMode(sample: true);
        expect(reader.cancelled, [_sleep]);
        expect(chart.events, isEmpty);
        expect(chart.lastSyncedAt(_sleep), isNull);
        expect(chart.busy, isFalse);
        reader.samples[_sleep] = [_past(100, 80)];
        chart.setSampleMode(sample: false);
        await tester.pump();
        expect(chart.events.single.timestamp, _past(100, 80).start);
        stale.complete([_past(250, 150)]);
        await joined;
        expect(chart.events.single.timestamp, _past(100, 80).start);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        expect(chart.events, isEmpty);
        await tester.pump(const Duration(minutes: 6));
        expect(reader.reads, hasLength(3));
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        expect(reader.reads, hasLength(4));
        chart.setSampleMode(sample: true);
        await tester.pump(const Duration(minutes: 6));
        await chart.refresh();
        await chart.setEnabled(_workout, enabled: true);
        expect(reader.requests, [_sleep]);
        expect(reader.reads, hasLength(4));
      } finally {
        chart.dispose();
      }
    },
  );
}
