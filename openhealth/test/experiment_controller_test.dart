import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/experiments/experiment_controller.dart';
import 'package:openglucose/src/experiments/experiment_reminder.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/persistence/sqflite_health_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Local calendar days are deliberate. The stored instants are always UTC.
DateTime _day(int day) => DateTime(2026, 1, day, 12).toUtc();
HealthEvent _meal(String id, DateTime at, [String name = 'Rice bowl']) =>
    JournalKind.meal
        .create(id: id, start: at)
        .copyWith(
          payload: MealPayload(description: name),
        );

Future<ExperimentController> _load(JournalController journal) async {
  final controller = ExperimentController(journal);
  addTearDown(controller.dispose);
  await controller.load();
  return controller;
}

Future<ExperimentController> _sample() {
  final journal = JournalController.sample(now: _day(5));
  addTearDown(journal.dispose);
  return _load(journal);
}

class _Reminder extends Fake implements ExperimentReminder {
  final times = <DateTime>[];
  bool accepted = true;
  int cancellations = 0;
  @override
  bool get supported => true;
  @override
  Future<bool> schedule({required DateTime at, required String body}) async {
    times.add(at);
    return accepted;
  }

  @override
  Future<void> cancel() async {
    cancellations++;
  }
}

void main() {
  final baseline = _meal('a', _day(1));
  final variation = _meal('b', _day(2));
  const minute = Duration(minutes: 1);

  test('a previous meal must be an eligible journal entry', () async {
    final controller = await _sample();
    final journal = controller.journal;
    final today = _day(3);
    final sameDay = _meal('today', today.subtract(const Duration(hours: 5)));
    final repeated = _meal('repeat', _day(2), '  rICE   Bowl ');
    expect(await journal.save(baseline), isTrue);
    expect(await journal.save(sameDay), isTrue);
    expect(controller.repeatedMeal(today), isNull);
    expect(await journal.save(repeated), isTrue);
    expect(controller.repeatedMeal(today), repeated);
    for (final invalid in [sameDay, baseline.copyWith(id: 'unsaved')]) {
      expect(
        await controller.begin(ExperimentKind.order, today, previous: invalid),
        isFalse,
      );
    }
    expect(
      await controller.begin(ExperimentKind.order, today, previous: repeated),
      isTrue,
    );
    expect(await controller.begin(ExperimentKind.walk, today), isFalse);
    expect(controller.current!.first, repeated.id);
    expect(controller.current!.step, ExperimentStep.secondMeal);
    expect(journal.events.where((e) => e.id == repeated.id), hasLength(1));
  });

  test('food order and breakfast enforce opposite meal choices', () async {
    for (final kind in [ExperimentKind.order, ExperimentKind.breakfast]) {
      final controller = await _sample();
      expect(await controller.begin(kind, _day(1)), isTrue);
      expect(controller.checkMeal(variation, _day(1)), MealIssue.time);
      expect(
        await controller.saveMeal(
          baseline.copyWith(source: DataSource.healthConnect),
          _day(1),
        ),
        isFalse,
      );
      expect(await controller.saveMeal(baseline, _day(1)), isTrue);
      expect(controller.checkMeal(baseline, _day(1)), MealIssue.differentDay);
      final other = _meal('other', _day(2), 'Toast');
      final order = kind == ExperimentKind.order;
      expect(
        controller.checkMeal(order ? other : variation, _day(2)),
        MealIssue.mismatch,
      );
      expect(
        await controller.saveMeal(order ? variation : other, _day(2)),
        isTrue,
      );
      expect(controller.current!.step, ExperimentStep.review);
      expect(controller.marker(_day(2)), isNull);
    }
    final late = DateTime(2026, 1, 1, 23);
    final edge = late.add(const Duration(minutes: 150));
    expect(ExperimentController.canFollow(late, edge), isFalse);
    expect(ExperimentController.canFollow(late, edge.add(minute)), isTrue);
  });

  test('sample progress is isolated and rejects conflicting IDs', () async {
    final controller = await _sample();
    final journal = controller.journal;
    expect(await controller.begin(ExperimentKind.order, _day(1)), isTrue);
    expect(await controller.saveMeal(baseline, _day(1)), isTrue);
    final original = await journal.readExperiments();
    for (final id in ['', baseline.id]) {
      expect(
        await controller.saveMeal(variation.copyWith(id: id), _day(2)),
        isFalse,
      );
      expect(await journal.readExperiments(), original);
      expect(controller.entry(baseline.id), baseline);
    }
    final resumed = await _load(journal);
    expect(resumed.current!.first, baseline.id);
    final separate = await _sample();
    expect(separate.current, isNull);
    expect(separate.entry(baseline.id), isNull);
    expect(await resumed.stop(), isTrue);
    expect(resumed.current, isNull);
    expect(resumed.entry(baseline.id), baseline);
  });

  for (final kind in [ExperimentKind.walk, ExperimentKind.meditate]) {
    test(
      '${kind.name} needs time to finish before the window closes',
      () async {
        final controller = await _sample();
        await controller.begin(kind, _day(1));
        await controller.saveMeal(baseline, _day(1));
        await controller.saveMeal(variation, _day(2));
        final end = _day(2).add(const Duration(hours: 2));
        final minutes = kind == ExperimentKind.walk ? 10 : 5;
        final lastStart = end.subtract(Duration(minutes: minutes));
        expect(
          await controller.start(lastStart.add(const Duration(seconds: 1))),
          isFalse,
        );
        expect(await controller.start(lastStart), isTrue);
        expect(controller.marker(end), isNotNull);
        expect(await controller.finish(end), isTrue);
        expect(controller.intact(controller.current!), isTrue);
      },
    );

    test(
      '${kind.name} stays within the response window and logs once',
      () async {
        final controller = await _sample();
        final now = _day(2);
        await controller.begin(kind, _day(1));
        await controller.saveMeal(baseline, _day(1));
        expect(await controller.start(now), isFalse);
        expect(await controller.saveMeal(variation, now), isTrue);
        final start = now.add(const Duration(minutes: 20));
        final late = now.add(const Duration(minutes: 121));
        expect(await controller.start(now.subtract(minute)), isFalse);
        expect(await controller.start(late), isFalse);
        expect(await controller.start(start.toLocal()), isTrue);
        expect(await controller.start(start), isFalse);
        expect(controller.marker(start)!.timestamp, start);
        expect(controller.marker(start.subtract(minute)), isNull);
        expect(controller.entry(ExperimentController.liveId), isNull);
        expect(await controller.finish(start), isFalse);
        expect(await controller.finish(late), isFalse);
        final end = start.add(const Duration(minutes: 7, seconds: 14));
        final first = controller.finish(end);
        final duplicate = controller.finish(end);
        expect(await first, isTrue);
        expect(await duplicate, isFalse);
        expect(await controller.finish(end), isFalse);
        expect(controller.marker(end), isNull);
        final activity = controller.entry(controller.current!.activity)!;
        expect(
          controller.journal.events.where((e) => e.tags.contains(kind.tag)),
          hasLength(1),
        );
        expect(activity.tags, contains(kind.tag));
        expect(activity.timestamp, start);
        expect(journalEventEnd(activity), end);
        expect(controller.intact(controller.current!), isTrue);
        expect(await controller.journal.delete(activity), isTrue);
        expect(controller.intact(controller.current!), isFalse);
        expect(await controller.archive(), isFalse);
        expect(await controller.retrySecond(), isTrue);
        expect(controller.current!.first, baseline.id);
        expect(controller.current!.step, ExperimentStep.secondMeal);
        expect(controller.entry(variation.id), variation);
      },
    );
  }

  test(
    'deleting the baseline blocks an activity before and during it',
    () async {
      for (final started in [false, true]) {
        final controller = await _sample();
        await controller.begin(ExperimentKind.walk, _day(1));
        await controller.saveMeal(baseline, _day(1));
        await controller.saveMeal(variation, _day(2));
        if (started) expect(await controller.start(_day(2)), isTrue);
        expect(await controller.journal.delete(baseline), isTrue);
        expect(controller.intact(controller.current!), isFalse);
        expect(await controller.start(_day(2)), isFalse);
        expect(await controller.finish(_day(2).add(minute)), isFalse);
        expect(await controller.retrySecond(), isFalse);
        expect(await controller.stop(), isTrue);
        expect(controller.entry(variation.id), variation);
      }
    },
  );

  test('squats precede the second meal and expire after 30 minutes', () async {
    final controller = await _sample();
    final start = _day(2);
    final end = start.add(minute);
    await controller.begin(ExperimentKind.squats, _day(1));
    await controller.saveMeal(baseline, _day(1));
    expect(await controller.start(_day(1)), isFalse);
    expect(await controller.saveMeal(variation, start), isFalse);
    expect(await controller.start(start), isTrue);
    expect(
      await controller.finish(start.add(const Duration(minutes: 31))),
      isFalse,
    );
    expect(await controller.finish(end), isTrue);
    expect(controller.checkMeal(variation, end), MealIssue.activity);
    final late = end.add(const Duration(minutes: 31));
    expect(
      controller.checkMeal(variation.copyWith(timestamp: late), late),
      MealIssue.activity,
    );
    expect(
      await controller.saveMeal(variation.copyWith(timestamp: end), end),
      isTrue,
    );
    expect(controller.current!.step, ExperimentStep.review);
    expect(controller.intact(controller.current!), isTrue);
  });

  test(
    'repeat history ignores edited pairs and forgetting keeps entries',
    () async {
      final controller = await _sample();
      await controller.begin(ExperimentKind.order, _day(1));
      await controller.saveMeal(baseline, _day(1));
      await controller.saveMeal(variation, _day(2));
      expect(await controller.archive(repeat: true), isTrue);
      expect(controller.current!.step, ExperimentStep.firstMeal);
      await controller.saveMeal(_meal('c', _day(3)), _day(3));
      await controller.saveMeal(_meal('d', _day(4)), _day(4));
      expect(controller.pairsFor(controller.current!), [
        (first: 'c', second: 'd'),
        (first: 'a', second: 'b'),
      ]);
      await controller.journal.save(_meal('a', _day(1), 'Edited'));
      expect(controller.pairsFor(controller.current!), [
        (first: 'c', second: 'd'),
      ]);
      expect(await controller.forget(controller.history.single), isTrue);
      expect(controller.history, isEmpty);
      expect(controller.entry('a'), isNotNull);
      expect(controller.entry('b'), isNotNull);
    },
  );

  test('meal edits with conflicting portions invalidate a pair', () async {
    final controller = await _sample();
    final a = baseline.copyWith(
      payload: const MealPayload(description: 'Rice bowl', carbsGrams: 30),
    );
    final b = variation.copyWith(
      payload: const MealPayload(description: 'Rice bowl', carbsGrams: 90),
    );
    await controller.begin(ExperimentKind.order, _day(1));
    await controller.saveMeal(a, _day(1));
    expect(controller.checkMeal(b, _day(2)), MealIssue.mismatch);
    expect(await controller.saveMeal(b, _day(2)), isFalse);
    await controller.saveMeal(variation, _day(2));
    final run = controller.current!;
    expect(controller.intact(run), isTrue);
    await controller.journal.save(b);
    expect(controller.intact(run), isFalse);
  });

  test(
    'short walks remain logged but do not contribute to a ten-minute series',
    () async {
      final controller = await _sample();
      await controller.begin(ExperimentKind.walk, _day(1));
      for (final day in [1, 3, 5]) {
        final b = _day(day + 1);
        await controller.saveMeal(_meal('a$day', _day(day)), _day(day));
        await controller.saveMeal(_meal('b$day', b), b);
        await controller.start(b);
        await controller.finish(b.add(Duration(minutes: day == 3 ? 1 : 10)));
        if (day != 5) await controller.archive(repeat: true);
      }
      expect(controller.pairsFor(controller.current!), [
        (first: 'a5', second: 'b5'),
        (first: 'a1', second: 'b1'),
      ]);
      expect(controller.pairsFor(controller.history.first), hasLength(1));
      expect(
        controller.journal.events.where(
          (e) => e.tags.contains(ExperimentKind.walk.tag),
        ),
        hasLength(3),
      );
    },
  );

  group('protected journal SQLite', () {
    late Directory directory;
    late String path;
    late SqfliteHealthRepository store;
    late JournalController journal;

    setUp(() async {
      sqfliteFfiInit();
      directory = await Directory.systemTemp.createTemp('experiment-test-');
      path = '${directory.path}/journal.db';
      store = SqfliteHealthRepository(
        path: path,
        databaseFactory: databaseFactoryFfi,
      );
      await store.init();
      journal = JournalController(open: () async => store);
      await journal.load();
    });

    tearDown(() async {
      await store.close();
      journal.dispose();
      await databaseFactoryFfi.deleteDatabase(path);
      await directory.delete(recursive: true);
    });

    Future<ExperimentController> reopen() async {
      await store.close();
      await store.init();
      await journal.load();
      return _load(journal);
    }

    test(
      'restart resumes a live interval and preserves only references',
      () async {
        final controller = await _load(journal);
        await controller.begin(ExperimentKind.walk, _day(1));
        await controller.saveMeal(baseline, _day(1));
        await controller.saveMeal(variation, _day(2));
        final start = _day(2).add(minute);
        expect(await controller.start(start.toLocal()), isTrue);
        expect(await store.readExperiments(), isNot(contains('Rice bowl')));
        final resumed = await reopen();
        expect(resumed.current!.started!.isUtc, isTrue);
        expect(resumed.current!.started, start);
        expect(journal.events, hasLength(2));
        final end = start.add(const Duration(minutes: 10));
        expect(await resumed.finish(end), isTrue);
        expect(await resumed.archive(), isTrue);
        final saved = await reopen();
        expect(saved.current, isNull);
        expect(journal.events, hasLength(3));
        final trial = saved.history.single;
        expect(saved.intact(trial), isTrue);
        expect(journalEventEnd(saved.entry(trial.activity)!), end);
        expect(await saved.forget(trial), isTrue);
        expect((await reopen()).history, isEmpty);
        expect(journal.events, hasLength(3));
      },
    );

    test(
      'one optional reminder follows only a committed meal and cancels on edits',
      () async {
        final reminder = _Reminder();
        final controller = ExperimentController(journal, reminder: reminder);
        addTearDown(controller.dispose);
        await controller.load();
        await controller.begin(ExperimentKind.walk, _day(1));
        await controller.saveMeal(baseline, _day(1));
        expect(await controller.cancelReminder(), isTrue);
        expect(reminder.cancellations, 0);
        expect(
          await controller.saveMeal(
            variation,
            _day(2),
            reminderBody: 'Next step',
          ),
          isTrue,
        );
        expect(reminder.times, [_day(2).add(const Duration(minutes: 20))]);
        expect(await journal.readExperiments(), isNot(contains('Next step')));
        await journal.save(_meal('x', _day(3)));
        expect(reminder.cancellations, 0);
        await journal.save(
          variation.copyWith(timestamp: _day(2).subtract(minute)),
        );
        expect(reminder.cancellations, 1);
        await journal.delete(baseline);
        expect(reminder.cancellations, 2);
      },
    );

    test('denied reminders keep the meal and allow the next step', () async {
      final reminder = _Reminder()..accepted = false;
      final controller = ExperimentController(journal, reminder: reminder);
      addTearDown(controller.dispose);
      await controller.load();
      await controller.begin(ExperimentKind.meditate, _day(1));
      await controller.saveMeal(baseline, _day(1));
      expect(
        await controller.saveMeal(
          variation,
          _day(2),
          reminderBody: 'Next step',
        ),
        isTrue,
      );
      expect(controller.reminderFailed, isTrue);
      expect(controller.current!.reminderRequested, isFalse);
      expect(await controller.cancelReminder(), isTrue);
      expect(reminder.cancellations, 0);
      expect(await controller.start(_day(2)), isTrue);
    });

    test('a rejected progress write rolls back its new meal', () async {
      final controller = await _load(journal);
      expect(await controller.begin(ExperimentKind.order, _day(1)), isTrue);
      final previous = await store.readExperiments();
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute('''
        CREATE TRIGGER reject_progress BEFORE INSERT ON guided_experiments_v1
        BEGIN SELECT RAISE(ABORT, 'test failure'); END
      ''');
      expect(await controller.saveMeal(baseline, _day(1)), isFalse);
      expect(controller.current!.step, ExperimentStep.firstMeal);
      expect(journal.events, isEmpty);
      expect(await store.queryEvents(), isEmpty);
      expect(await store.readExperiments(), previous);
      await db.execute('DROP TRIGGER reject_progress');
      expect(await controller.saveMeal(baseline, _day(1)), isTrue);
      expect((await reopen()).current!.first, baseline.id);
      expect(journal.events.single.id, baseline.id);
    });

    test(
      'unreadable progress stays untouched and journal remains usable',
      () async {
        await store.readExperiments();
        for (final raw in [
          '{',
          '{"version":2,"past":[]}',
          '{"version":1,"past":[{"kind":"order"}]}',
          '{"version":1,"past":[],"active":{"kind":"order","a":"a","b":"a"}}',
        ]) {
          await store.writeExperiments(raw, null);
          final controller = await _load(journal);
          expect(controller.ready, isFalse);
          expect(controller.failed, isTrue);
          expect(
            await controller.begin(ExperimentKind.order, _day(1)),
            isFalse,
          );
          expect(await controller.stop(), isFalse);
          expect(await store.readExperiments(), raw);
        }
        expect(await journal.save(baseline), isTrue);
        expect((await store.getEvent(baseline.id))!.id, baseline.id);
      },
    );
  });
}
