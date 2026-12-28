import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/experiments/experiment_analysis.dart';
import 'package:openglucose/src/experiments/experiment_results.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:openglucose/src/journal/meal_glucose.dart';

final _start = DateTime(2025, 2, 10, 12);
const TrialMeals _pair = (first: 'a', second: 'b');
const TrialMeals _repeat = (first: 'c', second: 'd');

HealthEvent _meal(String id, int day, [String name = 'Rice bowl']) =>
    JournalKind.meal
        .create(
          id: id,
          start: _start.add(Duration(days: day)),
        )
        .copyWith(payload: MealPayload(description: name));

final List<HealthEvent> _meals = [_meal('a', 0), _meal('b', 1)];

List<CgmReading> _readings(int day, double rise) => [
  for (var minute = -30; minute <= 120; minute += 5)
    CgmReading(
      source: CgmRecordSource.vendor,
      recordedAt: _start.add(Duration(days: day, minutes: minute)),
      valueMgdl: 90 + rise * (1 - (minute - 50).abs() / 50).clamp(0, 1),
    ),
];

MealGlucoseData _data(
  List<CgmReading> readings, {
  DateTime? now,
  DisplayPreferences preferences = const DisplayPreferences(),
}) => MealGlucoseData(
  readings: readings,
  preferences: preferences,
  now: now ?? _start.add(const Duration(days: 2)),
);

HealthEvent _sleep(int day) => JournalKind.sleep.create(
  start: _start.add(Duration(days: day, hours: 11)),
  end: _start.add(Duration(days: day, hours: 18)),
);

List<CgmReading> _night(int day, {int belowMinutes = 10}) => [
  for (var minute = 0; minute <= 420; minute += 5)
    CgmReading(
      source: CgmRecordSource.vendor,
      recordedAt: _start.add(Duration(days: day, hours: 11, minutes: minute)),
      valueMgdl: minute >= 180 && minute <= 180 + belowMinutes ? 64 : 90,
    ),
];

Widget _app(Widget child, {String language = 'en', double scale = 1}) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(language),
      theme: glanceTheme(scale == 1 ? Brightness.light : Brightness.dark),
      builder: (context, body) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: body!,
      ),
      home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [child]),
      ),
    );

