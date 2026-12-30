import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/chart_peak_inspector.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_readout.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/journal/journal.dart';
import 'package:openglucose/src/mock_scenarios.dart';

final _now = DateTime.utc(2026, 1, 6, 12);
DateTime _ago(int minutes) => _now.subtract(Duration(minutes: minutes));

CgmReading _sample(int ago, double value) => CgmReading(
  recordedAt: _ago(ago),
  valueMgdl: value,
  source: CgmRecordSource.vendor,
);
final List<CgmReading> _readings = [
  for (var i = 180; i >= 0; i -= 5) _sample(i, i == 90 ? 153 : 101),
];
const _ready = CgmSessionSnapshot(
  stage: CgmSyncStage.ready,
  statusText: '',
  sensor: MockScenarioCatalog.sensor,
  capabilities: CgmCapabilities(supportsHistory: true),
  sessionInfo: CgmSessionInfo(elapsedMinutes: 300),
);
final Finder _review = find.byTooltip('Review recent rises');
final Finder _ask = find.byWidgetPredicate(
  (widget) =>
      widget is GestureDetector &&
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('chart-peak-ask-'),
);
final Finder _plot = find
    .descendant(
      of: find.byType(CgmDashboardChart),
      matching: find.byType(CustomPaint),
    )
    .first;

Widget _app(
  Widget child, {
  String language = 'en',
  double scale = 1,
  Size size = const Size(390, 844),
}) => MaterialApp(
  theme: glanceTheme(Brightness.dark),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  locale: Locale(language),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(scale),
      ),
      child: child,
    ),
  ),
);

Widget _screen({
  CgmSessionSnapshot snapshot = _ready,
  List<CgmReading>? readings,
  List<HealthEvent>? events,
  ChartStyle style = ChartStyle.line,
  SignalCleanup cleanup = SignalCleanup.off,
}) => _app(
  GlanceDashboard(
    sample: true,
    sampleEvents: events,
    clock: _now,
    snapshot: snapshot,
    preferences: DisplayPreferences(chartStyle: style, signalCleanup: cleanup),
    readings: readings ?? _readings,
    latest: _readings.last,
  ),
);

