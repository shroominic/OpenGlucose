import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/journal/journal_event_list.dart';

final _anchor = DateTime(2025, 2, 4, 17);
final Finder _filter = find.byKey(const ValueKey('journal-filter'));
Finder _item(String kind) => find.byKey(ValueKey('journal-filter-$kind'));

Widget _app(JournalController controller, {bool chinese = false}) =>
    MaterialApp(
      theme: glanceTheme(chinese ? Brightness.dark : Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(chinese ? 'zh' : 'en'),
      home: Scaffold(body: JournalView(controller: controller)),
    );

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

JournalController _sample() {
  final controller = JournalController.sample(now: _anchor);
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  // Most cases need the filter with only a few entries.
  final usual = JournalEventList.filterFrom;
  setUp(() => JournalEventList.filterFrom = 2);
  tearDown(() => JournalEventList.filterFrom = usual);

  testWidgets('a short log needs no filter', (tester) async {
    JournalEventList.filterFrom = usual;
    await tester.pumpWidget(_app(_sample()));
    expect(_filter, findsNothing);
  });

  testWidgets('only present categories appear, and All restores the same log', (
    tester,
  ) async {
    final controller = _sample();
    final snapshot = controller.events;
    await tester.pumpWidget(_app(controller));
    expect(find.text('All events · 3'), findsOneWidget);
    expect(find.byTooltip('Filter by event type'), findsOneWidget);
    expect(tester.getSize(_filter).height, greaterThanOrEqualTo(44));
    await _tap(tester, _filter);
    expect(find.byType(MenuItemButton), findsNWidgets(4));
    expect(_item('coffee'), findsNothing);
    await _tap(tester, _item('meal'));
    expect(find.text('Meal · 1'), findsOneWidget);
    expect(find.text('Exercise'), findsNothing);
    expect(find.text('Sleep'), findsNothing);
    await _tap(tester, find.text('Meal'));
    expect(find.byType(BottomSheet), findsOneWidget);
    await _tap(tester, find.byType(CloseButton));
    expect(find.text('Meal · 1'), findsOneWidget);
    await _tap(tester, _filter);
    expect(
      find.descendant(
        of: _item('meal'),
        matching: find.byIcon(Icons.check_rounded),
      ),
      findsOneWidget,
    );
    await _tap(tester, _item('all'));
    expect(find.text('All events · 3'), findsOneWidget);
    expect(find.text('Exercise'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(controller.events, same(snapshot));
  });

  testWidgets('Log keeps coffee separate and restores All after deletion', (
    tester,
  ) async {
    final controller = _sample();
    final coffee = JournalKind.coffee.create(start: _anchor);
    await controller.save(coffee);
    await tester.pumpWidget(_app(controller));
    await _tap(tester, _filter);
    await _tap(tester, _item('coffee'));
    expect(find.text('Coffee · 1'), findsOneWidget);
    expect(find.text('Meal'), findsNothing);
    await _tap(tester, find.text('Coffee'));
    await _tap(tester, find.text('Delete'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    expect(find.text('All events · 3'), findsOneWidget);
    expect(find.text('Meal'), findsOneWidget);
    expect(controller.events, isNot(contains(coffee)));
    await _tap(tester, _filter);
    expect(_item('coffee'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(_filter, findsOneWidget);
  });

  testWidgets(
    'matching additions and edits keep the filter, other kinds reset it',
    (
      tester,
    ) async {
      final controller = _sample();
      await tester.pumpWidget(_app(controller));
      await _tap(tester, _filter);
      await _tap(tester, _item('meal'));
      final meal = JournalKind.meal.create(start: _anchor);
      await controller.save(meal);
      await tester.pumpAndSettle();
      expect(find.text('Meal · 2'), findsOneWidget);
      expect(find.text('Meal'), findsNWidgets(2));
      await controller.save(
        meal.copyWith(
          timestamp: _anchor.subtract(const Duration(days: 1)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meal · 2'), findsOneWidget);
      expect(find.text('Mon, Feb 3'), findsOneWidget);
      expect(find.text('Tue, Feb 4'), findsOneWidget);
      await controller.save(
        JournalKind.note.create(start: _anchor, text: 'sample'),
      );
      await tester.pumpAndSettle();
      expect(find.text('All events · 5'), findsOneWidget);
      expect(find.text('Note'), findsOneWidget);
    },
  );

  testWidgets('imported events stay outside the list, count and options', (
    tester,
  ) async {
    final store = InMemoryHealthRepository();
    final controller = JournalController(open: () async => store);
    addTearDown(controller.dispose);
    await store.upsertEvents([
      for (final source in [DataSource.appleHealth, DataSource.healthConnect])
        JournalKind.meal.create(start: _anchor).copyWith(source: source),
    ]);
    await controller.load();
    await tester.pumpWidget(_app(controller));
    expect(find.text('No events yet'), findsOneWidget);
    expect(_filter, findsNothing);
    final note = JournalKind.note.create(start: _anchor, text: 'sample');
    await controller.save(note);
    await tester.pumpAndSettle();
    expect(find.text('Note'), findsOneWidget);
    expect(_filter, findsNothing);
    final mood = JournalKind.mood.create(start: _anchor, text: 'sample');
    await controller.save(mood);
    await tester.pumpAndSettle();
    expect(find.text('All events · 2'), findsOneWidget);
    await _tap(tester, _filter);
    expect(_item('meal'), findsNothing);
    await _tap(tester, _item('mood'));
    expect(find.text('Mood · 1'), findsOneWidget);
    expect(find.text('Note'), findsNothing);
    await controller.delete(mood);
    await tester.pumpAndSettle();
    expect(find.text('Note'), findsOneWidget);
    expect(_filter, findsNothing);
    await controller.delete(note);
    await tester.pumpAndSettle();
    expect(find.text('No events yet'), findsOneWidget);
    expect((await store.queryEvents()).length, 2);
  });

  testWidgets(
    'the menu scrolls on short screens and supports large Chinese text',
    (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 340);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = _sample();
      for (final kind in [
        JournalKind.coffee,
        JournalKind.note,
        JournalKind.mood,
      ]) {
        await controller.save(kind.create(start: _anchor, text: 'sample'));
      }
      await tester.pumpWidget(_app(controller, chinese: true));
      expect(find.byTooltip('按事件类型筛选'), findsOneWidget);
      await _tap(tester, _filter);
      await _tap(tester, _item('note'));
      expect(find.text('备注 · 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1100, 700);
      await tester.pumpAndSettle();
      await _tap(tester, _filter);
      await _tap(tester, _item('all'));
      expect(find.text('全部事件 · 6'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