void main() {
  test(
    'a pair uses confirmed samples in instant order and the journal policy',
    () {
      final readings = [..._readings(0, 36), ..._readings(1, 18)];
      final spike = readings.last.copyWith(valueMgdl: 300);
      final data = _data([
        ...readings.reversed,
        spike.copyWith(isDisplayProvisional: true),
        spike.copyWith(source: CgmRecordSource.raw),
        spike.copyWith(source: CgmRecordSource.calibration),
      ]);
      expect(
        ExperimentResults.canCompare(data: data, journal: _meals, pair: _pair),
        isTrue,
      );
      final result = assessTrial(data, _meals, _pair) as ComparableTrial;
      expect(result.first.postMeal.first.recordedAt, _start);
      expect(result.second.postMeal.length, 25);
      expect(result.difference, -18);
      expect(result.first.response.evidence.readingCount, 31);
      expect(result.second.response.evidence.excludedProvisionalSampleCount, 1);
    },
  );

  test(
    'missing, unqualified, incomplete and confounded comparisons are distinct',
    () {
      final a = _readings(0, 36);
      final b = _readings(1, 18);
      final data = _data([...a, ...b]);
      for (final journal in [
        [_meals.first],
        [_meals.first, _meals.last.copyWith(source: DataSource.appleHealth)],
        [..._meals, _meals.first],
        [_meals.first, _meal('b', 3)],
      ]) {
        expect(assessTrial(data, journal, _pair), TrialIssue.missing);
      }
      expect(
        assessTrial(data, [_meals.first, _meal('b', 0)], _pair),
        TrialIssue.separateDays,
      );
      expect(
        assessTrial(data, _meals, (first: 'b', second: 'a')),
        TrialIssue.separateDays,
      );
      expect(
        assessTrial(data, [..._meals, _meal('third', 0)], _pair),
        TrialIssue.overlap,
      );
      expect(
        assessTrial(
          _data([
            ...a,
            ...b,
          ], now: _start.add(const Duration(days: 1, minutes: 119))),
          _meals,
          _pair,
        ),
        TrialIssue.waiting,
      );
      for (final incomplete in [
        [...a, ...b, b.first],
        [...a, ...b]..removeRange(3, 7),
        [...a, ...b]..removeRange(42, 46),
        [...a, ...b.map((r) => r.copyWith(isDisplayProvisional: true))],
      ]) {
        expect(
          assessTrial(_data(incomplete), _meals, _pair),
          TrialIssue.sparse,
        );
      }
      final mixed = _data([
        ...a,
        ...b.map((r) => r.copyWith(source: CgmRecordSource.standard)),
      ]);
      expect(assessTrial(mixed, _meals, _pair), TrialIssue.sources);
    },
  );

  test(
    'repeat summary counts each matching pair once and rejects changed meals',
    () {
      final data = _data([
        ..._readings(0, 36),
        ..._readings(1, 18),
        ..._readings(-2, 22),
        ..._readings(-1, 25),
      ]);
      final latest = assessTrial(data, _meals, _pair) as ComparableTrial;
      final last = _meal('d', -1, '  rice  BOWL');
      List<double> summary(HealthEvent prior) => comparableDifferences(
        data,
        [..._meals, _meal('c', -2), prior],
        [_pair, _repeat, _repeat, (first: 'a', second: 'd')],
        latest,
      );
      expect(summary(last), [-18, 3]);
      expect(summary(_meal('d', -1, 'Toast')), [-18]);
      expect(
        summary(
          last.copyWith(
            payload: const MealPayload(
              description: 'Rice bowl',
              carbsGrams: 32,
            ),
          ),
        ),
        [-18],
      );
    },
  );

  test(
    'sleep requires distinct complete manual nights and sustained readings',
    () {
      final journal = [_sleep(0), _sleep(1)];
      final first = _night(0);
      final second = _night(1);
      bool pattern(List<CgmReading> samples, {List<HealthEvent>? events}) =>
          MorningReview.hasPattern(
            data: _data(samples),
            journal: events ?? journal,
          );
      expect(pattern([...first, ...second].reversed.toList()), isTrue);
      expect(pattern([...first, ..._night(1, belowMinutes: 5)]), isFalse);
      expect(pattern([...first, ...second, second.first]), isFalse);
      expect(pattern([...first, ...second]..removeRange(40, 44)), isFalse);
      expect(pattern([...first, ...second]..removeRange(0, 4)), isFalse);
      expect(pattern([...first, ...second]..removeRange(166, 170)), isFalse);
      expect(
        pattern([...first, ...second], events: [_sleep(0), _sleep(0)]),
        isFalse,
      );
      expect(
        pattern(
          [...first, ...second],
          events: [
            _sleep(0),
            _sleep(1).copyWith(source: DataSource.healthConnect),
          ],
        ),
        isFalse,
      );
      expect(
        pattern([
          ...first,
          ...second.map((r) => r.copyWith(isDisplayProvisional: true)),
        ]),
        isFalse,
      );
      final samples = [...first, ...second];
      expect(
        reviewSleep(
          _data(samples, now: _start.add(const Duration(days: 1))),
          journal,
        ),
        hasLength(1),
      );
      expect(
        reviewSleep(
          _data(samples, now: _start.add(const Duration(days: 20))),
          journal,
        ),
        isEmpty,
      );
      expect(
        MorningReview.hasPattern(
          data: _data(
            samples,
            preferences: const DisplayPreferences(targetLowMgdl: 62),
          ),
          journal: journal,
        ),
        isFalse,
      );
    },
  );

  test(
    'a dip needs ten minutes of confirmed readings at most five minutes apart',
    () {
      ReviewedNight review(List<CgmReading> samples) =>
          reviewSleep(_data(samples), [_sleep(0)]).single;

      // The night qualifies with gaps up to 15 minutes. The dip itself must
      // contain a denser run, even if the two endpoints are below range.
      expect(review(_night(0)).dip, isTrue);
      expect(review(_night(0)..removeAt(37)).dip, isFalse);
      final sparse = _night(0, belowMinutes: 15)..removeRange(37, 39);
      expect(review(sparse).dip, isFalse);
      expect(
        MorningReview.hasPattern(
          data: _data([...sparse, ..._night(1)]),
          journal: [_sleep(0), _sleep(1)],
        ),
        isFalse,
      );
      final irregular = _night(0);
      irregular[37] = irregular[37].copyWith(
        recordedAt: irregular[37].recordedAt!.add(const Duration(seconds: 1)),
      );
      expect(review(irregular).dip, isFalse);

      // An intervening provisional reading breaks the run, even when both
      // confirmed neighbors remain exactly five minutes apart.
      final samples = _night(0);
      final provisional = samples[36].copyWith(
        recordedAt: samples[36].recordedAt!.add(const Duration(minutes: 2)),
        isDisplayProvisional: true,
      );
      final interrupted = review([provisional, ...samples.reversed]);
      expect(interrupted.dip, isFalse);
      expect(interrupted.readings, isNot(contains(provisional)));
      expect(review([provisional, ..._night(0, belowMinutes: 15)]).dip, isTrue);
      final sameTime = samples[38].copyWith(isDisplayProvisional: true);
      expect(review([sameTime, ...samples]).dip, isFalse);
      expect(review([...samples, sameTime]).dip, isFalse);
    },
  );

  testWidgets('two nights sampled every ten minutes remain inconclusive', (
    tester,
  ) async {
    final journal = [_sleep(0), _sleep(1)];
    final samples = [
      for (final reading in [..._night(0), ..._night(1)])
        if (reading.recordedAt!.minute % 10 == 0)
          reading.copyWith(valueMgdl: 64),
    ];
    final data = _data(samples);
    expect(reviewSleep(data, journal), isEmpty);
    await tester.pumpWidget(_app(MorningReview(data: data, journal: journal)));
    expect(
      find.textContaining('Log sleep on at least two days'),
      findsOneWidget,
    );
    expect(find.textContaining('No repeated dips'), findsNothing);
    expect(find.text('0 / 2'), findsNothing);
  });

  testWidgets('sparse sleep does not imply an uneventful night', (
    tester,
  ) async {
    final entries = [_sleep(0), _sleep(1)];
    Widget review(List<CgmReading> readings) => MorningReview(
      data: _data(
        readings,
        preferences: const DisplayPreferences(calibrationOffset: 1),
      ),
      journal: entries,
    );
    await tester.pumpWidget(_app(review(_night(0))));
    expect(
      find.textContaining('Log sleep on at least two days'),
      findsOneWidget,
    );
    expect(find.textContaining('No repeated dips'), findsNothing);
    await tester.pumpWidget(
      _app(review([..._night(0), ..._night(1, belowMinutes: 0)])),
    );
    expect(find.textContaining('No repeated dips'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Display adjustment applied'), findsOneWidget);
    expect(find.byKey(const ValueKey('sleep-review-comparison')), findsNothing);
  });

  testWidgets(
    'comparison shows calibrated units and a signed difference, then removes stale results',
    (tester) async {
      final samples = [..._readings(0, 36), ..._readings(1, 18)];
      const prefs = DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationScale: 1.5,
        calibrationOffset: 1,
      );
      Widget result(List<HealthEvent> journal) => ExperimentResults(
        data: _data(samples, preferences: prefs),
        journal: journal,
        pairs: const [_pair],
        firstLabel: 'Usual routine',
        secondLabel: '10-minute walk',
      );
      await tester.pumpWidget(_app(result(_meals)));
      expect(find.text('+3.0 mmol/L'), findsOneWidget);
      expect(find.text('+1.5 mmol/L'), findsOneWidget);
      expect(find.text('−1.5 mmol/L'), findsOneWidget);
      expect(find.text('Display adjustment applied'), findsOneWidget);
      expect(samples.first.valueMgdl, 90);
      await tester.pumpWidget(_app(result([])));
      expect(find.textContaining('A meal is missing'), findsOneWidget);
      expect(find.textContaining('mmol/L'), findsNothing);
      await tester.pumpWidget(_app(result([..._meals, _meal('extra', 1)])));
      expect(find.textContaining('Another meal'), findsOneWidget);
      expect(find.textContaining('mmol/L'), findsNothing);
    },
  );

  testWidgets(
    'sleep review and meal results reflow with large text and translated units',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.reset);
      final sleep = MorningReview(
        data: _data([..._night(0), ..._night(1)]),
        journal: [_sleep(0), _sleep(1)],
      );
      await tester.pumpWidget(_app(sleep));
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.textContaining('Pressure on a sensor'), findsOneWidget);
      expect(find.text('64 mg/dL'), findsNWidgets(2));
      await tester.pumpWidget(_app(sleep, language: 'de', scale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final meal = ExperimentResults(
        data: _data(
          [..._readings(0, 36), ..._readings(1, 18)],
          preferences: const DisplayPreferences(unit: GlucoseUnit.mmolL),
        ),
        journal: _meals,
        pairs: const [_pair],
        firstLabel: 'Routine habituelle',
        secondLabel: 'Marche de 10 minutes',
      );
      await tester.pumpWidget(_app(meal, language: 'fr', scale: 2));
      await tester.pumpAndSettle();
      expect(find.text('−1,0 mmol/L'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