Offset _circle(WidgetTester tester, double radius) {
  late Offset center;
  expect(
    _plot,
    paints..something((method, args) {
      if (method != #drawCircle || args[1] != radius) return false;
      center = args.first as Offset;
      return true;
    }),
  );
  return tester.getTopLeft(_plot) + center;
}

/// The sample log explains every rise in the last three hours.
Future<void> _openDay(WidgetTester tester) async {
  await tester.pumpWidget(
    _screen(
      readings: [
        for (var i = 1440; i >= 0; i -= 5) _sample(i, i == 900 ? 153 : 101),
      ],
    ),
  );
  await tester.ensureVisible(find.text('24h'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('24h'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('review finds an offscreen rise and browses the last day', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _screen(
        events: const [],
        readings: [
          for (var i = 1600; i >= 0; i -= 5)
            _sample(i, const [1500, 1000, 330, 90].contains(i) ? 145 : 95),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(_ask, findsOneWidget);
    expect(_review.hitTestable(), findsOneWidget);
    expect(find.byType(ChartPeakInspector), findsNothing);
    await tester.tap(_review);
    await tester.pumpAndSettle();

    DateTime? current() {
      final inspector = tester.widget<ChartPeakInspector>(
        find.byType(ChartPeakInspector),
      );
      expect(inspector.peaks, hasLength(3));
      return inspector.peaks[inspector.index].highest.reading.recordedAt;
    }

    expect(current(), _ago(330));
    await tester.tap(find.byTooltip('Next peak'));
    await tester.pumpAndSettle();
    expect(current(), _ago(90));
    for (final minutes in [330, 1000]) {
      await tester.tap(find.byTooltip('Previous peak'));
      await tester.pumpAndSettle();
      expect(current(), _ago(minutes));
    }
    expect(
      tester.widget<ChartPeakInspector>(find.byType(ChartPeakInspector)).index,
      0,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_ask, findsOneWidget);
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    expect(_ask, findsNWidgets(3));
    expect(_review, findsNothing);
  });

  testWidgets('capped rises can be reviewed after visible ones are answered', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _screen(
        events: const [],
        readings: [
          for (var i = 1440; i >= 0; i -= 5)
            _sample(i, const [1150, 860, 560, 240].contains(i) ? 145 : 95),
        ],
      ),
    );
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    final controls = find.byType(GlanceSegments<int>);
    final before = tester.getRect(controls);
    for (var remaining = 3; remaining >= 0; remaining--) {
      expect(_ask, findsNWidgets(remaining));
      expect(_review, findsOneWidget);
      await tester.tap(remaining == 0 ? _review : _ask.first);
      await tester.pumpAndSettle();
      if (remaining == 0) {
        final inspector = tester.widget<ChartPeakInspector>(
          find.byType(ChartPeakInspector),
        );
        expect(inspector.peaks.single.highest.reading.recordedAt, _ago(1150));
      }
      final noFood = find.byKey(const ValueKey('peak-no-food'));
      await tester.ensureVisible(noFood);
      await tester.pumpAndSettle();
      await tester.tap(noFood);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }
    expect(_review, findsNothing);
    expect(_ask, findsNothing);
    expect(tester.getRect(controls), before);
  });

  testWidgets('recent review requires confirmed, unanswered and live data', (
    tester,
  ) async {
    final readings = [
      for (var i = 1600; i >= 0; i -= 5)
        _sample(
          i,
          const [1500, 900, 440].contains(i) ? 145 : 95,
        ).copyWith(isDisplayProvisional: i == 900),
    ];
    await tester.pumpWidget(
      _screen(
        readings: readings,
        events: [JournalKind.meal.create(start: _ago(460))],
      ),
    );
    await tester.pumpAndSettle();
    expect(_review, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_screen(readings: readings, events: const []));
    await tester.pumpAndSettle();
    expect(_review, findsOneWidget);
    await tester.pumpWidget(
      _screen(
        readings: readings,
        events: const [],
        snapshot: _ready.copyWith(
          historySync: const CgmHistorySyncState(inProgress: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_review, findsNothing);
  });

  testWidgets('large text keeps a separate localized review button', (
    tester,
  ) async {
    const size = Size(320, 568);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final readings = [
      for (var i = 840; i >= 0; i -= 5) _sample(i, i == 440 ? 145 : 95),
    ];
    await tester.pumpWidget(
      _app(
        GlanceDashboard(
          sample: true,
          clock: _now,
          sampleEvents: const [],
          preferences: const DisplayPreferences(),
          readings: readings,
          latest: readings.last,
        ),
        size: size,
        scale: 2.5,
        language: 'fr',
      ),
    );
    final review = find.byTooltip('Examiner les hausses récentes');
    await tester.ensureVisible(review);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(review), const Size(44, 44));
    final controls = tester.getRect(find.byType(GlanceSegments<int>));
    expect(tester.getRect(review).bottom, lessThanOrEqualTo(controls.top));
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('conflicting history outside the chart suppresses the question', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        events: const [],
        readings: [
          _sample(240, 91).copyWith(sensorMinute: 100),
          for (var i = 180; i >= 0; i -= 5)
            _sample(i, i == 120 ? 140 : 100).copyWith(sensorMinute: 220 - i),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(_ask, findsNothing);
  });

  testWidgets(
    'a meal before an off-screen rise does not hide the next question',
    (tester) async {
      await tester.pumpWidget(
        _screen(
          events: [JournalKind.meal.create(start: _ago(235))],
          readings: [
            for (var i = 260; i >= 0; i -= 5)
              _sample(i, i == 210 || i == 120 ? 145 : 100),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_ask);
      await tester.pumpAndSettle();
      final inspector = tester.widget<ChartPeakInspector>(
        find.byType(ChartPeakInspector),
      );
      expect(inspector.peaks, hasLength(1));
      expect(inspector.answers, isEmpty);
      expect(inspector.onNoFood, isNotNull);
    },
  );

  testWidgets('answering a peak removes a question without queuing another', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _screen(
        events: const [],
        readings: [
          for (var i = 1440; i >= 0; i -= 5)
            _sample(
              i,
              95.0 + math.max(0.0, 25 - (i % 235 - 100).abs().toDouble()),
            ),
        ],
      ),
    );
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    Set<Key?> keys() =>
        tester.widgetList<GestureDetector>(_ask).map((w) => w.key).toSet();
    final initial = keys();
    expect(initial, hasLength(3));
    final chosen = initial.first!;
    await tester.tap(find.byKey(chosen));
    await tester.pumpAndSettle();
    final inspector = tester.widget<ChartPeakInspector>(
      find.byType(ChartPeakInspector),
    );
    expect(inspector.peaks.length, greaterThan(3));
    final noFood = find.byKey(const ValueKey('peak-no-food'));
    await tester.ensureVisible(noFood);
    await tester.pumpAndSettle();
    await tester.tap(noFood);
    await tester.pumpAndSettle();
    expect(keys(), initial..remove(chosen));
  });

  testWidgets(
    'three distinct rises have tappable questions on a 24-hour dot chart',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 852));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const rises = [1190, 950, 710];
      final readings = [
        for (var i = 1440; i >= 0; i--)
          _sample(
            i,
            91 +
                rises
                    .map(
                      (at) =>
                          math.max<double>(0, 20 - (at - i).abs().toDouble()),
                    )
                    .reduce(math.max),
          ),
      ];
      await tester.pumpWidget(
        _screen(readings: readings, style: ChartStyle.dots),
      );
      await tester.tap(find.text('24h'));
      await tester.pumpAndSettle();
      expect(_ask, findsNWidgets(3));
      for (final (index, ago) in rises.indexed) {
        await tester.tap(find.byKey(ValueKey('chart-peak-ask-$index')));
        await tester.pumpAndSettle();
        final detail = tester.widget<ChartPeakInspector>(
          find.byType(ChartPeakInspector),
        );
        expect(
          detail.peaks[detail.index].highest.reading.recordedAt,
          _ago(ago),
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    },
  );

  for (final style in ChartStyle.values) {
    testWidgets(
      'a ${style.name} ring opens the actual peak, and back returns to Now',
      (tester) async {
        await tester.pumpWidget(_screen(style: style));
        await tester.tapAt(_circle(tester, 5));
        await tester.pumpAndSettle();
        expect(find.text('Peak'), findsOneWidget);
        expect(find.byTooltip('Previous peak'), findsNothing);
        expect(find.byTooltip('Next peak'), findsNothing);
        expect(find.text('153 mg/dL'), findsOneWidget);
        expect(find.text('+52 in 5m'), findsOneWidget);
        final change = find.textContaining('+52 mg/dL from 101 mg/dL');
        expect(change, findsNothing);
        expect(find.textContaining('A peak is'), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(r'\+52 mg/dL from 101 mg/dL')),
          findsOneWidget,
        );
        // The sample's meal answers this rise, so show it and ask nothing.
        expect(find.byType(JournalEventRow), findsWidgets);
        expect(find.byType(JournalKindPicker), findsNothing);
        expect(
          find.byKey(const ValueKey('glance-add')).hitTestable(),
          findsNothing,
        );
        final chart = tester.widget<CgmDashboardChart>(
          find.byType(CgmDashboardChart),
        );
        expect(chart.markerAt, isNull);
        expect(chart.focusAt!.isAtSameMomentAs(_ago(90)), isTrue);
        expect(chart.preferences.chartStyle, ChartStyle.line);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ChartPeakInspector), findsNothing);
        expect(
          tester
              .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
              .preferences
              .chartStyle,
          style,
        );
      },
    );
  }

  testWidgets(
    'a dense endpoint still selects the latest reading, even over a peak',
    (tester) async {
      final history = [
        _sample(10080, 90),
        _sample(10, 118),
        _sample(5, 121),
        _sample(0, 120),
      ];
      CgmReading? selected;
      ChartPeak? opened;
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 330,
              height: 290,
              child: CgmDashboardChart(
                initialHours: 168,
                compact: true,
                now: _now,
                preferences: const DisplayPreferences(),
                readings: history,
                historySync: const CgmHistorySyncState(),
                onReadingSelected: (reading) => selected = reading,
                onInspectPeaks: (peak) => opened = peak,
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(_circle(tester, 4.5));
      await tester.pumpAndSettle();
      expect(selected, same(history.last));
      expect(opened, isNull);
    },
  );

  testWidgets('zoom and a two-finger pinch keep the same instant in focus', (
    tester,
  ) async {
    await _openDay(tester);
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    CgmDashboardChart chart() =>
        tester.widget<CgmDashboardChart>(find.byType(CgmDashboardChart));
    expect(chart().initialHours, 3);
    // Moving the time past the edge widens the chart to keep it in view.
    for (var i = 0; i < 13; i++) {
      await tester.tap(find.byKey(const ValueKey('peak-earlier')));
      await tester.pump();
    }
    expect(chart().initialHours, 6);
    for (var i = 0; i < 13; i++) {
      await tester.tap(find.byKey(const ValueKey('peak-later')));
      await tester.pump();
    }
    expect(chart().initialHours, 3);
    final center = tester.getCenter(_plot);
    final a = await tester.startGesture(center - const Offset(100, 0));
    final b = await tester.startGesture(center + const Offset(100, 0));
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(12, 0));
      await b.moveBy(const Offset(-12, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(chart().initialHours, 6);
    // The pinch must not also move the event marker.
    expect(chart().markerAt!.isAtSameMomentAs(_ago(930)), isTrue);
    expect(chart().focusAt!.isAtSameMomentAs(_ago(900)), isTrue);
    expect(find.text('153 mg/dL'), findsOneWidget);
  });

  testWidgets(
    'narrow split view keeps peak navigation and every event type',
    (
      tester,
    ) async {
      const prefs = DisplayPreferences();
      final readings = [
        for (final sample in _readings)
          if (sample.recordedAt == _ago(30)) _sample(30, 145) else sample,
      ];
      final peaks = chartPeaks(
        ChartSeries(
          readings: readings,
          preferences: prefs,
          minutes: 180,
          now: _now,
        ),
        prefs,
      );
      ChartPeak? selected;
      JournalKind? added;
      // A 320-point iPad window leaves 256 points after the navigation rail.
      await tester.binding.setSurfaceSize(const Size(256, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _app(
          ChartPeakInspector(
            peaks: peaks,
            index: 1,
            readings: readings,
            preferences: prefs,
            design: const DesignPreferences(),
            now: _now,
            events: const [],
            onEventTap: (_) {},
            onSelect: (peak) => selected = peak,
            eventAt: _ago(60),
            onEventAtChanged: (_) {},
            onAdd: (kind) => added = kind,
          ),
          scale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(_plot).dy, lessThan(500));
      await tester.tap(find.byTooltip('Previous peak'));
      expect(selected, same(peaks.first));
      for (final kind in JournalKind.values) {
        final button = find.byKey(ValueKey('journal-kind-${kind.name}'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        expect(added, kind);
      }
    },
  );

  testWidgets('an open rise closes when live context becomes unavailable', (
    tester,
  ) async {
    for (final interruption in [
      _ready.copyWith(
        health: const CgmHealthSnapshot(liveReadingRejected: true),
      ),
      _ready.copyWith(
        historySync: const CgmHistorySyncState(inProgress: true),
      ),
      _ready.copyWith(stage: CgmSyncStage.disconnected),
    ]) {
      await tester.pumpWidget(_screen(events: const []));
      await tester.pumpAndSettle();
      await tester.tap(_ask);
      await tester.pumpAndSettle();
      expect(find.byType(ChartPeakInspector), findsOneWidget);
      final noFood = find.byKey(const ValueKey('peak-no-food'));
      expect(noFood, findsOneWidget);
      await tester.pumpWidget(
        _screen(events: const [], snapshot: interruption),
      );
      expect(find.byType(ChartPeakInspector), findsNothing);
      expect(noFood, findsNothing);
      expect(_ask, findsNothing);
      expect(_review, findsNothing);
      expect(find.byType(GlanceReadout), findsOneWidget);
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(chart.muted, isTrue);
      expect(chart.readings, _readings);
      await tester.pumpWidget(_screen(events: const []));
      await tester.pumpAndSettle();
      expect(find.byType(ChartPeakInspector), findsNothing);
      expect(_ask, findsOneWidget);
    }
  });

  testWidgets('a backfill that invalidates the maximum exits detail', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await tester.tapAt(_circle(tester, 5));
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsOneWidget);
    await tester.pumpWidget(
      _screen(readings: [..._readings, _sample(90, 102)]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GlanceReadout), findsOneWidget);
  });

  testWidgets('the question opens its rise through its spoken action', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openDay(tester);
    final question = find.semantics.byLabel(RegExp('^Rise to 153 mg/dL'));
    final node = question.evaluate().single;
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.label, contains('Add what happened'));
    tester.semantics.tap(question);
    await tester.pumpAndSettle();
    final inspector = tester.widget<ChartPeakInspector>(
      find.byType(ChartPeakInspector),
    );
    expect(
      inspector.peaks[inspector.index].highest.reading.recordedAt,
      _ago(900),
    );
  });

  testWidgets('the question mark on a rise opens it', (tester) async {
    await _openDay(tester);
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsOneWidget);
  });

  testWidgets(
    'a small recrossing cannot steal review when the same climb continues',
    (tester) async {
      final initial = [
        for (final (i, value) in <double>[
          100,
          100,
          113,
          115,
          118,
          121,
          125,
          120,
          123,
        ].indexed)
          _sample(9 - i, value),
      ];
      await tester.pumpWidget(_screen(readings: initial, events: const []));
      await tester.pumpAndSettle();
      await tester.tap(_ask);
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _screen(readings: [...initial, _sample(0, 130)], events: const []),
      );
      await tester.pumpAndSettle();
      final inspector = tester.widget<ChartPeakInspector>(
        find.byType(ChartPeakInspector),
      );
      expect(inspector.peaks[inspector.index].highest.reading.recordedAt, _now);
      expect(find.byKey(const ValueKey('peak-no-food')), findsOneWidget);
    },
  );

  testWidgets(
    'a growing in-range rise keeps its inspector and uses the new top for a correction',
    (tester) async {
      final readings = [
        for (var i = 90; i >= 0; i -= 5)
          _sample(
            i,
            i > 10
                ? 90
                : i == 10
                ? 101
                : 103,
          ),
      ];
      await tester.pumpWidget(_screen(readings: readings, events: const []));
      await tester.pumpAndSettle();
      await tester.tap(_ask);
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _screen(
          readings: [...readings.take(readings.length - 1), _sample(0, 132)],
          events: const [],
        ),
      );
      await tester.pumpAndSettle();
      final inspector = tester.widget<ChartPeakInspector>(
        find.byType(ChartPeakInspector),
      );
      expect(inspector.peaks[inspector.index].highest.reading.recordedAt, _now);
      final noFood = find.byKey(const ValueKey('peak-no-food'));
      await tester.ensureVisible(noFood);
      await tester.pumpAndSettle();
      await tester.tap(noFood);
      await tester.pumpAndSettle();
      expect(_ask, findsNothing);
    },
  );

  testWidgets(
    'a much earlier coffee cannot be saved as an answer to a later rise',
    (tester) async {
      await _openDay(tester);
      await tester.tap(_ask);
      await tester.pumpAndSettle();
      final box = tester.getRect(_plot);
      await tester.tapAt(Offset(box.left + 5, box.center.dy));
      await tester.pumpAndSettle();
      final more = find.byKey(const ValueKey('peak-more'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      final coffee = find.byKey(const ValueKey('journal-kind-coffee'));
      await tester.ensureVisible(coffee);
      await tester.pumpAndSettle();
      await tester.tap(coffee);
      await tester.pumpAndSettle();
      expect(find.textContaining('Choose a time closer'), findsOneWidget);
      expect(find.byType(ChartPeakInspector), findsOneWidget);
    },
  );

  testWidgets('a scrub can start on a question mark', (tester) async {
    await _openDay(tester);
    await tester.drag(
      _ask,
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsNothing);
    final chart = tester.widget<CgmDashboardChart>(
      find.byType(CgmDashboardChart),
    );
    expect(chart.selectedReading, isNotNull);
  });

  testWidgets('nearby questions keep separate touch targets', (tester) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const rises = [1050, 890, 540];
    await tester.pumpWidget(
      _screen(
        events: const [],
        readings: [
          for (var i = 1440; i >= 0; i -= 5)
            _sample(i, rises.contains(i) ? 145 : 95),
        ],
      ),
    );
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    expect(_ask, findsNWidgets(2));
    expect(
      tester.getRect(_ask.first).overlaps(tester.getRect(_ask.last)),
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('chart-peak-ask-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous peak'));
    await tester.pumpAndSettle();
    final detail = tester.widget<ChartPeakInspector>(
      find.byType(ChartPeakInspector),
    );
    expect(
      detail.peaks[detail.index].highest.reading.recordedAt,
      _ago(rises.first),
    );
  });

  testWidgets('a wrapped cleanup caption leaves room for the Now trace', (
    tester,
  ) async {
    const size = Size(320, 568);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final readings = [
      for (var i = 360; i >= 0; i -= 5)
        _sample(i, 101.0 + math.max(0, 60 - (i - 90).abs())),
    ];
    await tester.pumpWidget(
      _app(
        GlanceDashboard(
          sample: true,
          sampleEvents: [JournalKind.coffee.create(start: _ago(10))],
          clock: _now,
          snapshot: _ready,
          preferences: const DisplayPreferences(
            signalCleanup: SignalCleanup.spikes,
          ),
          readings: readings,
          latest: readings.last,
        ),
        language: 'de',
        scale: 1.5,
        size: size,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Bereinigte Linie'), findsOneWidget);
    expect(tester.getSize(_plot).height, greaterThanOrEqualTo(135));
    await tester.ensureVisible(_ask);
    await tester.pumpAndSettle();
    expect(_ask.hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('120')).dy,
      lessThan(tester.getTopLeft(find.text('70')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short screen at double text size keeps the trace usable', (
    tester,
  ) async {
    const size = Size(320, 568);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const prefs = DisplayPreferences();
    final peaks = chartPeaks(
      ChartSeries(
        readings: _readings,
        preferences: prefs,
        minutes: 180,
        now: _now,
      ),
      prefs,
    );
    var answered = false;
    await tester.pumpWidget(
      _app(
        ChartPeakInspector(
          peaks: peaks,
          index: 0,
          readings: _readings,
          preferences: prefs,
          design: const DesignPreferences(),
          now: _now,
          events: [JournalKind.coffee.create(start: _ago(140))],
          onEventTap: (_) {},
          onSelect: (_) {},
          eventAt: _ago(120),
          onEventAtChanged: (_) {},
          onAdd: (_) {},
          onNoFood: () => answered = true,
        ),
        scale: 2,
        size: size,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(_plot);
    await tester.pumpAndSettle();
    expect(tester.getSize(_plot).height, greaterThanOrEqualTo(160));
    expect(
      find.byKey(const ValueKey('chart-event-marker')).hitTestable(),
      findsOneWidget,
    );
    expect(
      tester.widget<CgmDashboardChart>(find.byType(CgmDashboardChart)).markerAt,
      _ago(120),
    );
    expect(
      tester.getBottomLeft(find.text('120')).dy,
      lessThan(tester.getTopLeft(find.text('70')).dy),
    );
    final noMeal = find.byKey(const ValueKey('peak-no-food'));
    await tester.ensureVisible(noMeal);
    await tester.pumpAndSettle();
    await tester.tap(noMeal);
    expect(answered, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact rise actions preserve the chosen time and offer undo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(393, 775));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openDay(tester);
    expect(tester.getSize(_ask), const Size.square(44));
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    final more = find.byKey(const ValueKey('peak-more'));
    final coffee = find.byKey(const ValueKey('journal-kind-coffee'));
    final noMeal = find.byKey(const ValueKey('peak-no-food'));
    for (final target in [
      find.byKey(const ValueKey('journal-kind-meal')),
      noMeal,
      find.byKey(const ValueKey('journal-kind-exercise')),
      more,
    ]) {
      expect(target.hitTestable(), findsOneWidget);
    }
    expect(coffee, findsNothing);
    await tester.tap(find.byKey(const ValueKey('peak-earlier')));
    await tester.pump();
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(coffee, findsOneWidget);
    expect(find.textContaining('35m before peak'), findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(coffee, findsNothing);
    await tester.tap(noMeal);
    await tester.pumpAndSettle();
    expect(find.text('Rise without food'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('one tap answers that a rise was not food, with undo', (
    tester,
  ) async {
    await _openDay(tester);
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    final noFood = find.byKey(const ValueKey('peak-no-food'));
    await tester.ensureVisible(noFood);
    await tester.pumpAndSettle();
    await tester.tap(noFood);
    await tester.pumpAndSettle();
    expect(find.byType(ChartPeakInspector), findsNothing);
    expect(_ask, findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_ask, findsOneWidget);
  });

  testWidgets('tap, drag, keys and assistive steps move the event marker', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _openDay(tester);
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    DateTime marker() => tester
        .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
        .markerAt!;
    int before() => _ago(900).difference(marker()).inMinutes;
    expect(before(), 30);
    expect(find.textContaining('30m before peak'), findsOneWidget);

    final box = tester.getRect(_plot);
    await tester.tapAt(Offset(box.left + 5, box.center.dy));
    await tester.pumpAndSettle();
    expect(before(), 90);
    expect(
      tester
          .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
          .initialHours,
      6,
      reason: 'widens only after release',
    );
    expect(find.textContaining('1h 30m before peak'), findsOneWidget);

    await tester.dragFrom(
      Offset(box.left + 5, box.center.dy),
      Offset(box.width - 10, 0),
    );
    await tester.pumpAndSettle();
    expect(before(), 0, reason: 'the marker stops at the peak');
    expect(find.textContaining('At peak'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(before(), 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(before(), 5);

    for (final key in ['peak-later', 'peak-earlier']) {
      final button = find.byKey(ValueKey(key));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(before(), key == 'peak-later' ? 0 : 5);
    }

    final slider = find.byKey(const ValueKey('chart-event-marker'));
    tester.semantics.decrease(find.semantics.byLabel('Time'));
    await tester.pumpAndSettle();
    expect(slider, findsOneWidget);
    expect(before(), 10);
    semantics.dispose();
  });

  testWidgets('a cleaned line marks only the rises that it draws', (
    tester,
  ) async {
    // One odd sample at 900 minutes, and a rise of several samples at 1200.
    final readings = [
      for (var i = 1440; i >= 0; i -= 5)
        _sample(i, i == 900 ? 153 : 101.0 + math.max(0, 60 - (i - 1200).abs())),
    ];
    await tester.pumpWidget(_screen(readings: readings));
    await tester.tap(find.text('24h'));
    await tester.pumpAndSettle();
    expect(_ask, findsNWidgets(2));
    await tester.pumpWidget(
      _screen(readings: readings, cleanup: SignalCleanup.spikes),
    );
    await tester.pumpAndSettle();
    expect(_ask, findsOneWidget);
    await tester.tap(_ask);
    await tester.pumpAndSettle();
    // The detail shows the readings themselves.
    expect(find.text('161 mg/dL'), findsOneWidget);
    expect(
      tester
          .widget<CgmDashboardChart>(find.byType(CgmDashboardChart))
          .preferences
          .signalCleanup,
      SignalCleanup.off,
    );
  });
}
