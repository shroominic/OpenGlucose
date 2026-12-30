import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:openglucose/src/sample_dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A future quick-add opens the time editor. Keep the sample safely in the
// past in every time zone so this test exercises the one-tap save path.
final _now = DateTime(2025, 2, 4, 17, 15);
final Finder _sidebar = find.byKey(const ValueKey('glance-sidebar'));
final Finder _bottom = find.byKey(const ValueKey('glance-bottom-navigation'));
final Finder _periods = find.byType(GlanceSegments<int>);

Widget _app({Widget? home, Locale locale = const Locale('en')}) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  locale: locale,
  home:
      home ??
      SampleDashboardScreen(preferences: const DisplayPreferences(), now: _now),
);

void _screen(WidgetTester tester, Size size, {Size? display}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.display.size = (display ?? size) * 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

void _checkSidebar(
  WidgetTester tester,
  Size size, [
  List<int> hours = const [3, 6, 12, 24],
]) {
  expect(_bottom, findsNothing);
  final nav = tester.getRect(_sidebar);
  final controls = tester.getRect(_periods);
  expect(nav.left, 0);
  expect(nav.height, size.height);
  expect(controls.left, greaterThan(nav.right));
  expect(controls.bottom, lessThan(size.height));
  for (final hour in hours) {
    expect(find.text('${hour}h').hitTestable(), findsOneWidget);
  }
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'Trends is accessible from an empty scan and returns to Now',
    (tester) async {
      _screen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: GlanceDashboard(
              sample: true,
              clock: _now,
              readings: const [],
              latest: null,
              preferences: const DisplayPreferences(),
              scan: (_) => const Text('Scan view'),
            ),
          ),
        ),
      );
      expect(find.text('Scan view'), findsOneWidget);
      final trends = find.byKey(const ValueKey('glance-trends'));
      expect(tester.widget<InkWell>(trends).onTap, isNotNull);
      await tester.tap(trends);
      await tester.pumpAndSettle();
      expect(find.text('0 / 288'), findsOneWidget);
      expect(find.text('Scan view'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('glance-now')));
      await tester.pumpAndSettle();
      expect(find.text('Scan view'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'All survives a tab change and resets on a new chart default or sensor',
    (tester) async {
      _screen(tester, const Size(1024, 768));
      SharedPreferences.setMockInitialValues({});
      final design = DesignController(await SharedPreferences.getInstance());
      addTearDown(design.dispose);
      final session = MockScenarioCatalog(
        clock: () => _now,
      ).buildSnapshot(MockScenario.activeNormal);
      final data = [
        CgmReading(
          source: CgmRecordSource.vendor,
          recordedAt: _now.subtract(const Duration(days: 9)),
          valueMgdl: 105,
        ),
        ...session.history,
      ];
      Widget app(CgmSessionSnapshot? snapshot) => DesignScope(
        controller: design,
        child: _app(
          home: Scaffold(
            body: GlanceDashboard(
              sample: true,
              clock: _now,
              readings: data,
              snapshot: snapshot,
              latest: data.last,
              preferences: const DisplayPreferences(),
            ),
          ),
        ),
      );
      int period() => tester.widget<GlanceSegments<int>>(_periods).selected;
      await tester.pumpWidget(app(session));
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('glance-log')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('glance-now')));
      await tester.pumpAndSettle();
      expect(period(), 0);
      await design.save(design.value.copyWith(hours: 6));
      await tester.pumpAndSettle();
      expect(period(), 360);
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      expect(period(), 7 * 1440);
      await tester.pumpWidget(app(null));
      await tester.pumpAndSettle();
      expect(period(), 360);
    },
  );

  testWidgets(
    'Now and Trends restore independent periods after opening Log',
    (tester) async {
      _screen(tester, const Size(390, 844));
      await tester.pumpWidget(_app());
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('24h'));
      await tap(find.byKey(const ValueKey('glance-trends')));
      await tap(find.text('7d'));
      await tap(find.byKey(const ValueKey('glance-log')));
      await tap(find.byKey(const ValueKey('glance-now')));
      expect(tester.widget<GlanceSegments<int>>(_periods).selected, 1440);
      await tap(find.byKey(const ValueKey('glance-trends')));
      expect(
        tester
            .widget<GlanceSegments<AnalyticsTimeframe>>(
              find.byType(GlanceSegments<AnalyticsTimeframe>),
            )
            .selected,
        AnalyticsTimeframe.last7d,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('the window list opens dated events, newest first', (
    tester,
  ) async {
    _screen(tester, const Size(800, 680));
    await tester.pumpWidget(_app());
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    // The wide chart fits all three badges without a list. At phone width
    // the meal and exercise share a marker and need the window list.
    expect(find.byTooltip('View events in this period'), findsNothing);
    for (final name in ['Meal', 'Exercise', 'Sleep']) {
      expect(find.byTooltip(RegExp('^$name ')).hitTestable(), findsOneWidget);
    }
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.display.size = const Size(390, 844) * 2;
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View events in this period'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Exercise')).dy,
      lessThan(tester.getTopLeft(find.text('Meal')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Meal')).dy,
      lessThan(tester.getTopLeft(find.text('Sleep')).dy),
    );
    await tester.tap(find.text('Meal'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Sleep'), findsNothing);
  });

  testWidgets(
    'Mac keeps the selected window and tab as the sidebar collapses',
    (tester) async {
      const small = Size(755, 555);
      _screen(tester, small);
      await tester.pumpWidget(_app());
      _checkSidebar(tester, small);
      await tester.tap(find.text('12h'));
      await tester.pumpAndSettle();

      for (final size in [const Size(510, 520), const Size(1220, 800)]) {
        tester.view.physicalSize = size * 2;
        await tester.pumpAndSettle();
        _checkSidebar(tester, size);
        expect(tester.widget<GlanceSegments<int>>(_periods).selected, 720);
      }
      expect(
        tester.getSize(find.byType(CgmDashboardChart)).width,
        greaterThan(800),
      );
      await tester.tap(find.byKey(const ValueKey('glance-trends')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('7d'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(500, 640) * 2;
      await tester.pumpAndSettle();
      expect(find.byTooltip('Trends'), findsOneWidget);
      expect(find.bySemanticsLabel('Trends'), findsOneWidget);
      expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
      expect(
        tester
            .widget<GlanceSegments<AnalyticsTimeframe>>(
              find.byType(GlanceSegments<AnalyticsTimeframe>),
            )
            .selected,
        AnalyticsTimeframe.last7d,
      );
      await tester.tap(find.byKey(const ValueKey('glance-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Meal'), findsOneWidget);
      expect(find.text('Coffee'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('glance-now')).hitTestable(),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'iPad keeps side navigation in portrait, landscape and a phone-width split',
    (tester) async {
      const portrait = Size(768, 1024);
      _screen(tester, portrait);
      await tester.pumpWidget(_app());
      for (final size in [portrait, portrait.flipped, const Size(320, 768)]) {
        tester.view.physicalSize = size * 2;
        await tester.pumpAndSettle();
        _checkSidebar(tester, size);
      }
      expect(find.byTooltip('Log'), findsOneWidget);
      await tester.tap(find.byTooltip('Log'));
      await tester.pumpAndSettle();
      expect(find.text('Meal'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'phones keep bottom navigation in both orientations',
    (tester) async {
      const portrait = Size(390, 844);
      _screen(tester, portrait);
      await tester.pumpWidget(_app());
      for (final size in [portrait, portrait.flipped]) {
        tester.view.physicalSize = size * 2;
        await tester.pumpAndSettle();
        expect(_sidebar, findsNothing);
        expect(tester.getRect(_bottom).bottom, size.height);
        if (size == portrait) {
          expect(
            tester.getRect(_periods).bottom,
            lessThan(tester.getRect(_bottom).top),
          );
        }
        expect(tester.takeException(), isNull);
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'phone keeps old provisional history visible without a live reading',
    (tester) async {
      _screen(tester, const Size(402, 874));
      final saved = CgmReading(
        valueMgdl: 103,
        recordedAt: _now.subtract(const Duration(hours: 30)),
        source: CgmRecordSource.vendor,
        sensorMinute: 70,
        isDisplayProvisional: true,
      );
      final session = MockScenarioCatalog(clock: () => _now)
          .buildSnapshot(MockScenario.activeNormal)
          .copyWith(
            history: [saved],
            latestReading: saved,
            historySync: CgmHistorySyncState(
              inProgress: true,
              lastSyncAt: _now,
              startIndex: 71,
              targetIndex: 70,
            ),
          );
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: GlanceDashboard(
              sample: true,
              clock: _now,
              snapshot: session,
              readings: session.history,
              latest: null,
              preferences: const DisplayPreferences(),
            ),
          ),
        ),
      );
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(chart.initialHours, 0);
      expect(chart.now, _now);
      expect(chart.muted, isTrue);
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(find.text('Syncing'), findsNothing);
      expect(find.text('No readings in this period'), findsNothing);
      expect(find.byKey(const ValueKey('glanceReading')), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'old chart data during sync shows one progress indicator and remains accessible',
    (tester) async {
      const size = Size(755, 555);
      _screen(tester, size);
      final refresh = Completer<void>();
      final saved = CgmReading(
        valueMgdl: 103,
        recordedAt: _now.subtract(const Duration(hours: 5)),
        source: CgmRecordSource.vendor,
      );
      final session = MockScenarioCatalog(clock: () => _now)
          .buildSnapshot(MockScenario.activeNormal)
          .copyWith(
            history: [saved],
            clearLatestReading: true,
            historySync: const CgmHistorySyncState(inProgress: true),
          );
      await tester.pumpWidget(
        _app(
          home: Scaffold(
            body: GlanceDashboard(
              sample: true,
              clock: _now,
              snapshot: session,
              onRefresh: () => refresh.future,
              readings: session.history,
              latest: null,
              preferences: const DisplayPreferences(),
            ),
          ),
        ),
      );
      // Five hours of history leave nothing more to show at 12 hours.
      _checkSidebar(tester, size, const [3, 6]);
      expect(find.text('12h'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Syncing'), findsOneWidget);
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(chart.initialHours, 6);
      expect(chart.now, _now);
      expect(chart.muted, isTrue);
      expect(find.text('No readings in this period'), findsNothing);
      expect(find.text('Waiting for glucose update'), findsOneWidget);
      expect(find.byKey(const ValueKey('glanceReading')), findsNothing);
      // A manual choice takes precedence, including a narrower empty window.
      await tester.tap(find.text('3h'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No readings in this period'), findsOneWidget);
      final pending = tester
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      refresh.complete();
      await tester.pump();
      await pending;
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No readings in this period'), findsOneWidget);
      await tester.tap(find.text('6h'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No readings in this period'), findsNothing);
      expect(find.byKey(const ValueKey('glanceReading')), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final code in ['es', 'de', 'fr']) {
    testWidgets(
      'large $code labels stay on one line on a small phone',
      (tester) async {
        _screen(tester, const Size(320, 568));
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(_app(locale: Locale(code)));
        await tester.pumpAndSettle();
        for (final tab in ['now', 'trends', 'log']) {
          final item = find.byKey(ValueKey('glance-$tab'));
          expect(item.hitTestable(), findsOneWidget);
          final label = find.descendant(
            of: find.descendant(of: item, matching: find.byType(Text)),
            matching: find.byType(RichText),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          final text = paragraph.text.toPlainText();
          final boxes = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          );
          expect(boxes.map((box) => box.top).toSet(), hasLength(1));
          await tester.tap(item);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets(
    'large type and Chinese labels stay usable in a short Mac window',
    (tester) async {
      _screen(tester, const Size(440, 320));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_app(locale: const Locale('zh')));
      await tester.pumpAndSettle();
      expect(_sidebar, findsOneWidget);
      expect(_bottom, findsNothing);
      final log = find.byKey(const ValueKey('glance-log'));
      expect(log.hitTestable(), findsOneWidget);
      await tester.ensureVisible(_periods);
      await tester.pumpAndSettle();
      expect(_periods.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
