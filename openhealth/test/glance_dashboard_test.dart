import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:openglucose/src/sample_dashboard_screen.dart';
import 'package:openglucose/src/trends/daily_profile.dart';
import 'package:openglucose/src/trends/glance_trends.dart';

final _now = DateTime(2026, 2, 2, 10);
final _reading = CgmReading(
  valueMgdl: 108,
  recordedAt: _now,
  source: CgmRecordSource.vendor,
);
final CgmSessionSnapshot _ready = MockScenarioCatalog(
  clock: () => _now,
).buildSnapshot(MockScenario.activeNormal);

Widget _app(Widget child) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: child),
);

Widget _readout({
  bool showRangeColors = true,
  CgmReading? latest,
  CgmSessionSnapshot? snapshot,
  CgmReading? previous,
  DisplayPreferences preferences = const DisplayPreferences(),
}) => _app(
  GlanceReadout(
    now: _now,
    latest: latest ?? _reading,
    snapshot: snapshot,
    readings: [?previous, latest ?? _reading],
    preferences: preferences,
    selected: null,
    showRangeColors: showRangeColors,
    onReturn: () {},
  ),
);

void main() {
  testWidgets(
    'monochrome range marks distinguish status and disappear when stale',
    (tester) async {
      final marker = find.byKey(const ValueKey('glanceRangeMark'));
      for (final (mgdl, label, filled) in [
        (69.0, 'Below range', false),
        (70.0, 'In range', true),
        (120.0, 'In range', true),
        (121.0, 'Above range', false),
      ]) {
        await tester.pumpWidget(
          _readout(
            latest: _reading.copyWith(valueMgdl: mgdl),
            showRangeColors: false,
          ),
        );
        final decoration =
            tester.widget<DecoratedBox>(marker).decoration as BoxDecoration;
        expect(decoration.color != null, filled);
        expect(decoration.border, isNotNull);
        expect(find.text(label), findsOneWidget);
      }
      await tester.pumpWidget(
        _readout(
          latest: _reading.copyWith(
            recordedAt: _now.subtract(const Duration(minutes: 11)),
          ),
          showRangeColors: false,
        ),
      );
      expect(marker, findsNothing);
    },
  );

  testWidgets('the current value and direction require a reliable connection', (
    tester,
  ) async {
    final previous = _reading.copyWith(
      recordedAt: _now.subtract(const Duration(minutes: 1)),
    );
    await tester.pumpWidget(_readout(snapshot: _ready, previous: previous));
    expect(find.text('108'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    for (final session in [
      _ready.copyWith(stage: CgmSyncStage.error),
      _ready.copyWith(stage: CgmSyncStage.disconnected),
      _ready.copyWith(health: const CgmHealthSnapshot(signalLost: true)),
      _ready.copyWith(health: const CgmHealthSnapshot(malfunction: true)),
      _ready.copyWith(health: const CgmHealthSnapshot(error: true)),
      _ready.copyWith(lastError: 'internal test error'),
      _ready.copyWith(health: const CgmHealthSnapshot(expired: true)),
      _ready.copyWith(sessionInfo: const CgmSessionInfo(sessionStopped: true)),
    ]) {
      await tester.pumpWidget(_readout(snapshot: session, previous: previous));
      expect(find.text('—'), findsOneWidget);
      expect(find.text('In range'), findsNothing);
      expect(find.textContaining('internal test'), findsNothing);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    }
    expect(find.text('Sensor expired'), findsOneWidget);
  });

  testWidgets('both default range limits are inclusive in either unit', (
    tester,
  ) async {
    for (final unit in GlucoseUnit.values) {
      for (final (mgdl, label) in [
        (69.0, 'Below range'),
        (70.0, 'In range'),
        (120.0, 'In range'),
        (121.0, 'Above range'),
      ]) {
        await tester.pumpWidget(
          _readout(
            latest: _reading.copyWith(valueMgdl: mgdl),
            preferences: DisplayPreferences(unit: unit),
          ),
        );
        expect(find.text(label), findsOneWidget);
      }
    }
  });

  testWidgets('a fresh endpoint cannot use a stale sample for its arrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _readout(
        snapshot: _ready,
        latest: _reading.copyWith(
          recordedAt: _now.subtract(const Duration(minutes: 7)),
        ),
        previous: _reading.copyWith(
          recordedAt: _now.subtract(const Duration(minutes: 10)),
        ),
      ),
    );
    expect(find.text('108'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
  });

  testWidgets('a missing, future or delayed time never looks current', (
    tester,
  ) async {
    final cutoff = _now.subtract(const Duration(minutes: 10));
    await tester.pumpWidget(
      _readout(
        latest: _reading.copyWith(
          recordedAt: cutoff.add(const Duration(microseconds: 1)),
        ),
      ),
    );
    expect(find.text('108'), findsOneWidget);
    for (final (reading, label) in [
      (_reading.copyWith(recordedAt: cutoff), 'Reading delayed'),
      (
        _reading.copyWith(
          recordedAt: cutoff.subtract(const Duration(microseconds: 1)),
        ),
        'Reading delayed',
      ),
      (
        _reading.copyWith(recordedAt: _now.add(const Duration(seconds: 1))),
        'Check reading time',
      ),
      (
        const CgmReading(valueMgdl: 108, source: CgmRecordSource.standard),
        'Time unavailable',
      ),
      (_reading.copyWith(isDisplayProvisional: true), 'Glucose unavailable'),
    ]) {
      await tester.pumpWidget(_readout(latest: reading));
      expect(find.text(label), findsOneWidget);
      expect(find.text('108'), findsNothing);
    }
  });

  testWidgets(
    'units and adjustments agree with the selected range and suppress trend across gaps',
    (tester) async {
      const prefs = DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationOffset: 90,
      );
      await tester.pumpWidget(
        _readout(
          preferences: prefs,
          previous: _reading.copyWith(
            recordedAt: _now.subtract(const Duration(minutes: 6)),
          ),
        ),
      );
      expect(find.text('11.0'), findsOneWidget);
      expect(find.text('Above range'), findsOneWidget);
      expect(find.textContaining('Adjusted'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
      expect(prefs.targetLabel, '3.9–6.7');
    },
  );

  test('only eligible samples enter analytics and the chart', () {
    final history = [
      _reading.copyWith(source: CgmRecordSource.calibration),
      _reading.copyWith(source: CgmRecordSource.raw),
      _reading.copyWith(valueMgdl: -1),
      _reading.copyWith(valueMgdl: double.infinity),
      _reading.copyWith(isDisplayProvisional: true),
    ];
    const prefs = DisplayPreferences(calibrationOffset: 5);
    expect(trendReadings(history, prefs, _now), isEmpty);
    expect(
      ChartSeries(
        readings: history,
        preferences: prefs,
        minutes: 180,
        now: _now,
      ).samples.single.reading.isDisplayProvisional,
      isTrue,
    );
  });

  testWidgets('Trends ignores active readings throughout sensor warmup', (
    tester,
  ) async {
    final warming = MockScenarioCatalog(
      clock: () => _now,
    ).buildSnapshot(MockScenario.warmup);
    final noise = [
      for (var i = 0; i < 20; i++)
        _reading.copyWith(
          sensorMinute: i,
          recordedAt: _now.subtract(Duration(minutes: 20 - i)),
        ),
    ];
    await tester.pumpWidget(
      _app(
        GlanceDashboard(
          sample: true,
          clock: _now,
          preferences: const DisplayPreferences(),
          latest: noise.last,
          snapshot: warming.copyWith(history: noise, latestReading: noise.last),
          readings: noise,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('glance-trends')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<GlanceTrends>(find.byType(GlanceTrends)).readings,
      isEmpty,
    );
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    expect(find.text('0 / 24'), findsOneWidget);
    expect(find.text('0h / 12h'), findsOneWidget);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('0 / 24'), findsOneWidget);
    expect(find.text('Average'), findsNothing);
  });

  testWidgets('Trends can use an eligible archive during warmup', (
    tester,
  ) async {
    final warming = MockScenarioCatalog(
      clock: () => _now,
    ).buildSnapshot(MockScenario.warmup);
    final archive = [
      for (var hour = 24; hour <= 24 * 13; hour++)
        _reading.copyWith(recordedAt: _now.subtract(Duration(hours: hour))),
    ];
    var loads = 0;
    await tester.pumpWidget(
      _app(
        GlanceDashboard(
          sample: true,
          clock: _now,
          preferences: const DisplayPreferences(),
          latest: null,
          snapshot: warming,
          readings: const [],
          loadTrendReadings: () {
            loads++;
            return archive;
          },
        ),
      ),
    );
    expect(loads, 0);
    await tester.tap(find.byKey(const ValueKey('glance-trends')));
    await tester.pumpAndSettle();
    expect(loads, greaterThan(0));
    expect(find.byKey(const ValueKey('trendDailyProfile')), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('glance-now')));
    await tester.pumpAndSettle();
    expect(find.text('Warming up'), findsWidgets);
    expect(find.byType(CgmDashboardChart), findsNothing);
  });

  testWidgets(
    'switching drivers resets the tab even with the same storage key',
    (
      tester,
    ) async {
      final source = _ready.sensor;
      final second = DiscoveredSensor(
        driverId: 'second-fixture',
        deviceId: source.deviceId,
        displayName: 'Other sensor',
        storageKey: source.storageKey,
        rssi: source.rssi,
        capabilities: source.capabilities,
      );
      Widget screen(DiscoveredSensor sensor) => _app(
        GlanceDashboard(
          sample: true,
          clock: _now,
          preferences: const DisplayPreferences(),
          latest: _ready.latestReading,
          snapshot: _ready.copyWith(sensor: sensor),
          readings: _ready.history,
        ),
      );
      const readout = ValueKey('glanceReading');
      await tester.pumpWidget(screen(source));
      expect(find.byKey(readout), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('glance-trends')));
      await tester.pumpAndSettle();
      expect(find.byKey(readout), findsNothing);
      await tester.pumpWidget(screen(second));
      expect(find.byKey(readout), findsOneWidget);
      expect(find.text('Life remaining unavailable'), findsOneWidget);
    },
  );

  testWidgets('a pinned observation clears when history replaces it', (
    tester,
  ) async {
    final history = [
      for (var i = 0; i <= 36; i++)
        _reading.copyWith(
          recordedAt: _now.subtract(Duration(minutes: (36 - i) * 5)),
        ),
    ];
    Widget screen() => _app(
      GlanceDashboard(
        sample: true,
        clock: _now,
        preferences: const DisplayPreferences(),
        latest: history.last,
        readings: List.of(history),
      ),
    );
    await tester.pumpWidget(screen());
    final chart = tester.getRect(find.byType(CgmDashboardChart));
    await tester.tapAt(chart.topLeft + Offset((chart.width - 35) / 2, 90));
    await tester.pump();
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Back to latest'), findsOneWidget);
    expect(find.text('In range'), findsNothing);
    final selected = tester
        .widget<GlanceReadout>(find.byType(GlanceReadout))
        .selected!;
    final index = history.indexOf(selected);
    history[index] = selected.copyWith(valueMgdl: 120);
    await tester.pumpWidget(screen());
    expect(find.text('Back to latest'), findsNothing);
    expect(find.text('In range'), findsOneWidget);
  });

  testWidgets('a gap hides the live value until return or history backfill', (
    tester,
  ) async {
    final history = [
      _reading.copyWith(recordedAt: _now.subtract(const Duration(hours: 3))),
      _reading,
    ];
    Widget screen() => _app(
      GlanceDashboard(
        sample: true,
        clock: _now,
        preferences: const DisplayPreferences(),
        latest: history.last,
        readings: List.of(history),
      ),
    );
    await tester.pumpWidget(screen());
    final chart = tester.getRect(find.byType(CgmDashboardChart));
    Future<void> inspectGap() async {
      await tester.tapAt(chart.topLeft + Offset((chart.width - 35) / 2, 90));
      await tester.pump();
      expect(find.text('No reading at this time'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('108'), findsNothing);
      expect(find.text('In range'), findsNothing);
    }

    await inspectGap();
    await tester.tap(find.text('Back to latest'));
    await tester.pump();
    expect(find.text('108'), findsOneWidget);
    await inspectGap();
    final selected = tester
        .widget<GlanceReadout>(find.byType(GlanceReadout))
        .gap;
    history.insert(1, _reading.copyWith(recordedAt: selected, valueMgdl: 125));
    await tester.pumpWidget(screen());
    expect(find.text('No reading at this time'), findsNothing);
    expect(find.text('Back to latest'), findsNothing);
    expect(find.text('108'), findsOneWidget);
  });

  testWidgets('quick add on an older sample clock stays in the chart window', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        SampleDashboardScreen(
          preferences: const DisplayPreferences(),
          now: _now,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('glance-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();
    expect(find.text('Coffee'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('glance-now')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.coffee_outlined), findsOneWidget);
    final chart = tester.widget<CgmDashboardChart>(
      find.byType(CgmDashboardChart),
    );
    expect(chart.events.first.timestamp.isAtSameMomentAs(_now), isTrue);
  });
}
