import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<AppLocalizations> _open(
  WidgetTester tester,
  JournalController controller,
  DateTime peak, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) async {
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      theme: glanceTheme(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => IconButton(
            onPressed: () => showJournalQuickAdd(
              context,
              controller,
              peakTime: peak,
            ),
            icon: const Icon(Icons.add),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byIcon(Icons.add));
  return lookupAppLocalizations(locale);
}

void main() {
  testWidgets('peak add shows the prior date and never auto-saves Coffee', (
    tester,
  ) async {
    final peak = DateTime(2025, 3, 10, 0, 10, 17, 333);
    final expected = peak.toUtc().subtract(const Duration(minutes: 30));
    final controller = JournalController.sample(now: peak);
    final initial = controller.events;
    final l = await _open(tester, controller, peak);
    final context = tester.element(find.byType(BottomSheet));
    final local = expected.toLocal();
    final date = MaterialLocalizations.of(context).formatShortDate(local);
    final time = TimeOfDay.fromDateTime(local).format(context);
    expect(find.text('$date · $time'), findsOneWidget);
    expect(
      find.bySemanticsLabel(l.peakEventAt('$date · $time')),
      findsOneWidget,
    );
    expect(find.text(l.sampleBadge), findsOneWidget);
    expect(find.text(l.journalAddEvent), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(4));
    final selected = find.widgetWithText(
      ChoiceChip,
      '−${l.timeframeMinutesShort(30)}',
    );
    expect(tester.widget<ChoiceChip>(selected).selected, isTrue);
    expect(find.bySemanticsLabel(l.peakMinutesBefore(30)), findsOneWidget);
    await _tap(tester, find.text(l.journalCoffee));
    expect(controller.events, same(initial));
    expect(find.text(date), findsOneWidget);
    expect(find.text(time), findsOneWidget);
    await _tap(tester, find.byType(CloseButton));
    expect(controller.events, same(initial));
    await _tap(tester, find.byIcon(Icons.add));
    await _tap(tester, find.text(l.journalCoffee));
    await _tap(tester, find.text(l.save));
    final event = controller.events.singleWhere(
      (e) => JournalKind.of(e) == JournalKind.coffee,
    );
    expect(event.timestamp, expected);
    expect(event.source, DataSource.manual);
  });

  for (final minutes in [15, 60]) {
    testWidgets('the selected $minutes minute offset sets the interval end', (
      tester,
    ) async {
      final peak = DateTime.utc(2025, 3, 9, 7, 5);
      final expected = peak.subtract(Duration(minutes: minutes));
      final controller = JournalController(
        open: () async => InMemoryHealthRepository(),
      );
      final l = await _open(tester, controller, peak);
      expect(find.text(l.peakIntervalEndHint), findsNothing);
      await _tap(tester, find.text('−${l.timeframeMinutesShort(minutes)}'));
      final sleep = minutes == 60;
      await _tap(tester, find.text(sleep ? l.journalSleep : l.journalExercise));
      expect(find.byKey(const ValueKey('journalEndTime')), findsOneWidget);
      await _tap(tester, find.text(l.save));
      final event = controller.events.single;
      expect(journalEventEnd(event), expected);
      expect(
        event.timestamp,
        expected.subtract(Duration(minutes: sleep ? 480 : 30)),
      );
    });
  }

  testWidgets('at peak keeps an editable meal across a failed write', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final peak = DateTime.utc(2025, 1, 2, 6, 22);
    final store = _RetryStore();
    final controller = JournalController(open: () async => store);
    final l = await _open(
      tester,
      controller,
      peak,
      locale: const Locale('de'),
      scale: 1.7,
    );
    await _tap(tester, find.text(l.peakAtSelection));
    await _tap(tester, find.text(l.journalMeal));
    await _tap(tester, find.text(l.save));
    expect(find.text(l.journalSaveError), findsOneWidget);
    expect(controller.events, isEmpty);
    store.fail = false;
    await _tap(tester, find.text(l.save));
    expect(controller.events.single.timestamp, peak);
    expect(tester.takeException(), isNull);
  });
}

class _RetryStore extends InMemoryHealthRepository {
  bool fail = true;

  @override
  Future<void> upsertEvent(HealthEvent event) async {
    if (fail) throw StateError('write failed');
    await super.upsertEvent(event);
  }
}
