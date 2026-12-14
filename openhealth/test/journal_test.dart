import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/persistence/sqflite_health_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final start = DateTime.utc(2025, 1, 1, 23, 15);
  final end = DateTime.utc(2025, 1, 2, 7, 30);

  test('intervals preserve exact UTC bounds and overnight dates', () {
    for (final kind in [JournalKind.sleep, JournalKind.exercise]) {
      final event = kind.create(start: start.toLocal(), end: end.toLocal());
      final decoded = HealthEvent.fromJson(event.toJson());
      expect(decoded.timestamp, start);
      expect(journalEventEnd(decoded), end);
      expect(JournalKind.of(decoded), kind);
      expect(() => kind.create(start: start, end: start), throwsArgumentError);
      expect(() => kind.create(start: end, end: start), throwsArgumentError);
      expect(() => kind.create(start: start), throwsArgumentError);
    }
    expect(journalEventEnd(JournalKind.coffee.create(start: start)), isNull);
    expect(
      () => JournalKind.note.create(start: start, text: ' '),
      throwsArgumentError,
    );
  });

  test(
    'SQLite reload, edit, and deletion preserve an overlapping entry',
    () async {
      sqfliteFfiInit();
      final store = SqfliteHealthRepository(
        path: inMemoryDatabasePath,
        databaseFactory: databaseFactoryFfi,
      );
      final controller = JournalController(
        open: () async {
          await store.init();
          return store;
        },
      );
      addTearDown(controller.dispose);
      await controller.load();
      final sleep = JournalKind.sleep.create(start: start, end: end);
      final exercise = JournalKind.exercise.create(
        start: start.subtract(const Duration(minutes: 20)),
        end: start.add(const Duration(minutes: 10)),
      );
      expect(await controller.save(sleep), isTrue);
      expect(await controller.save(exercise), isTrue);
      await controller.load();
      expect(controller.events.map((e) => e.id), [sleep.id, exercise.id]);
      expect(journalEventEnd(controller.events.first), end);
      final newEnd = end.add(const Duration(minutes: 3));
      final updated = JournalKind.sleep.create(
        id: sleep.id,
        start: start,
        end: newEnd,
      );
      expect(await controller.save(updated), isTrue);
      expect(journalEventEnd((await store.getEvent(sleep.id))!), newEnd);
      expect(controller.events, hasLength(2));
      expect(await controller.delete(updated), isTrue);
      expect(await controller.delete(updated), isFalse);
      await controller.load();
      expect(controller.events.single.id, exercise.id);
      expect(
        journalEventEnd(controller.events.single),
        journalEventEnd(exercise),
      );
    },
  );

  test('sample changes never reach storage or the next preview', () async {
    final sample = JournalController.sample(now: end);
    final fresh = JournalController.sample(now: end);
    addTearDown(sample.dispose);
    addTearDown(fresh.dispose);
    expect(sample.isSample, isTrue);
    expect(sample.ready, isTrue);
    expect(
      sample.events.where((e) => journalEventEnd(e) != null),
      hasLength(2),
    );
    expect(
      await sample.save(JournalKind.note.create(start: end, text: 'test')),
      isTrue,
    );
    expect(sample.events, hasLength(4));
    expect(fresh.events, hasLength(3));
    expect(fresh.events.any((e) => e.payload is NotePayload), isFalse);
  });

  test(
    'storage failure blocks writes, supports retry and keeps committed data',
    () async {
      final store = _FailingStore();
      var tries = 0;
      final controller = JournalController(
        open: () async {
          if (tries++ == 0) throw StateError('unavailable');
          return store;
        },
      );
      addTearDown(controller.dispose);
      final meal = JournalKind.meal.create(start: start);
      await controller.load();
      expect(controller.loadFailed, isTrue);
      expect(await controller.save(meal), isFalse);
      await controller.load();
      expect(controller.loadFailed, isFalse);
      expect(await controller.save(meal), isTrue);
      store.failWrites = true;
      expect(await controller.delete(meal), isFalse);
      expect(
        await controller.save(JournalKind.coffee.create(start: end)),
        isFalse,
      );
      expect(controller.events.single.id, meal.id);
    },
  );

  test(
    'disposing while a repository opens closes it without publishing',
    () async {
      final opening = Completer<HealthRepository>();
      final store = _FailingStore();
      final controller = JournalController(open: () => opening.future);
      final load = controller.load();
      controller.dispose();
      opening.complete(store);
      await load;
      expect(store.closed, isTrue);
    },
  );

  testWidgets('quick add, edit, cancel deletion and confirm deletion', (
    tester,
  ) async {
    final controller = JournalController(
      open: () async => InMemoryHealthRepository(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    await tester.pumpWidget(_app(controller, end));
    expect(find.text('No events yet'), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.add));
    await _tap(tester, find.text('Note'));
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextFormField), 'example');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save'));
    final id = controller.events.single.id;
    await _tap(tester, find.text('Note'));
    await tester.enterText(find.byType(TextFormField), 'updated');
    await _tap(tester, find.text('Save'));
    expect(controller.events.single.id, id);
    expect((controller.events.single.payload! as NotePayload).text, 'updated');
    await _tap(tester, find.text('Note'));
    await _tap(tester, find.text('Delete'));
    await _tap(tester, find.text('Cancel'));
    expect(controller.events, hasLength(1));
    await _tap(tester, find.text('Delete'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    expect(controller.events, isEmpty);
  });

  testWidgets('sleep picker saves both dates across midnight', (tester) async {
    final controller = JournalController(
      open: () async => InMemoryHealthRepository(),
    );
    addTearDown(controller.dispose);
    await controller.load();
    final morning = DateTime(2025, 2, 12, 6);
    await tester.pumpWidget(_app(controller, morning));
    await _tap(tester, find.byIcon(Icons.add));
    await _tap(tester, find.text('Sleep'));
    for (final key in [
      'journalStartDate',
      'journalStartTime',
      'journalEndDate',
      'journalEndTime',
    ]) {
      expect(find.byKey(ValueKey(key)), findsOneWidget);
    }
    await _tap(tester, find.text('Save'));
    final event = controller.events.single;
    expect(journalEventEnd(event), morning.toUtc());
    expect(event.timestamp, morning.subtract(const Duration(hours: 8)).toUtc());
    expect(event.timestamp.toLocal().day, 11);
  });

  testWidgets(
    'sample quick-add handles Chinese, large text and disabled colors',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = JournalController.sample(now: end);
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(controller, end, chinese: true));
      await tester.pumpAndSettle();
      expect(find.text('运动'), findsOneWidget);
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.directions_run_rounded),
      );
      expect(icon.color, isNull);
      await _tap(tester, find.byIcon(Icons.add));
      expect(find.text('添加事件'), findsOneWidget);
      expect(find.textContaining('仅供演示'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _app(
  JournalController controller,
  DateTime anchor, {
  bool chinese = false,
}) {
  return MaterialApp(
    theme: glanceTheme(chinese ? Brightness.dark : Brightness.light),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: Locale(chinese ? 'zh' : 'en'),
    builder: (context, child) => MediaQuery.withClampedTextScaling(
      minScaleFactor: chinese ? 1.6 : 1,
      child: child!,
    ),
    home: Scaffold(
      body: JournalView(controller: controller, eventColors: !chinese),
      floatingActionButton: Builder(
        builder: (context) => IconButton(
          onPressed: () => showJournalQuickAdd(
            context,
            controller,
            timestamp: anchor,
            eventColors: !chinese,
          ),
          icon: const Icon(Icons.add),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _FailingStore extends InMemoryHealthRepository {
  bool failWrites = false;
  bool closed = false;

  @override
  Future<void> upsertEvent(HealthEvent event) {
    if (failWrites) throw StateError('write failed');
    return super.upsertEvent(event);
  }

  @override
  Future<void> deleteEvent(String id) {
    if (failWrites) throw StateError('delete failed');
    return super.deleteEvent(id);
  }

  @override
  Future<void> close() async {
    closed = true;
    await super.close();
  }
}
