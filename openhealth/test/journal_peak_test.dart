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
  DateTime at,
  JournalKind kind, {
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
            onPressed: () => showJournalEditor(
              context,
              controller,
              kind,
              anchor: at,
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
  testWidgets('an earlier event shows its own date and never auto-saves', (
    tester,
  ) async {
    final at = DateTime(2025, 3, 9, 23, 40, 17, 333);
    final controller = JournalController.sample(now: at);
    final initial = controller.events;
    final l = await _open(tester, controller, at, JournalKind.coffee);
    final context = tester.element(find.byType(BottomSheet));
    final date = MaterialLocalizations.of(context).formatShortDate(at);
    expect(find.text(date), findsOneWidget);
    expect(
      find.text(TimeOfDay.fromDateTime(at).format(context)),
      findsOneWidget,
    );
    expect(find.text(l.journalSample), findsOneWidget);
    await _tap(tester, find.byType(CloseButton));
    expect(controller.events, same(initial));
    await _tap(tester, find.byIcon(Icons.add));
    await _tap(tester, find.text(l.save));
    final event = controller.events.singleWhere(
      (e) => JournalKind.of(e) == JournalKind.coffee,
    );
    expect(event.timestamp, at.toUtc());
    expect(event.source, DataSource.manual);
  });

  for (final (kind, minutes) in [
    (JournalKind.exercise, 30),
    (JournalKind.sleep, 480),
  ]) {
    testWidgets('the chosen time ends a new ${kind.name}', (tester) async {
      final at = DateTime.utc(2025, 3, 9, 7, 5);
      final controller = JournalController(
        open: () async => InMemoryHealthRepository(),
      );
      final l = await _open(tester, controller, at, kind);
      expect(find.byKey(const ValueKey('journalEndTime')), findsOneWidget);
      await _tap(tester, find.text(l.save));
      final event = controller.events.single;
      expect(journalEventEnd(event), at);
      expect(event.timestamp, at.subtract(Duration(minutes: minutes)));
    });
  }

  testWidgets('an editable meal survives a failed write', (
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
      JournalKind.meal,
      locale: const Locale('de'),
      scale: 1.7,
    );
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
