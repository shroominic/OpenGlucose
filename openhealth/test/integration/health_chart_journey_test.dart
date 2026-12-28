import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/health_chart_scope.dart';
import 'package:openglucose/src/health_chart.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/integrations_settings_pane.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 2, 2, 10);
final List<CgmReading> _history = [
  for (var i = 180; i >= 0; i -= 5)
    CgmReading(
      valueMgdl: 105 + (i % 35) * .3,
      recordedAt: _now.subtract(Duration(minutes: i)),
      source: CgmRecordSource.vendor,
    ),
];

class _Reader implements HealthChartReader {
  final requests = <HealthChartKind>[];
  final queries = <HealthChartKind>[];
  bool hasSleep = true;
  bool stallNext = false;
  bool opened = false;
  @override
  DataSource get source => defaultTargetPlatform == TargetPlatform.android
      ? DataSource.healthConnect
      : DataSource.appleHealth;

  @override
  Future<bool> openSettings() async => opened = true;

  @override
  Future<void> cancel(HealthChartKind kind) async {}

  @override
  bool get isSupported => true;

  @override
  Future<bool> authorize(HealthChartKind kind) async {
    requests.add(kind);
    if (stallNext) {
      stallNext = false;
      throw PlatformException(code: 'authorization_timeout');
    }
    return true;
  }

  @override
  Future<List<HealthChartSample>> read(
    HealthChartKind kind, {
    required DateTime start,
    required DateTime end,
  }) async {
    queries.add(kind);
    if (kind == HealthChartKind.sleep && !hasSleep) return [];
    if (kind == HealthChartKind.nutrition) {
      final time = end.subtract(const Duration(minutes: 85));
      return [
        for (final item in [
          ('calories', 326.0),
          ('carbs', 42.5),
          ('protein', 14.0),
        ])
          HealthChartSample(
            start: time,
            end: time,
            food: 'Oatmeal',
            metric: item.$1,
            value: item.$2,
          ),
      ];
    }
    if (kind == HealthChartKind.activeEnergy) {
      return [
        HealthChartSample(
          start: end.subtract(const Duration(hours: 1)),
          end: end,
          metric: kind.name,
          value: 157,
        ),
      ];
    }
    if (kind == HealthChartKind.sleep) {
      return [
        // The duplicate and overlap must not inflate the total or add a badge.
        for (final (from, to) in [
          (175, 150),
          (145, 120),
          (118, 110),
          (175, 150),
          (142, 124),
        ])
          HealthChartSample(
            start: end.subtract(Duration(minutes: from)),
            end: end.subtract(Duration(minutes: to)),
          ),
      ];
    }
    return [
      HealthChartSample(
        start: end.subtract(const Duration(minutes: 45)),
        end: end.subtract(const Duration(minutes: 15)),
      ),
    ];
  }
}

