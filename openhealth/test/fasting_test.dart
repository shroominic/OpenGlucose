import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/chart_peak_inspector.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/fasting/fasting.dart';
import 'package:openglucose/src/fasting/fasting_controller.dart';
import 'package:openglucose/src/fasting/fasting_view.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/health_chart_reader.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 1, 6, 11);
DateTime _ago(int minutes) => _now.subtract(Duration(minutes: minutes));
const _plan = FastingPlan(enabled: true);

/// Two days at 95, with a rise that peaks at each of [peaks].
List<CgmReading> _readings(
  List<int> peaks, {
  int from = 0,
  int until = 0,
  double latest = 95,
}) => [
  for (var ago = 2880; ago >= 0; ago -= 5)
    if (ago > from || ago <= until)
      CgmReading(
        recordedAt: _ago(ago),
        source: CgmRecordSource.vendor,
        valueMgdl: ago == 0
            ? latest
            : peaks.any((p) => (p - ago).abs() <= 10)
            ? 150 -
                  peaks
                      .map((p) => (p - ago).abs())
                      .reduce((a, b) => a < b ? a : b)
                      .toDouble()
            : 95,
      ),
];

FastingStatus _status(
  List<CgmReading> readings, [
  List<HealthEvent> events = const [],
]) => FastingStatus.from(
  plan: _plan,
  readings: readings,
  events: events,
  preferences: const DisplayPreferences(),
  now: _now,
);

