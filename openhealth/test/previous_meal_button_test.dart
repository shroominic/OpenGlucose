import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';

final _anchor = DateTime(2025, 5, 7, 12, 21);
const _payload = MealPayload(
  description: 'Oats with berries',
  carbsGrams: 45.5,
  proteinGrams: 12,
  fatGrams: 9,
  caloriesKcal: 320,
);
final _original = HealthEvent(
  id: 'original',
  type: HealthEventType.meal,
  timestamp: _anchor.subtract(const Duration(days: 3)).toUtc(),
  payload: _payload,
  tags: const ['breakfast', favoriteMealTag],
);

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _field(WidgetTester tester, String name) =>
    tester.widget<TextFormField>(_key(name)).controller!.text;

Future<JournalController> _open(
  WidgetTester tester,
  List<HealthEvent> events, {
  String language = 'en',
  double scale = 1,
}) async {
  final repository = InMemoryHealthRepository();
  await repository.upsertEvents(events);
  final controller = JournalController(open: () async => repository);
  addTearDown(controller.dispose);
  await controller.load();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(language),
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
            icon: const Icon(Icons.add),
            onPressed: () => showJournalMealEditor(
              context,
              controller,
              anchor: _anchor,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byIcon(Icons.add));
  return controller;
}

void main() {
  testWidgets('copies only editable fields to a new meal at the chosen time', (
    tester,
  ) async {
    final original = _original.toJson();
    final controller = await _open(tester, [_original]);
    await _tap(tester, _key('copyPreviousMeal'));
    await _tap(tester, find.text('Oats with berries'));
    expect(_field(tester, 'mealName'), 'Oats with berries');
    expect(_field(tester, 'mealCarbs'), '45.5');
    expect(_field(tester, 'mealProtein'), '12');
    expect(_field(tester, 'mealFat'), '9');
    expect(_field(tester, 'mealCalories'), '320');
    expect(controller.events.single.toJson(), original);
    await tester.enterText(_key('mealName'), 'Oats with banana');
    await tester.enterText(_key('mealCarbs'), '47');
    await _tap(tester, find.text('Save'));
    await controller.load();
    expect(controller.events, hasLength(2));
    expect(controller.events.last.toJson(), original);
    final copy = controller.events.first;
    expect(copy.id, isNot(_original.id));
    expect(copy.source, DataSource.manual);
    expect(copy.timestamp, _anchor.toUtc());
    expect(copy.tags, isEmpty);
    expect(copy.payload!.toJson(), {
      ..._payload.toJson(),
      'description': 'Oats with banana',
      'carbsGrams': 47,
    });
  });

  testWidgets('cancelling the picker or the filled draft makes no changes', (
    tester,
  ) async {
    final controller = await _open(tester, [_original]);
    await tester.enterText(_key('mealName'), 'Unsaved draft');
    await _tap(tester, _key('copyPreviousMeal'));
    await _tap(tester, find.byType(CloseButton).last);
    expect(_field(tester, 'mealName'), 'Unsaved draft');
    await _tap(tester, _key('copyPreviousMeal'));
    await _tap(tester, find.text('Oats with berries'));
    await _tap(tester, find.byType(CloseButton));
    await controller.load();
    expect(controller.events.single.toJson(), _original.toJson());
  });

  testWidgets('prioritizes favorites, sorts by recency, and searches by name', (
    tester,
  ) async {
    final controller = await _open(tester, [
      _original,
      for (final (day, name) in [(1, 'Salad'), (2, 'Porridge')])
        _original.copyWith(
          id: name,
          payload: MealPayload(description: name),
          tags: const [],
          timestamp: _anchor.subtract(Duration(days: day)).toUtc(),
        ),
    ]);
    await _tap(tester, _key('copyPreviousMeal'));
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Favorites'), lessThan(top('Oats with berries')));
    expect(top('Oats with berries'), lessThan(top('Recent meals')));
    expect(top('Salad'), lessThan(top('Porridge')));
    final search = _key('searchPreviousMeals');
    await tester.enterText(search, ' missing ');
    await tester.pumpAndSettle();
    expect(find.text('No matching meals'), findsOneWidget);
    await tester.enterText(search, ' oAtS ');
    await tester.pumpAndSettle();
    expect(find.text('Salad'), findsNothing);
    expect(find.text('Oats with berries'), findsOneWidget);
    await controller.delete(_original);
    await tester.pumpAndSettle();
    expect(find.text('Oats with berries'), findsNothing);
    expect(find.text('No matching meals'), findsOneWidget);
  });

  testWidgets('skips plain markers, coffee, blank and imported meals', (
    tester,
  ) async {
    await _open(tester, [
      JournalKind.meal.create(start: _anchor),
      JournalKind.coffee.create(start: _anchor).copyWith(payload: _payload),
      _original.copyWith(
        id: 'blank',
        payload: const MealPayload(description: ' '),
      ),
      _original.copyWith(id: 'apple', source: DataSource.appleHealth),
      _original.copyWith(id: 'android', source: DataSource.healthConnect),
    ]);
    expect(_key('copyPreviousMeal'), findsNothing);
  });

  testWidgets(
    'zero amounts replace draft fields while missing amounts stay blank',
    (
      tester,
    ) async {
      final source = _original.copyWith(
        payload: const MealPayload(caloriesKcal: 0),
      );
      final controller = await _open(tester, [source]);
      await tester.enterText(_key('mealName'), 'Earlier draft');
      await tester.enterText(_key('mealProtein'), '9');
      await _tap(tester, _key('copyPreviousMeal'));
      await _tap(tester, find.textContaining('0 kcal'));
      expect(_field(tester, 'mealCalories'), '0');
      expect(_field(tester, 'mealName'), isEmpty);
      expect(_field(tester, 'mealProtein'), isEmpty);
      await _tap(tester, find.text('Save'));
      expect(
        controller.events.first.payload!.toJson(),
        source.payload!.toJson(),
      );
    },
  );

  testWidgets('copies nutrition without a name, with large localized text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _open(
      tester,
      [
        _original.copyWith(payload: const MealPayload(fatGrams: 7.5)),
      ],
      language: 'de',
      scale: 1.8,
    );
    await _tap(tester, _key('copyPreviousMeal'));
    expect(find.text('Frühere Mahlzeiten'), findsOneWidget);
    await _tap(tester, find.textContaining('7,5 g'));
    expect(_field(tester, 'mealFat'), '7,5');
    expect(_field(tester, 'mealName'), isEmpty);
    expect(_field(tester, 'mealCalories'), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
