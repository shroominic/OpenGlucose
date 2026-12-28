import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/experiments/experiment_controller.dart';
import 'package:openglucose/src/experiments/experiment_labels.dart';
import 'package:openglucose/src/experiments/experiments_page.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/journal/meal_glucose.dart';

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  final first = DateTime(2026, 1, 1, 12);
  final second = DateTime(2026, 1, 2, 12);
  final a = JournalKind.meal.create(start: first);
  final b = JournalKind.meal.create(start: second);
  final pill = find.byKey(const ValueKey('experiment-pill'));
  late JournalController journal;
  late ExperimentController controller;

  setUp(() async {
    journal = JournalController.sample(now: second);
    controller = ExperimentController(journal);
    await controller.load();
  });

  tearDown(() {
    controller.dispose();
    journal.dispose();
  });

  Widget shortcut(DateTime Function() clock) => _app(
    Scaffold(
      body: ExperimentPill(
        run: controller.current!,
        controller: controller,
        clock: clock,
        open: () {},
      ),
    ),
  );

  Widget page(DateTime Function() clock, {bool openActive = false}) => _app(
    ExperimentsPage(
      controller: controller,
      openActive: openActive,
      data: () => MealGlucoseData(
        now: clock(),
        preferences: const DisplayPreferences(),
        readings: const [],
      ),
      updates: journal,
      canShowChart: () => false,
    ),
  );

  testWidgets('Now and Resume respect both meal time gates', (tester) async {
    await controller.begin(ExperimentKind.order, first);
    await controller.saveMeal(a, first);
    for (final view in [shortcut, page]) {
      await tester.pumpWidget(view(() => first));
      expect(find.textContaining('Come back on another day'), findsOneWidget);
      expect(find.text('Log second meal'), findsNothing);
    }
    await tester.pumpWidget(shortcut(() => second));
    expect(find.text('Log second meal'), findsOneWidget);
    await controller.saveMeal(b, second);
    final ready = second.add(const Duration(hours: 2));
    for (final view in [shortcut, page]) {
      await tester.pumpWidget(
        view(() => ready.subtract(const Duration(seconds: 1))),
      );
      expect(find.textContaining('Check again two hours'), findsOneWidget);
      expect(find.text('View comparison'), findsNothing);
      await tester.pumpWidget(view(() => ready));
      expect(find.text('View comparison'), findsOneWidget);
    }
    await journal.delete(a);
    await tester.pumpWidget(shortcut(() => ready));
    expect(pill, findsNothing);
    await tester.pumpWidget(page(() => ready));
    expect(find.text('View comparison'), findsNothing);
    expect(find.text('In progress'), findsNothing);
    expect(find.text('Details'), findsOneWidget);
  });

  testWidgets('elapsed time uses the clock, then hides expired activity', (
    tester,
  ) async {
    await controller.begin(ExperimentKind.walk, first);
    await controller.saveMeal(a, first);
    await controller.saveMeal(b, second);
    await controller.start(second);
    var now = second;
    await tester.pumpWidget(shortcut(() => now));
    expect(find.text('Finish and log · 00:00'), findsOneWidget);
    now = second.add(const Duration(minutes: 8, seconds: 12));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Finish and log · 08:12'), findsOneWidget);
    now = second.add(const Duration(minutes: 121));
    await tester.pumpWidget(shortcut(() => now));
    expect(pill, findsNothing);
    await tester.pumpWidget(page(() => now));
    expect(find.text('In progress'), findsNothing);
    expect(find.text('Finish and log'), findsNothing);
    expect(find.textContaining('outside the planned time'), findsOneWidget);
  });

  testWidgets('without a chart the timer stays on the activity screen', (
    tester,
  ) async {
    await controller.begin(ExperimentKind.squats, first);
    await controller.saveMeal(a, first);
    var now = second;
    await tester.pumpWidget(page(() => now, openActive: true));
    final button = find.byKey(const ValueKey('experiment-activity'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Finish and log'), findsOneWidget);
    now = second.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:20'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Log second meal'), findsOneWidget);
    now = now.add(const Duration(minutes: 31));
    await tester.pumpWidget(shortcut(() => now));
    expect(pill, findsNothing);
  });
}