void main() {
  group('last food', () {
    List<CgmReading> trace(List<double> values, {int step = 1}) => [
      for (final (i, value) in values.indexed)
        CgmReading(
          source: CgmRecordSource.vendor,
          recordedAt: _ago((values.length - i) * step),
          valueMgdl: value,
        ),
    ];

    HealthEvent noMeal(CgmReading peak) =>
        JournalKind.note.create(start: peak.recordedAt!, text: 'No meal');

    test('a brief rebound keeps an earlier unanswered crossing', () {
      final readings = trace(
        [110, 150, 124, 124, 140, 140, 140, 140, 140, 130, 130, 151, 118],
      );
      for (final n in [11, 12, 13]) {
        final window = readings.take(n).toList();
        final status = _status(window, [noMeal(readings[4])]);
        expect(status.rise?.highest.reading, same(readings[1]));
        expect(status.foodAt, readings.first.recordedAt);
      }
    });

    test(
      'an answered climb never hides an earlier crossing as it develops',
      () {
        final readings = trace(
          [110, 150, 124, 124, 140, 140, 130, 130, 151, 151, 130, 118],
          step: 5,
        );
        final answers = [noMeal(readings[4]), noMeal(readings[8])];
        for (final n in [9, 10, 11, 12]) {
          final window = readings.take(n).toList();
          if (n >= 10) {
            expect(_status(window).rise?.highest.reading, same(readings[8]));
          }
          final status = _status(window, answers);
          expect(status.rise?.highest.reading, same(readings[1]));
          expect(status.foodAt, readings.first.recordedAt);
        }
      },
    );

    test('a lower sustained rise never revives an unsupported rebound', () {
      final readings = trace([
        ...[110, 110, 140, 142, 145, 145, 145, 135, 137, 160],
        ...[128, 128, 145, 147, 149, 149, 149, 138, 118],
      ]);
      final answers = [noMeal(readings[4]), noMeal(readings[14])];
      for (final n in [17, 18, 19]) {
        final window = readings.take(n).toList();
        final latest = _status(window).rise!;
        expect(latest.highest.reading, same(readings[14]));
        expect(latest.previous?.highest.reading, same(readings[4]));
        expect(_status(window, answers).foodAt, isNull);
      }
    });

    test('a rebound keeps the crossing onset and its sleep answer', () {
      final readings = trace(
        [100, 100, 105, 110, 140, 142, 145, 145, 135, 137, 146, 118],
      );
      final sleep = JournalKind.sleep.create(
        start: readings[2].recordedAt!,
        end: readings[4].recordedAt,
      );
      for (final n in [9, 11, 12]) {
        final window = readings.take(n).toList();
        expect(_status(window).foodAt, readings[3].recordedAt);
        expect(_status(window, [sleep]).foodAt, isNull);
      }
    });

    test('a short rebound in one crossing cannot revoke its correction', () {
      for (final lead in <List<double>>[
        [110, 110, 140, 142, 145, 145],
        [100, 100, 110, 112, 114, 117, 120, 140],
      ]) {
        final readings = trace([...lead, 145, 135, 137, 146, 118]);
        final first = _status(readings.take(lead.length + 2).toList()).rise!;
        final answer = noMeal(first.highest.reading);
        for (final end in [readings.length - 1, readings.length]) {
          final window = readings.take(end).toList();
          expect(_status(window).rise!.previous, isNull);
          expect(_status(window, [answer]).foodAt, isNull);
        }
      }
    });

    test('two sustained rises above the limit keep separate starts', () {
      final meal = JournalKind.meal.create(start: _ago(40));
      final answer = JournalKind.note.create(start: _ago(15), text: 'No food');
      for (final unit in GlucoseUnit.values) {
        final prefs = DisplayPreferences(unit: unit, targetHighMgdl: 120);
        for (final second in [140.0, 155.0, 165.0]) {
          final values = <double>[
            110,
            110,
            155,
            155,
            125,
            125,
            second,
            second,
            125,
            115,
          ];
          FastingStatus status(
            int count, {
            bool answered = false,
            bool gap = false,
          }) => FastingStatus.from(
            plan: _plan,
            readings: [
              for (var i = 0; i < count; i++)
                CgmReading(
                  source: CgmRecordSource.vendor,
                  recordedAt: _ago(45 - i * 5),
                  valueMgdl: values[i],
                ),
              if (gap)
                CgmReading(
                  source: CgmRecordSource.vendor,
                  recordedAt: _now,
                  valueMgdl: 115,
                ),
            ],
            events: [meal, if (answered) answer],
            preferences: prefs,
            now: _now,
          );
          final open = status(8);
          expect(open.estimated, isTrue);
          expect(open.foodAt, _ago(20));
          expect(open.rise?.highest.reading.recordedAt, _ago(15));
          expect(status(8, answered: true).foodAt, meal.timestamp);
          final interrupted = status(8, gap: true);
          expect(interrupted.estimated, isTrue);
          expect(interrupted.foodAt, open.foodAt);
          expect(interrupted.rise?.highest.reading.recordedAt, _ago(15));
          expect(status(8, gap: true, answered: true).foodAt, meal.timestamp);
          final closed = status(10);
          expect(closed.estimated, isTrue);
          expect(closed.foodAt, _ago(20));
          expect(closed.rise?.highest.reading.recordedAt, _ago(15));
          expect(closed.rise?.previous?.highest.reading.recordedAt, _ago(35));
          expect(status(10, answered: true).foodAt, meal.timestamp);
        }
      }
    });

    test('an earlier label does not cancel a second distinct rise', () {
      for (final kind in [JournalKind.exercise, JournalKind.meal]) {
        final entry = kind.create(start: _ago(235), end: _ago(225));
        final status = _status(_readings([210, 120]), [entry]);
        expect(status.estimated, isTrue);
        expect(status.rise?.highest.reading.recordedAt, _ago(120));
      }
    });

    test('a long activity cannot answer two distinct rises', () {
      final readings = _readings([210, 120]);
      final meal = JournalKind.meal.create(start: _ago(600));
      for (final kind in [JournalKind.exercise, JournalKind.sleep]) {
        final entry = kind.create(start: _ago(235), end: _ago(100));
        final events = [meal, entry];
        final status = _status(readings, events);
        expect(status.foodAt, _ago(135));
        expect(status.rise?.highest.reading.recordedAt, _ago(120));
        expect(answersFor(status.rise!, events), isEmpty);
        final noFood = JournalKind.note.create(
          start: _ago(120),
          text: 'No food',
        );
        expect(_status(readings, [...events, noFood]).foodAt, meal.timestamp);
      }
    });

    test('earlier nonfood context does not erase a new rise', () {
      final readings = _readings([120]);
      final meal = JournalKind.meal.create(start: _ago(1300));
      final events = [
        meal,
        JournalKind.mood.create(start: _ago(190), text: 'Happy'),
        JournalKind.note.create(start: _ago(185), text: 'On a break'),
        JournalKind.coffee.create(start: _ago(195)),
        JournalKind.exercise.create(start: _ago(220), end: _ago(166)),
        JournalKind.exercise
            .create(start: _ago(140), end: _ago(120))
            .copyWith(source: DataSource.appleHealth),
      ];
      final status = _status(readings, events);
      expect(status.foodAt, _ago(135));
      expect(status.reachedGoal, isFalse);
      final rise = status.rise!;
      expect(answersFor(rise, events), isEmpty);
      expect(nonFoodAnswersFrom(rise), _ago(165));
      final answer = JournalKind.coffee.create(start: nonFoodAnswersFrom(rise));
      expect(_status(readings, [...events, answer]).foodAt, meal.timestamp);
      final logged = JournalKind.meal.create(start: _ago(190));
      expect(_status(readings, [...events, logged]).foodAt, logged.timestamp);
    });

    test('a high starting level alone is not a meal', () {
      final data = _readings(
        [],
      ).map((r) => r.copyWith(valueMgdl: 152)).toList();
      expect(_status(data).foodAt, isNull);
      final climb = [
        for (final r in data)
          if (r.recordedAt!.isBefore(_ago(20)))
            r
          else
            r.copyWith(valueMgdl: 172),
      ];
      expect(_status(climb).elapsed, const Duration(minutes: 25));
    });

    test('a small step does not consume a meal label', () {
      final data = [
        for (final (i, value) in [100.0, 121.0, 119.0, 140.0, 119.0].indexed)
          CgmReading(
            source: CgmRecordSource.vendor,
            recordedAt: _ago(10 - i),
            valueMgdl: value,
          ),
      ];
      final meal = JournalKind.meal.create(start: _ago(20));
      final status = _status(data, [meal]);
      expect(status.foodAt, meal.timestamp);
      expect(status.estimated, isFalse);
    });

    test('a sustained rise already restarts the timer before it turns', () {
      final data = [
        for (final r in _readings([]))
          if (r.recordedAt!.isBefore(_ago(10)))
            r
          else
            r.copyWith(valueMgdl: 114),
      ];
      final status = _status(data);
      expect(status.estimated, isTrue);
      expect(status.elapsed, const Duration(minutes: 15));
      expect(status.rise?.highest.reading.recordedAt, _ago(10));
      final answer = JournalKind.note.create(start: _ago(10), text: 'No food');
      final higher = [
        ...data.take(data.length - 1),
        data.last.copyWith(valueMgdl: 118),
      ];
      expect(_status(higher, [answer]).foodAt, isNull);
    });

    test('a later limit crossing retains the earlier onset and answer', () {
      final data = [
        for (final r in _readings([]))
          if (r.recordedAt!.isBefore(_ago(50)))
            r
          else
            r.copyWith(valueMgdl: 110),
      ];
      final initial = _status(data);
      final answer = JournalKind.note.create(start: _ago(50), text: 'No food');
      for (final end in [132.0, 121.0, 105.0]) {
        final higher = [
          ...data.take(data.length - 2),
          data[data.length - 2].copyWith(valueMgdl: 131),
          data.last.copyWith(valueMgdl: end),
        ];
        expect(_status(higher).foodAt, initial.foodAt);
        expect(_status(higher, [answer]).foodAt, isNull);
      }
    });

    test('a gap after a sustained rise cannot restore the previous fast', () {
      final data = [
        for (var i = 30; i >= 0; i--)
          if (i != 2)
            CgmReading(
              source: CgmRecordSource.vendor,
              recordedAt: _ago(i),
              valueMgdl: i > 10 ? 90 : 112,
            ),
      ];
      final status = _status(data, [
        JournalKind.meal.create(start: _ago(1200)),
      ]);
      expect(status.estimated, isTrue);
      expect(status.elapsed, const Duration(minutes: 11));
      expect(status.rise?.highest.reading.recordedAt, _ago(10));
      expect(status.reachedGoal, isFalse);
    });

    test(
      'three in-range rises use the latest onset, even during imported sleep',
      () {
        double wave(int ago) {
          for (final peak in [770, 550, 190]) {
            final distance = (peak - ago).abs();
            if (distance < 20) return 112.0 - distance;
          }
          return 92;
        }

        final readings = [
          for (var ago = 1440; ago >= 0; ago--)
            if (ago > 500 || ago % 5 == 0)
              CgmReading(
                recordedAt: _ago(ago),
                source: CgmRecordSource.vendor,
                valueMgdl: wave(ago),
              ),
        ];
        final sleep = HealthChartEvent(
          id: 'sleep',
          source: DataSource.appleHealth,
          kind: HealthChartKind.sleep,
          type: HealthEventType.custom,
          timestamp: _ago(480),
          end: _ago(60),
        );
        final events = <HealthEvent>[
          sleep,
          JournalKind.meal.create(start: _ago(1300)),
        ];
        for (final ago in [190, 550, 770]) {
          final status = _status(readings, events);
          expect(status.estimated, isTrue);
          expect(status.rise?.highest.reading.recordedAt, _ago(ago));
          expect(status.foodAt, _ago(ago + 20));
          expect(status.elapsed, Duration(minutes: ago + 20));
          events.add(
            JournalKind.note.create(start: _ago(ago), text: 'No food'),
          );
        }
        expect(_status(readings, events).foodAt, _ago(1300).toUtc());
        final meal = JournalKind.meal.create(start: _ago(220));
        final logged = _status(readings, [meal, sleep]);
        expect(logged.foodAt, meal.timestamp);
        expect(logged.estimated, isFalse);
      },
    );

    test('an unanswered rise restarts the fast as an estimate', () {
      final status = _status(_readings([900, 120]));
      expect(status.foodAt!.isAtSameMomentAs(_ago(135)), isTrue);
      expect(status.estimated, isTrue);
      expect(
        status.rise!.highest.reading.recordedAt!.isAtSameMomentAs(_ago(120)),
        isTrue,
      );
    });

    test('an answer that is not food restores the earlier start', () {
      for (final event in [
        JournalKind.note.create(start: _ago(120), text: 'No food'),
        JournalKind.coffee.create(start: _ago(150)),
        JournalKind.exercise.create(start: _ago(200), end: _ago(150)),
        JournalKind.sleep.create(start: _ago(600), end: _ago(150)),
      ]) {
        final status = _status(_readings([900, 120]), [event]);
        expect(status.foodAt!.isAtSameMomentAs(_ago(915)), isTrue);
      }
    });

    test('waking before breakfast does not explain breakfast', () {
      final sleep = JournalKind.sleep.create(start: _ago(700), end: _ago(200));
      expect(
        _status(_readings([120]), [sleep]).foodAt!.isAtSameMomentAs(_ago(135)),
        isTrue,
      );
    });

    test('a logged meal is exact and explains its own rise', () {
      final meal = JournalKind.meal.create(start: _ago(150));
      final status = _status(_readings([120]), [
        meal,
        JournalKind.meal.create(start: _now.add(const Duration(hours: 1))),
        JournalKind.coffee.create(start: _ago(10)),
      ]);
      expect(status.foodAt!.isAtSameMomentAs(_ago(150)), isTrue);
      expect(status.estimated, isFalse);
    });

    test('imported food counts and imported steps do not', () {
      HealthChartEvent record(HealthChartKind kind, int ago) =>
          HealthChartEvent(
            id: kind.name,
            source: DataSource.healthConnect,
            kind: kind,
            type: HealthEventType.custom,
            timestamp: _ago(ago),
            end: _ago(ago),
          );
      final status = _status(_readings([]), [
        record(HealthChartKind.nutrition, 300),
        record(HealthChartKind.steps, 60),
      ]);
      expect(status.foodAt!.isAtSameMomentAs(_ago(300)), isTrue);
    });

    test('a rise that has not finished already ends the fast', () {
      final readings = [
        for (final r in _readings([900]))
          if (r.recordedAt!.isAfter(_ago(30)))
            CgmReading(
              recordedAt: r.recordedAt,
              source: r.source,
              valueMgdl: 150,
            )
          else
            r,
      ];
      final status = _status(readings);
      expect(status.foodAt!.isAtSameMomentAs(_ago(30)), isTrue);
      expect(status.rise?.highest.reading.recordedAt, _ago(25));
    });

    test('missing readings withhold the goal and the estimate', () {
      final complete = _status(_readings([1100]));
      expect(complete.fatBurning, FatBurning.higher);
      expect(complete.reachedGoal, isTrue);
      final sparse = _status(_readings([1100], from: 400, until: 300));
      expect(sparse.missingReadings, isTrue);
      expect(sparse.fatBurning, isNull);
      expect(sparse.reachedGoal, isFalse);
    });

    test('a missed reading during a rise still ends the fast', () {
      for (final lost in [125, 115]) {
        final readings = [
          for (final r in _readings([1100, 120]))
            if (!r.recordedAt!.isAtSameMomentAs(_ago(lost))) r,
        ];
        final status = _status(readings);
        expect(status.elapsed!.inMinutes, inInclusiveRange(110, 135));
        expect(status.reachedGoal, isFalse);
      }
    });

    test('provisional readings do not count as coverage', () {
      final readings = [
        for (final r in _readings([1100]))
          CgmReading(
            recordedAt: r.recordedAt,
            source: r.source,
            valueMgdl: r.valueMgdl,
            isDisplayProvisional:
                r.recordedAt!.isAfter(_ago(400)) &&
                r.recordedAt!.isBefore(_ago(300)),
          ),
      ];
      expect(_status(readings).missingReadings, isTrue);
    });

    test('sleep that starts during a rise does not explain it', () {
      final sleep = JournalKind.sleep.create(start: _ago(125), end: _ago(60));
      expect(
        _status(_readings([900, 120]), [
          sleep,
        ]).foodAt!.isAtSameMomentAs(_ago(135)),
        isTrue,
      );
    });

    test('no food at one peak does not answer the next', () {
      final note = JournalKind.note.create(start: _ago(210), text: 'x');
      final status = _status(_readings([210, 120]), [note]);
      expect(status.foodAt!.isAtSameMomentAs(_ago(135)), isTrue);
      expect(
        _status(_readings([210]), [note]).foodAt,
        isNull,
        reason: 'it still answers its own peak',
      );
    });

    test('nothing known gives no duration', () {
      final status = _status(_readings([]));
      expect(status.elapsed, isNull);
      expect(status.fatBurning, isNull);
      expect(status.progress, 0);
    });
  });

  test('a small step over the limit asks nothing', () {
    final readings = [
      for (final r in _readings([]))
        r.recordedAt!.isAtSameMomentAs(_ago(120))
            ? CgmReading(
                recordedAt: r.recordedAt,
                source: r.source,
                valueMgdl: 124,
              )
            : r,
    ];
    expect(_status(readings).foodAt, isNull);
  });

  test('the timer shows only while it helps', () {
    FastingStatus at(int hour, {int? food, bool low = false}) => FastingStatus(
      now: DateTime(2026, 1, 6, hour),
      plan: _plan,
      foodAt: food == null ? null : DateTime(2026, 1, 6, food),
      belowRange: low,
    );
    expect(at(11, food: 1).relevant, isTrue, reason: 'fasting');
    expect(at(14, food: 13).relevant, isFalse, reason: 'free to eat');
    expect(at(19, food: 13).relevant, isTrue, reason: 'closing soon');
    expect(at(14, food: 1).relevant, isTrue, reason: 'fast not broken yet');
    expect(at(22).relevant, isTrue, reason: 'needs a start');
    expect(at(14).relevant, isFalse);
    expect(at(11, food: 1, low: true).relevant, isFalse);
  });

  test('an estimated break stays visible during the eating window', () {
    FastingStatus status({bool low = false}) => FastingStatus.from(
      plan: const FastingPlan(enabled: true, opens: 8 * 60),
      readings: _readings([120]),
      events: const [],
      preferences: const DisplayPreferences(),
      now: _now,
      belowRange: low,
    );
    expect(status().eating, isTrue);
    expect(status().estimated, isTrue);
    expect(status().relevant, isTrue);
    expect(status(low: true).relevant, isFalse);
  });

  test('fat burning levels follow time alone', () {
    expect(FatBurning.after(const Duration(minutes: 239)), FatBurning.low);
    expect(FatBurning.after(const Duration(hours: 4)), FatBurning.rising);
    expect(FatBurning.after(const Duration(minutes: 719)), FatBurning.rising);
    expect(FatBurning.after(const Duration(hours: 12)), FatBurning.higher);
  });

  test('windows cross midnight and keep their clock time', () {
    const late = FastingPlan(enabled: true, opens: 20 * 60);
    FastingStatus at(DateTime now) => FastingStatus(now: now, plan: late);
    final night = at(DateTime(2026, 1, 6, 1));
    expect(night.openWindow!.start, DateTime(2026, 1, 5, 20));
    final morning = at(DateTime(2026, 1, 6, 4));
    expect(morning.openWindow, isNull);
    expect(morning.nextWindow.start, DateTime(2026, 1, 6, 20));
    // Holds on daylight-saving dates when run in New York, too.
    for (final day in [DateTime(2026, 3, 8), DateTime(2026, 11, 1)]) {
      final window = _plan.windowOn(day);
      expect((window.start.hour, window.end.hour), (12, 20));
    }
    expect(
      _plan.windowsBetween(DateTime(2026, 1, 5, 21), DateTime(2026, 1, 7)),
      hasLength(1),
    );
  });

  test('the plan survives a restart and bad data turns it off', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final controller = FastingController(store);
    addTearDown(controller.dispose);
    expect(controller.value.enabled, isFalse);
    const plan = FastingPlan(enabled: true, opens: 600, hours: 6);
    expect(await controller.save(plan), isTrue);
    final restarted = FastingController(store);
    addTearDown(restarted.dispose);
    expect(restarted.value, plan);
    for (final bad in [
      '{',
      '[]',
      '{"enabled":true,"opens":1440,"hours":8}',
      '{"enabled":true,"opens":600,"hours":1}',
      7,
    ]) {
      expect(FastingPlan.decode(bad), const FastingPlan());
    }
  });

  testWidgets('the estimate says that it is not a measurement', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      FastingController.storageKey: _plan.encode(),
    });
    final controller = FastingController(await SharedPreferences.getInstance());
    addTearDown(controller.dispose);
    ChartPeak? reviewed;
    final updates = ValueNotifier(0);
    addTearDown(updates.dispose);
    var status = _status(_readings([840]));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFastingSheet(
              context,
              controller: controller,
              status: (_) => status,
              limit: '120 mg/dL',
              updates: updates,
              onReview: (rise) => reviewed = rise,
              onLogMeal: () {},
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('~14h 15m'), findsOneWidget);
    expect(find.text('Higher'), findsOneWidget);
    expect(find.textContaining('not a measurement'), findsOneWidget);
    // The open sheet follows new data.
    final current = status;
    status = FastingStatus(now: _now, plan: _plan, belowRange: true);
    updates.value++;
    await tester.pumpAndSettle();
    expect(find.text('~14h 15m'), findsNothing);
    expect(find.text('Below your range'), findsOneWidget);
    status = current;
    updates.value++;
    await tester.pumpAndSettle();
    final review = find.byKey(const ValueKey('fasting-review'));
    await tester.ensureVisible(review);
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(reviewed, isNotNull);
  });

  group('on Now', () {
    late FastingController controller;

    Future<void> open(
      WidgetTester tester,
      List<CgmReading> readings, {
      FastingPlan plan = _plan,
      List<HealthEvent>? events,
      String language = 'en',
      double scale = 1,
      bool connected = true,
    }) async {
      SharedPreferences.setMockInitialValues({
        FastingController.storageKey: plan.encode(),
      });
      controller = FastingController(await SharedPreferences.getInstance());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        FastingScope(
          controller: controller,
          child: MaterialApp(
            theme: glanceTheme(Brightness.light),
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: GlanceDashboard(
                sample: true,
                sampleEvents: events,
                clock: _now,
                preferences: const DisplayPreferences(),
                readings: readings,
                latest: connected ? readings.last : null,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final pill = find.byType(FastingPill);

    testWidgets(
      'a rise still in progress gets a question and a correctable break during the eating window',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(393, 852));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final meal = JournalKind.meal.create(start: _ago(600));
        await open(
          tester,
          [
            for (var i = 720; i >= 0; i -= 5)
              CgmReading(
                source: CgmRecordSource.vendor,
                recordedAt: _ago(i),
                valueMgdl: i > 5
                    ? 90
                    : i == 5
                    ? 101
                    : 103,
              ),
          ],
          events: [meal],
          plan: const FastingPlan(enabled: true, opens: 540),
        );
        expect(find.textContaining('Possible meal'), findsOneWidget);
        final status = tester.widget<FastingPill>(pill).status;
        expect(status.foodAt, _ago(10));
        expect(status.estimated, isTrue);
        final question = find.byIcon(Icons.question_mark_rounded);
        expect(question, findsOneWidget);
        await tester.tapAt(tester.getCenter(question));
        await tester.pumpAndSettle();
        final noFood = find.byKey(const ValueKey('peak-no-food'));
        await tester.ensureVisible(noFood);
        await tester.pumpAndSettle();
        await tester.tap(noFood);
        await tester.pumpAndSettle();
        expect(question, findsNothing);
        expect(tester.widget<FastingPill>(pill).status.foodAt, meal.timestamp);
      },
    );

    testWidgets('a visible peak keeps its offscreen onset when zoomed in', (
      tester,
    ) async {
      await open(tester, [
        for (var i = 240; i >= 0; i -= 5)
          CgmReading(
            source: CgmRecordSource.vendor,
            recordedAt: _ago(i),
            valueMgdl: switch (i) {
              185 => 101,
              180 => 102,
              175 => 105,
              170 => 104,
              _ => 90,
            },
          ),
      ], events: const []);
      final status = tester.widget<FastingPill>(pill).status;
      expect(status.foodAt, _ago(190));
      await tester.tapAt(
        tester.getCenter(find.byIcon(Icons.question_mark_rounded)),
      );
      await tester.pumpAndSettle();
      final detail = tester.widget<ChartPeakInspector>(
        find.byType(ChartPeakInspector),
      );
      expect(
        detail.peaks[detail.index].before.reading.recordedAt,
        status.foodAt,
      );
    });

    testWidgets('fasting stays hidden until the user turns it on', (
      tester,
    ) async {
      await open(tester, _readings([]), plan: const FastingPlan());
      expect(pill, findsNothing);
      expect(find.text('Eating window'), findsNothing);
    });

    testWidgets('a low reading replaces the timer and the estimate', (
      tester,
    ) async {
      for (final connected in [true, false]) {
        await open(tester, _readings([], latest: 65), connected: connected);
        expect(find.byKey(const ValueKey('fasting-pill')), findsNothing);
        expect(find.textContaining('Fasting'), findsNothing);
      }
    });

    testWidgets('details explain the estimate and change the plan', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await open(tester, _readings([]));
      expect(find.text('Fasting 2h 10m'), findsOneWidget);
      expect(find.text('Eat from 12:00 PM'), findsOneWidget);
      await tester.tap(pill);
      await tester.pumpAndSettle();
      // Nothing useful to say about fat burning two hours after a meal.
      expect(find.byKey(const ValueKey('fat-burning')), findsNothing);
      expect(find.byType(FastingPlanEditor), findsNothing);
      final edit = find.byKey(const ValueKey('fasting-edit'));
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('18:6'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('18:6'));
      await tester.pumpAndSettle();
      expect(controller.value.hours, 6);
      expect(find.text('Goal 18h'), findsOneWidget);
    });

    testWidgets('a review opens a rise from before the chart window', (
      tester,
    ) async {
      final readings = _readings([1200]);
      await open(tester, readings);
      final rise = _status(readings).rise!;
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      chart.onInspectPeaks!(rise);
      await tester.pumpAndSettle();
      expect(find.byType(ChartPeakInspector), findsOneWidget);
    });

    for (final language in ['en', 'de', 'es', 'fr', 'zh']) {
      testWidgets('large text fits a small phone in $language', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await open(tester, _readings([600]), language: language, scale: 2);
        await tester.ensureVisible(pill);
        await tester.pumpAndSettle();
        await tester.tap(pill);
        await tester.pumpAndSettle();
        final edit = find.byKey(const ValueKey('fasting-edit'));
        await tester.ensureVisible(edit);
        await tester.pumpAndSettle();
        await tester.tap(edit);
        await tester.pumpAndSettle();
        expect(find.byType(FastingPlanEditor), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
