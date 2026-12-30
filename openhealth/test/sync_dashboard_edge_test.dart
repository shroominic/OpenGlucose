import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/fasting/fasting.dart';
import 'package:openglucose/src/fasting/fasting_controller.dart';
import 'package:openglucose/src/fasting/fasting_view.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_navigation.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/messaging/message_controller.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 2, 5, 11);
const _ready = CgmSessionSnapshot(
  stage: CgmSyncStage.ready,
  sensor: MockScenarioCatalog.sensor,
  capabilities: CgmCapabilities(supportsHistory: true),
  sessionInfo: CgmSessionInfo(elapsedMinutes: 3000),
  statusText: '',
);

CgmReading _sample(int ago, {bool provisional = false}) => CgmReading(
  source: CgmRecordSource.vendor,
  recordedAt: _now.subtract(Duration(minutes: ago)),
  sensorMinute: 3000 - ago,
  valueMgdl: 95 + ago % 17,
  isDisplayProvisional: provisional,
);

void _phone(WidgetTester tester, {double scale = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(750, 1334);
  tester.view.display.size = tester.view.physicalSize;
  tester.view.padding = const FakeViewPadding(top: 40);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

Widget _screen(
  CgmSessionSnapshot snapshot, {
  CgmReading? latest,
  DateTime? now,
}) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(
    body: SafeArea(
      child: GlanceDashboard(
        sample: true,
        clock: now ?? _now,
        preferences: const DisplayPreferences(),
        snapshot: snapshot,
        latest: latest,
        readings: snapshot.history,
      ),
    ),
  ),
);

final Finder _chart = find.byType(CgmDashboardChart);
final Finder _readout = find.byType(GlanceReadout);
final Finder _number = find.byKey(const ValueKey('glanceReading'));
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

class _DemoController extends CgmAppController {
  _DemoController(SharedPreferences preferences)
    : super(preferences: preferences, driver: DemoCgmDriver());

  final refreshes = <bool>[];

  @override
  Future<void> ensureFreshData({bool force = false}) {
    refreshes.add(force);
    return super.ensureFreshData(force: force);
  }
}

Future<_DemoController> _launch(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final controller = _DemoController(prefs);
  await controller.initialize();
  final ready = Completer<OpenGlucoseStartup>();
  final export = HealthExportController(
    preferences: prefs,
    writesAllowed: false,
  )..initialize();
  final messages = MessageController(preferences: prefs, messages: const []);
  addTearDown(export.dispose);
  addTearDown(messages.dispose);
  await tester.pumpWidget(OpenGlucoseBootstrap(start: () => ready.future));
  await tester.pump(const Duration(milliseconds: 250));
  expect(find.byType(GlanceMark), findsOneWidget);
  expect(
    Theme.of(tester.element(find.byType(GlanceMark))).brightness,
    Brightness.dark,
  );
  ready.complete((
    controller: controller,
    preferences: prefs,
    healthExport: export,
    messages: messages,
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
  expect(find.text('Welcome to OpenGlucose'), findsOneWidget);
  final next = find.byKey(const ValueKey('onboardingPrimaryButton'));
  for (var i = 0; i < 4; i++) {
    if (i == 2) {
      await tester.ensureVisible(find.byType(RangeSlider));
      await tester.pumpAndSettle();
      final thumbs = find.semantics.byPredicate(
        (node) => node.flagsCollection.isSlider,
      );
      expect(thumbs.evaluate().map((node) => node.value), [
        '70 mg/dL',
        '120 mg/dL',
      ]);
    }
    expect(next.hitTestable(), findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
  expect(prefs.getBool('openHealth.onboarding.completed'), isTrue);
  expect(find.byType(GlanceDashboard), findsOneWidget);
  expect(Theme.of(tester.element(_readout)).brightness, Brightness.dark);
  return controller;
}

void main() {
  testWidgets(
    'dark iPhone launch and onboarding hand off to the live demo, even at large text',
    (tester) async {
      _phone(tester, scale: 2);
      final controller = await _launch(tester);
      expect(find.text('DEMO DATA — NOT REAL GLUCOSE'), findsOneWidget);
      expect(tester.widget<GlanceReadout>(_readout).latest, isNotNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.pump(const Duration(seconds: 45));
      expect(controller.refreshes, [false]);
      for (final scenario in MockScenario.values) {
        controller.applyMockScenario(scenario);
        await tester.pumpAndSettle();
        if (scenario == MockScenario.multiSensorHistory) {
          bool previous(CgmReading point) => (point.sensorMinute ?? 0) < 0;
          expect(controller.visibleHistory.where(previous), isEmpty);
          expect(controller.readingsForTrends().where(previous), hasLength(48));
        }
        expect(tester.takeException(), isNull, reason: scenario.name);
        final frozen = {
          MockScenario.disconnected,
          MockScenario.expired,
          MockScenario.error,
          MockScenario.signalLoss,
          MockScenario.warmup,
        }.contains(scenario);
        final readout = tester.widget<GlanceReadout>(_readout);
        expect(readout.latest == null, frozen, reason: scenario.name);
        if (frozen) {
          expect(find.byKey(const ValueKey('glanceRangeMark')), findsNothing);
        }
        controller.refreshes.clear();
        final change = tester.binding.handleAppLifecycleStateChanged;
        change(AppLifecycleState.inactive);
        change(AppLifecycleState.hidden);
        change(AppLifecycleState.paused);
        await tester.pump(const Duration(seconds: 90));
        expect(controller.refreshes, isEmpty);
        change(AppLifecycleState.hidden);
        change(AppLifecycleState.inactive);
        change(AppLifecycleState.resumed);
        expect(controller.refreshes, [true]);
        await tester.pumpAndSettle();
        expect(
          tester.widget<GlanceReadout>(_readout).latest == null,
          frozen,
          reason: scenario.name,
        );
      }
      tester.view.physicalSize = const Size(1334, 750);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('glance-log')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: _ios,
  );

  testWidgets(
    'a screen reader can inspect provisional history and return to waiting',
    (tester) async {
      _phone(tester);
      final first = _sample(301, provisional: true);
      final last = _sample(296, provisional: true);
      final waiting = _ready.copyWith(
        history: [first, last],
        latestReading: last,
      );
      await tester.pumpWidget(_screen(waiting));
      expect(_number, findsNothing);
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(tester.widget<CgmDashboardChart>(_chart).initialHours, 6);
      final slider = find.semantics.byLabel('Glucose history');
      tester.semantics.decrease(slider);
      await tester.pump();
      expect(tester.widget<GlanceReadout>(_readout).selected, same(first));
      expect(find.text('History · Provisional'), findsOneWidget);
      expect(find.byKey(const ValueKey('glanceRangeMark')), findsNothing);
      // A partial page can bring the latest history inside the 3h window.
      // Keep the older point visible until the user leaves the selection.
      final recent = _sample(90, provisional: true);
      final updated = waiting.copyWith(
        history: [first, last, recent],
        latestReading: recent,
      );
      await tester.pumpWidget(_screen(updated));
      await tester.pump();
      expect(tester.widget<CgmDashboardChart>(_chart).initialHours, 6);
      expect(tester.widget<GlanceReadout>(_readout).selected, same(first));
      tester.semantics.increase(slider);
      await tester.pump();
      expect(tester.widget<GlanceReadout>(_readout).selected, same(last));
      await tester.tap(find.text('Back to latest'));
      await tester.pump();
      expect(_number, findsNothing);
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(tester.widget<CgmDashboardChart>(_chart).muted, isTrue);
      expect(tester.widget<CgmDashboardChart>(_chart).initialHours, 3);
      final live = _sample(0);
      await tester.pumpWidget(
        _screen(
          updated.copyWith(
            history: [...updated.history, live],
            latestReading: live,
          ),
          latest: live,
        ),
      );
      expect(tester.widget<CgmDashboardChart>(_chart).initialHours, 3);
      expect(tester.widget<CgmDashboardChart>(_chart).muted, isFalse);
      expect(find.text('In range'), findsOneWidget);
    },
    variant: _ios,
  );

  testWidgets('the sync announcement excludes the historical value', (
    tester,
  ) async {
    _phone(tester);
    final stale = _sample(16);
    final waiting = _ready.copyWith(
      history: [stale],
      latestReading: stale,
      historySync: const CgmHistorySyncState(
        inProgress: true,
        storedCount: 1,
        totalAvailable: 4,
      ),
    );
    await tester.pumpWidget(_screen(waiting));
    final regions = find.semantics.byPredicate(
      (node) => node.flagsCollection.isLiveRegion,
    );
    expect(regions, findsOne);
    final region = regions.evaluate().single;
    expect(region.label, contains('Syncing'));
    expect(region.label, contains('Stale'));
    expect(region.label, isNot(contains('mg/dL')));
    expect(region.label, isNot(contains('Glucose history')));
    expect(_number, findsNothing);
  }, variant: _ios);

  testWidgets(
    'an open fasting sheet ignores range checks but responds to backfill and expiry',
    (tester) async {
      _phone(tester);
      final plan = await _fastingPlan();
      final live = _sample(0);
      final ready = _ready.copyWith(history: [live], latestReading: live);
      Future<void> show(CgmSessionSnapshot session, {DateTime? now}) async {
        await tester.pumpWidget(
          FastingScope(
            controller: plan,
            child: _screen(session, latest: live, now: now),
          ),
        );
        await tester.pump();
      }

      await show(ready);
      await tester.tap(find.byType(FastingPill));
      await tester.pumpAndSettle();
      final unavailable = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Glucose unavailable'),
      );
      final check = CgmHistorySyncState(inProgress: true, lastSyncAt: _now);
      for (final sync in [
        check,
        check.copyWith(startIndex: 3001, targetIndex: 3000),
      ]) {
        await show(ready.copyWith(historySync: sync));
        expect(find.text('In range'), findsOneWidget);
        expect(find.text('Syncing'), findsNothing);
        expect(unavailable, findsNothing);
        expect(tester.widget<CgmDashboardChart>(_chart).muted, isFalse);
      }
      await show(
        ready.copyWith(
          historySync: check.copyWith(startIndex: 3000, targetIndex: 3000),
        ),
      );
      expect(find.text('Syncing'), findsOneWidget);
      expect(unavailable, findsOneWidget);
      expect(tester.widget<CgmDashboardChart>(_chart).muted, isTrue);
      final expires = _now.add(const Duration(minutes: 10));
      await show(ready, now: expires.subtract(const Duration(microseconds: 1)));
      expect(unavailable, findsNothing);
      await show(ready, now: expires);
      expect(unavailable, findsOneWidget);
      expect(find.text('Stale'), findsOneWidget);
      expect(tester.widget<CgmDashboardChart>(_chart).muted, isTrue);
      expect(find.byType(FastingPill), findsNothing);
      final edit = find.byKey(const ValueKey('fasting-edit'));
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.byType(FastingPlanEditor), findsOneWidget);
    },
    variant: _ios,
  );

  testWidgets(
    'a newer provisional point cannot restore fasting during a confirmed low',
    (tester) async {
      _phone(tester);
      final plan = await _fastingPlan();
      final live = _sample(1).copyWith(
        source: CgmRecordSource.broadcast,
        valueMgdl: 65,
      );
      final pending = _sample(0, provisional: true);
      final session = _ready.copyWith(
        history: [live, pending],
        latestReading: pending,
      );
      await tester.pumpWidget(
        FastingScope(
          controller: plan,
          child: _screen(session, latest: live),
        ),
      );
      await tester.pump();
      expect(find.text('Below range'), findsOneWidget);
      expect(find.byType(FastingPill), findsNothing);
    },
    variant: _ios,
  );
}

Future<FastingController> _fastingPlan() async {
  SharedPreferences.setMockInitialValues({
    FastingController.storageKey: const FastingPlan(enabled: true).encode(),
  });
  final plan = FastingController(await SharedPreferences.getInstance());
  addTearDown(plan.dispose);
  return plan;
}
