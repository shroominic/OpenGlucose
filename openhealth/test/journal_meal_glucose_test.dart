import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/journal/meal_glucose.dart';
import 'package:openglucose/src/sample_dashboard_screen.dart';

final _at = DateTime(2025, 2, 10, 23, 45);
final DateTime _now = _at.add(const Duration(hours: 2));
final HealthEvent _meal = JournalKind.meal
    .create(start: _at, id: 'meal')
    .copyWith(
      payload: const MealPayload(carbsGrams: 50),
      tags: const ['lunch'],
    );
final Finder _card = find.byKey(const ValueKey('meal-glucose'));

List<CgmReading> _samples({double peak = 126}) => [
  for (var minute = -30; minute <= 120; minute += 5)
    CgmReading(
      recordedAt: _at.add(Duration(minutes: minute)),
      source: CgmRecordSource.vendor,
      valueMgdl: minute < 0
          ? 90
          : minute == 35
          ? peak
          : 85,
    ),
];

Widget _app(Widget home, {bool chinese = false}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: Locale(chinese ? 'zh' : 'en'),
  theme: glanceTheme(chinese ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(chinese ? 1.8 : 1),
    ),
    child: child!,
  ),
  home: home,
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

MealGlucoseData _data(
  List<CgmReading> samples, {
  DateTime? now,
  DisplayPreferences preferences = const DisplayPreferences(),
}) => MealGlucoseData(
  readings: samples,
  preferences: preferences,
  now: now ?? _now,
);

Future<void> _showCard(
  WidgetTester tester,
  MealGlucoseData data, {
  List<HealthEvent>? journal,
}) async {
  final card = data.detailsFor(_meal, journal ?? [_meal]);
  await tester.pumpWidget(_app(Scaffold(body: card)));
  await tester.pumpAndSettle();
  expect(_card, findsOneWidget);
}

void main() {
  testWidgets('Now and Log open the same completed sample observation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SampleDashboardScreen(
          preferences: const DisplayPreferences(),
          now: _now,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.byIcon(Icons.restaurant_rounded));
    expect(_card, findsOneWidget);
    expect(find.textContaining('Sample only'), findsOneWidget);
    expect(find.text('31 readings'), findsOneWidget);
    final metrics = find.descendant(
      of: _card,
      matching: find.textContaining('mg/dL'),
    );
    final values = tester
        .widgetList<Text>(metrics)
        .map((widget) => widget.data)
        .toList();
    await _tap(tester, find.byType(CloseButton));
    await _tap(tester, find.byKey(const ValueKey('glance-log')));
    await _tap(tester, find.text('Meal'));
    expect(_card, findsOneWidget);
    expect(find.text('Peak time'), findsOneWidget);
    expect(
      tester.widgetList<Text>(metrics).map((t) => t.data),
      values,
    );
    expect(
      find.text('Timing alone cannot show what caused a change.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual meal preserves its data and matches display adjustment', (
    tester,
  ) async {
    final controller = JournalController(
      open: () async => InMemoryHealthRepository(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    await controller.save(_meal);
    final samples = _samples();
    final data = _data(
      samples,
      preferences: const DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationOffset: 18,
      ),
    );
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: JournalView(controller: controller, mealGlucose: data),
        ),
      ),
    );
    await _tap(tester, find.text('Meal'));
    expect(find.textContaining('Display adjustment applied'), findsOneWidget);
    expect(find.text('6.0 mmol/L'), findsOneWidget);
    expect(find.text('8.0 mmol/L'), findsOneWidget);
    expect(find.text('+2.0 mmol/L'), findsOneWidget);
    final local = MaterialLocalizations.of(tester.element(_card));
    final nextDay = local.formatShortDate(_now);
    expect(find.textContaining('$nextDay · '), findsOneWidget);
    expect(find.textContaining('Sample only'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('journalStartDate')));
    await _tap(tester, find.text('9'));
    await _tap(tester, find.text('OK'));
    expect(_card, findsNothing);
    await _tap(tester, find.text('Save'));
    final saved = controller.events.single;
    expect(saved.timestamp.toLocal().day, 9);
    expect(saved.id, _meal.id);
    expect(saved.payload, same(_meal.payload));
    expect(saved.tags, _meal.tags);
    expect(samples.first.valueMgdl, 90);
  });

  testWidgets('pending and sparse windows withhold all metrics', (
    tester,
  ) async {
    await _showCard(
      tester,
      _data(_samples(), now: _now.subtract(const Duration(seconds: 1))),
    );
    expect(find.textContaining('Check again'), findsOneWidget);
    expect(find.textContaining('mg/dL'), findsNothing);
    for (final samples in [
      <CgmReading>[],
      _samples()..removeRange(2, 6),
      _samples()..removeRange(10, 14),
      _samples()..add(_samples().first),
      _samples()
        ..[8] = _samples()[8].copyWith(source: CgmRecordSource.standard),
      _samples().map((r) => r.copyWith(isDisplayProvisional: true)).toList(),
    ]) {
      await _showCard(tester, _data(samples));
      expect(find.textContaining('confirmed readings'), findsOneWidget);
      expect(find.textContaining('mg/dL'), findsNothing);
      expect(find.text('Peak time'), findsNothing);
    }
  });

  testWidgets(
    'excludes diagnostic and provisional samples, flags nearby meals',
    (
      tester,
    ) async {
      final samples = _samples(peak: 89.9);
      final diagnostic = samples.first.copyWith(valueMgdl: 500);
      final data = _data([
        ...samples,
        diagnostic.copyWith(source: CgmRecordSource.raw),
        diagnostic.copyWith(source: CgmRecordSource.calibration),
        diagnostic.copyWith(isDisplayProvisional: true),
      ]);
      await _showCard(
        tester,
        data,
        journal: [
          _meal,
          JournalKind.meal.create(start: _now),
        ],
      );
      expect(find.text('31 readings'), findsOneWidget);
      expect(find.text('0 mg/dL'), findsOneWidget);
      expect(find.textContaining('Another meal'), findsOneWidget);
      await _showCard(
        tester,
        _data(_samples(peak: 87)),
        journal: [
          _meal,
          JournalKind.coffee.create(start: _now),
        ],
      );
      expect(find.text('−3 mg/dL'), findsOneWidget);
      expect(find.textContaining('Another meal'), findsNothing);
    },
  );

  test('only saved local meals can display observations', () {
    final data = _data(_samples());
    expect(data.detailsFor(_meal, []), isNull);
    for (final event in [
      JournalKind.coffee.create(start: _at),
      JournalKind.note.create(start: _at, text: 'sample'),
      _meal.copyWith(source: DataSource.appleHealth),
      _meal.copyWith(source: DataSource.healthConnect),
      _meal.copyWith(timestamp: _now.add(const Duration(minutes: 1))),
    ]) {
      expect(data.detailsFor(event, [event]), isNull);
    }
  });

  testWidgets('Chinese meal details reflow at large text on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.reset);
    final controller = JournalController.sample(
      now: _at.add(const Duration(minutes: 130)),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: JournalView(
            controller: controller,
            mealGlucose: _data(_samples()),
          ),
        ),
        chinese: true,
      ),
    );
    await _tap(tester, find.text('用餐'));
    expect(find.text('本餐前后的葡萄糖'), findsOneWidget);
    expect(find.text('+36 mg/dL'), findsOneWidget);
    await tester.ensureVisible(find.text('仅凭时间先后无法判断变化的原因。'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
