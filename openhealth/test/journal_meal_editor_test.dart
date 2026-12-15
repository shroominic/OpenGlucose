import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/persistence/sqflite_health_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _anchor = DateTime.utc(2025, 4, 15, 11, 30);

Finder _field(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String value) async {
  final field = _field(key);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<JournalController> _open(
  WidgetTester tester, {
  HealthEvent? meal,
  Locale locale = const Locale('en'),
  double scale = 1,
  InMemoryHealthRepository? store,
}) async {
  final controller = JournalController(
    open: () async => store ?? InMemoryHealthRepository(),
  );
  addTearDown(controller.dispose);
  await controller.load();
  if (meal != null) await controller.save(meal);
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
        body: JournalView(controller: controller),
        floatingActionButton: Builder(
          builder: (context) => IconButton(
            onPressed: () => showJournalQuickAdd(
              context,
              controller,
              timestamp: _anchor,
            ),
            icon: const Icon(Icons.add),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _add(WidgetTester tester) async {
  await _tap(tester, find.byIcon(Icons.add));
  await _tap(
    tester,
    find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byIcon(Icons.restaurant_rounded),
    ),
  );
}

class _UnavailableStore extends InMemoryHealthRepository {
  bool fail = true;

  @override
  Future<void> upsertEvent(HealthEvent event) async {
    if (fail) throw StateError('store offline');
    return super.upsertEvent(event);
  }
}

void main() {
  testWidgets('an optional meal can be cancelled or saved with time alone', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _add(tester);
    await _enter(tester, 'mealName', 'Discard');
    await _tap(tester, find.byType(CloseButton));
    expect(controller.events, isEmpty);
    await _add(tester);
    await _tap(tester, find.text('Save'));
    expect(controller.events.single.timestamp, _anchor);
    expect(controller.events.single.payload, isNull);
    expect(controller.events.single.tags, isEmpty);
    expect(find.text('Meal'), findsOneWidget);
  });

  testWidgets('rich meal saves optional zero, macros and favorite locally', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _add(tester);
    await _enter(tester, 'mealName', '  Apple oats  ');
    await _enter(tester, 'mealCalories', '285');
    await _enter(tester, 'mealCarbs', '30.5');
    await _enter(tester, 'mealProtein', '12,75');
    await _enter(tester, 'mealFat', '0');
    await _tap(tester, _field('mealFavorite'));
    await _tap(tester, find.text('Save'));
    expect(find.text('Apple oats'), findsOneWidget);
    expect(
      find.textContaining(
        '285 kcal · Carbs 30.5 g · Protein 12.75 g · Fat 0 g',
      ),
      findsOneWidget,
    );
    final event = controller.events.single;
    expect(event.tags, [favoriteMealTag]);
    expect(event.source, DataSource.manual);
    final saved = event.payload! as MealPayload;
    expect(saved.description, 'Apple oats');
    expect(saved.caloriesKcal, 285);
    expect(saved.carbsGrams, 30.5);
    expect(saved.proteinGrams, 12.75);
    expect(saved.fatGrams, 0);
    await _tap(tester, find.text('Apple oats'));
    expect(find.text('12.75'), findsOneWidget);
    await _enter(tester, 'mealProtein', '');
    await _tap(tester, _field('mealFavorite'));
    await _tap(tester, find.text('Save'));
    final updated = controller.events.single;
    expect(updated.id, event.id);
    expect(updated.tags, isEmpty);
    expect((updated.payload! as MealPayload).proteinGrams, isNull);
    expect((updated.payload! as MealPayload).fatGrams, 0);
  });

  testWidgets('invalid amounts block saving, failed writes retain the draft', (
    tester,
  ) async {
    final store = _UnavailableStore();
    final controller = await _open(tester, store: store);
    await _add(tester);
    for (final amount in ['-2', 'NaN', '1e3', '3,5.2', '8 2', '9' * 400]) {
      await _enter(tester, 'mealCarbs', amount);
      expect(find.text('Enter a number of 0 or more.'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      expect(button.onPressed, isNull);
    }
    await _enter(tester, 'mealCarbs', ',5');
    await _tap(tester, find.text('Save'));
    expect(controller.events, isEmpty);
    expect(find.text('Could not save the event. Try again.'), findsOneWidget);
    store.fail = false;
    await _tap(tester, find.text('Save'));
    expect((controller.events.single.payload! as MealPayload).carbsGrams, 0.5);
  });

  testWidgets('clearing legacy nutrition retains unrelated tags and identity', (
    tester,
  ) async {
    final original = JournalKind.meal
        .create(start: _anchor)
        .copyWith(
          payload: const MealPayload(description: 'Soup', proteinGrams: 16),
          tags: const ['lunch', favoriteMealTag],
        );
    final controller = await _open(tester, meal: original);
    await _tap(tester, find.text('Soup'));
    await _enter(tester, 'mealName', '');
    await _enter(tester, 'mealProtein', '');
    await _tap(tester, find.text('Save'));
    final updated = controller.events.single;
    expect(updated.id, original.id);
    expect(updated.tags, ['lunch']);
    expect(updated.payload, isNull);
    expect(updated.timestamp, original.timestamp);
  });

  for (final language in ['en', 'de', 'fr', 'es', 'zh']) {
    testWidgets('meal fields reflow and show local decimals in $language', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final locale = Locale(language);
      final l = lookupAppLocalizations(locale);
      final comma = {'de', 'fr', 'es'}.contains(language);
      final controller = await _open(tester, locale: locale, scale: 1.7);
      await _add(tester);
      expect(find.text(l.mealName), findsOneWidget);
      await _enter(tester, 'mealFat', comma ? '2,25' : '2.25');
      await _tap(tester, find.text(l.save));
      expect(find.textContaining(comma ? '2,25 g' : '2.25 g'), findsOneWidget);
      await _tap(tester, find.text(l.journalMeal));
      expect(find.text(comma ? '2,25' : '2.25'), findsOneWidget);
      expect((controller.events.single.payload! as MealPayload).fatGrams, 2.25);
      expect(tester.takeException(), isNull);
    });
  }

  test('the existing SQLite event codec retains nutrition and tags', () async {
    sqfliteFfiInit();
    final store = SqfliteHealthRepository(
      path: inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
    await store.init();
    addTearDown(store.close);
    final meal = JournalKind.meal
        .create(start: _anchor)
        .copyWith(
          payload: const MealPayload(
            description: 'Pear toast',
            caloriesKcal: 294,
            carbsGrams: 42.75,
            proteinGrams: 13,
            fatGrams: 9,
          ),
          tags: const ['lunch', favoriteMealTag],
        );
    await store.upsertEvent(meal);
    expect((await store.getEvent(meal.id))?.toJson(), meal.toJson());
  });
}
