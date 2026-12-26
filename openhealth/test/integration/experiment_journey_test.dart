import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/experiments/experiment_controller.dart';
import 'package:openglucose/src/experiments/experiment_preferences.dart';
import 'package:openglucose/src/experiments/experiment_reminder.dart';
import 'package:openglucose/src/experiments/experiments_page.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _anchor = DateTime(2025, 5, 20, 12);
Finder _key(String id) => find.byKey(ValueKey(id));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

HealthEvent _lunch(int day) => JournalKind.meal
    .create(
      start: _anchor.subtract(Duration(days: day)),
    )
    .copyWith(payload: const MealPayload(description: 'Rice bowl'));

Future<ExperimentPreferences> _dashboard(
  WidgetTester tester, {
  bool enabled = true,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  const channel = MethodChannel(ExperimentReminder.channelName);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (call) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
  SharedPreferences.setMockInitialValues({
    ExperimentPreferences.storageKey: enabled,
  });
  final preferences = ExperimentPreferences(
    await SharedPreferences.getInstance(),
  );
  addTearDown(preferences.dispose);
  final values = [
    for (var minute = 3 * 24 * 60; minute >= 0; minute -= 5)
      CgmReading(
        valueMgdl: 94 + ((minute % 60) - 30).abs() * .35,
        recordedAt: _anchor.subtract(Duration(minutes: minute)),
        source: CgmRecordSource.vendor,
      ),
  ];
  await tester.pumpWidget(
    ExperimentScope(
      controller: preferences,
      child: MaterialApp(
        theme: glanceTheme(Brightness.light),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SafeArea(
            child: GlanceDashboard(
              preferences: const DisplayPreferences(),
              sample: true,
              clock: _anchor,
              readings: values,
              latest: values.last,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, _key('glance-trends'));
  return preferences;
}

void main() {
  testWidgets('opt-in reveals Trends entry and one resumable plan', (
    tester,
  ) async {
    final prefs = await _dashboard(tester, enabled: false);
    expect(_key('trends-experiments'), findsNothing);
    await prefs.save(enabled: true);
    await tester.pumpAndSettle();
    await _tap(tester, _key('trends-experiments'));
    await _tap(tester, _key('experiment-order'));
    await _tap(tester, _key('experiment-begin'));
    await _tap(tester, _key('experiment-log'));
    await tester.enterText(_key('mealName'), 'Rice bowl');
    await _tap(tester, find.text('Save'));
    expect(find.textContaining('Come back on another day'), findsOneWidget);
    await _tap(tester, find.text('Keep for later'));
    expect(_key('experiment-pill'), findsOneWidget);
    await prefs.save(enabled: false);
    await tester.pumpAndSettle();
    expect(_key('experiment-pill'), findsNothing);
    await prefs.save(enabled: true);
    await tester.pumpAndSettle();
    await _tap(tester, _key('experiment-pill'));
    await _tap(tester, find.text('Stop experiment'));
    await _tap(tester, find.text('Stop experiment').last);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_key('experiment-pill'), findsNothing);
    await _tap(tester, _key('glance-log'));
    expect(find.text('Rice bowl'), findsOneWidget);
  });

  testWidgets(
    'confirmed prior lunch leads to one live marker then one saved walk',
    (tester) async {
      await _dashboard(tester);
      await _tap(tester, _key('trends-experiments'));
      final page = tester.widget<ExperimentsPage>(find.byType(ExperimentsPage));
      final journal = page.controller.journal;
      await journal.save(_lunch(1));
      await journal.save(_lunch(2));
      await tester.pumpAndSettle();
      expect(find.textContaining('logged this meal'), findsOneWidget);
      await _tap(tester, _key('experiment-walk'));
      expect(
        tester.widget<FilledButton>(_key('experiment-begin')).onPressed,
        isNull,
      );
      await _tap(tester, _key('experiment-confirm'));
      await _tap(tester, _key('experiment-begin'));
      expect(find.byType(SwitchListTile), findsNothing);
      await _tap(tester, _key('experiment-log'));
      expect(find.text('Rice bowl'), findsOneWidget);
      await _tap(tester, find.text('Save'));
      final entries = journal.events.length;
      await _tap(tester, _key('experiment-activity'));
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(
        chart.events.where((e) => e.id == ExperimentController.liveId),
        hasLength(1),
      );
      expect(journal.events, hasLength(entries));
      await _tap(tester, _key('experiment-pill'));
      await _tap(tester, _key('experiment-activity'));
      expect(journal.events, hasLength(entries + 1));
      expect(
        journal.events.where((e) => e.tags.contains(ExperimentKind.walk.tag)),
        hasLength(1),
      );
      expect(find.textContaining('Check again two hours'), findsOneWidget);
      await _tap(tester, _key('experiment-done'));
      expect(
        tester
            .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
            .events
            .any((e) => e.id == ExperimentController.liveId),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