void main() {
  testWidgets(
    'independent consent adds read-only periods and removes inaccessible data',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final reader = _Reader();
      final health = HealthChartController(
        preferences: prefs,
        readsAllowed: true,
        reader: reader,
        clock: () => _now,
      )..initialize();
      final design = DesignController(prefs);
      final controller = CgmAppController(
        preferences: prefs,
        driver: DemoCgmDriver(),
      );
      final export = HealthExportController(
        preferences: prefs,
        writesAllowed: false,
      )..initialize();
      addTearDown(() {
        health.dispose();
        design.dispose();
        controller.dispose();
        export.dispose();
      });
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        HealthChartScope(
          controller: health,
          child: DesignScope(
            controller: design,
            child: MaterialApp(
              navigatorKey: navigator,
              theme: glanceTheme(Brightness.light),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: GlanceDashboard(
                  sample: false,
                  clock: _now,
                  preferences: const DisplayPreferences(),
                  readings: _history,
                  latest: _history.last,
                  onSettings: () => navigator.currentState!.push<bool>(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(),
                        body: IntegrationsSettingsPane(
                          controller: controller,
                          healthExport: export,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      CgmDashboardChart chart() =>
          tester.widget<CgmDashboardChart>(find.byType(CgmDashboardChart));
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final sleep = find.byKey(const ValueKey('health-chart-sleep'));
      final workout = find.byKey(const ValueKey('health-chart-workout'));
      expect(chart().events, isEmpty);
      await tap(find.byTooltip('Settings'));
      expect(reader.requests, isEmpty);
      expect(reader.queries, isEmpty);
      final setup = find.text('Samsung Health & Galaxy Watch');
      if (reader.source == DataSource.healthConnect) {
        await tap(setup);
        expect(
          find.textContaining('Samsung Health → Settings'),
          findsOneWidget,
        );
        expect(reader.requests, isEmpty);
        await tap(setup);
      } else {
        expect(setup, findsNothing);
      }
      await tap(sleep);
      expect(reader.requests, [HealthChartKind.sleep]);
      expect(reader.queries, [HealthChartKind.sleep]);
      await tap(workout);
      const periods = [HealthChartKind.sleep, HealthChartKind.workout];
      expect(reader.requests, periods);
      expect(reader.queries, periods);
      expect(export.enabled, isFalse);
      final nutrition = find.byKey(const ValueKey('health-chart-nutrition'));
      reader.stallNext = true;
      await tap(nutrition);
      expect(
        find.textContaining('permission request timed out'),
        findsOneWidget,
      );
      expect(tester.widget<SwitchListTile>(nutrition).onChanged, isNotNull);
      expect(reader.queries, periods);
      expect(health.enabled(HealthChartKind.nutrition), isFalse);
      expect(reader.requests, [...periods, HealthChartKind.nutrition]);
      await tap(nutrition);
      const requested = [
        ...periods,
        HealthChartKind.nutrition,
        HealthChartKind.nutrition,
      ];
      expect(reader.requests, requested);
      final android = reader.source == DataSource.healthConnect;
      final source = android ? 'Health Connect' : 'Apple Health';
      if (android) {
        expect(find.text('Glucose export'), findsNothing);
        await tap(find.text('Open Health Connect'));
        expect(reader.opened, isTrue);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(chart().events, hasLength(3));
      expect(chart().events.every(isHealthChartEvent), isTrue);
      expect(chart().events.map((e) => e.source), everyElement(reader.source));
      await tap(find.text('Activities · 2'));
      final rows = find.byType(JournalEventRow);
      expect(rows, findsNWidgets(2));
      expect(
        find.descendant(of: rows, matching: find.textContaining('58 minutes')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: rows, matching: find.textContaining('Oatmeal')),
        findsNothing,
      );
      expect(
        find.descendant(of: rows, matching: find.textContaining('$source ·')),
        findsNWidgets(2),
      );
      await tap(rows.first);
      expect(find.text('Exercise · $source'), findsOneWidget);
      expect(find.textContaining('Read only.'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      for (final event in chart().events.where(
        (e) => journalEventEnd(e) != null,
      )) {
        expect(
          find.byKey(ValueKey(('chart-period', event.id))),
          findsOneWidget,
        );
      }
      await tap(find.byIcon(Icons.restaurant_rounded));
      expect(find.text('Oatmeal · $source'), findsOneWidget);
      expect(find.text('Calories eaten'), findsOneWidget);
      expect(find.text('326 kcal'), findsOneWidget);
      expect(find.text('42.5 g'), findsOneWidget);
      expect(find.text('14 g'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      final rest = chart().events.singleWhere(
        (e) => JournalKind.of(e) == JournalKind.sleep,
      );
      final moon = find.byIcon(Icons.bedtime_outlined);
      expect(moon, findsOneWidget);
      final band = find.byKey(ValueKey(('chart-period', rest.id)));
      expect(
        tester.getCenter(moon).dx,
        closeTo(tester.getCenter(band).dx, 0.1),
      );
      expect(
        find.byTooltip(RegExp('Sleep $source 58 minutes')),
        findsOneWidget,
      );
      // The painted duration bar has a larger, shared hit target above it.
      await tester.tapAt(tester.getCenter(band));
      await tester.pumpAndSettle();
      expect(find.text('Sleep · $source'), findsOneWidget);
      expect(find.text('58m'), findsOneWidget);
      expect(find.text('Gaps · 7m'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Gaps · 7 minutes')), findsOneWidget);
      final timeline = find.byKey(const ValueKey('sleep-timeline'));
      final size = tester.getSize(timeline);
      Rect segment(int start, int end) => Rect.fromLTRB(
        size.width * (start / 65),
        0,
        size.width * (end / 65),
        size.height,
      );
      expect(
        timeline,
        paints
          ..rect(rect: segment(0, 25))
          ..rect(rect: segment(30, 55))
          ..rect(rect: segment(57, 65)),
      );
      expect(find.textContaining('Read only.'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Save'), findsNothing);

      // A deleted or newly inaccessible record must disappear even while open.
      reader.hasSleep = false;
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(find.text('Sleep · $source'), findsNothing);
      expect(timeline, findsNothing);
      expect(find.textContaining('No accessible data'), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(chart().events.map(JournalKind.of), [
        JournalKind.exercise,
        JournalKind.meal,
      ]);
      expect(find.text('Activities · 1'), findsOneWidget);
      await design.save(design.value.copyWith(showEvents: false));
      await tester.pumpAndSettle();
      expect(chart().events, isEmpty);
      expect(find.byKey(const ValueKey('healthActivities')), findsNothing);
      await tap(find.byTooltip('Settings'));
      expect(find.textContaining('Show events on chart'), findsOneWidget);
      await tap(find.text('Refresh chart'));
      const selected = [...periods, HealthChartKind.nutrition];
      expect(reader.queries, [...selected, ...selected, ...selected]);
      await tap(find.text('Movement & energy'));
      final energy = find.byKey(const ValueKey('health-chart-activeEnergy'));
      await tap(energy);
      await tap(find.text('View records'));
      expect(find.textContaining('Calories eaten 326 kcal'), findsOneWidget);
      await tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Active calories'),
        ),
      );
      expect(find.text('157 kcal'), findsOneWidget);
      expect(find.text('Total for this time period.'), findsOneWidget);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await tap(energy);
      await tap(nutrition);
      await tap(workout);
      await tap(sleep);
      expect(health.events, isEmpty);
      expect(reader.requests, [...requested, HealthChartKind.activeEnergy]);
      expect(prefs.getKeys().map(prefs.get).join(), isNot(contains('Oatmeal')));
      expect(prefs.getKeys().where((k) => k.contains('journal')), isEmpty);
      expect(prefs.getKeys().where((k) => k.contains('healthExport')), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    tags: 'integration',
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'large Chinese settings keep consent usable and sample mode hides reads',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final reader = _Reader();
      final health = HealthChartController(
        preferences: prefs,
        readsAllowed: true,
        reader: reader,
        clock: () => _now,
      )..initialize();
      final controller = CgmAppController(
        preferences: prefs,
        driver: DemoCgmDriver(),
      );
      final export = HealthExportController(
        preferences: prefs,
        writesAllowed: false,
      )..initialize();
      addTearDown(() {
        health.dispose();
        controller.dispose();
        export.dispose();
      });
      await tester.pumpWidget(
        HealthChartScope(
          controller: health,
          child: MaterialApp(
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: IntegrationsSettingsPane(
                  controller: controller,
                  healthExport: export,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('在图表上显示'), findsOneWidget);
      await tester.ensureVisible(find.text('体能训练'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('体能训练'));
      await tester.pumpAndSettle();
      expect(reader.queries, [HealthChartKind.workout]);
      expect(health.events, hasLength(1));
      health.setSampleMode(sample: true);
      await tester.pumpAndSettle();
      expect(find.text('在图表上显示'), findsNothing);
      expect(health.events, isEmpty);
      await tester.pump(const Duration(minutes: 6));
      expect(reader.queries, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
    tags: 'integration',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
