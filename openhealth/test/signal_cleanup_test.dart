import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/glance_display_settings.dart';

final _start = DateTime.utc(2026, 12);
const _values = [100.0, 101.0, 102.0, 180.0, 104.0, 105.0, 60.0, 107.0, 108.0];

List<CgmReading> _readings() => [
  for (final (i, value) in _values.indexed)
    CgmReading(
      source: CgmRecordSource.vendor,
      sensorMinute: i * 5,
      recordedAt: _start.add(Duration(minutes: i * 5)),
      valueMgdl: value,
    ),
];

ChartSeries _series(DisplayPreferences preferences) => ChartSeries(
  readings: _readings(),
  preferences: preferences,
  minutes: 0,
);

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  test('cleanup is off by default and tolerates unknown saved choices', () {
    expect(const DisplayPreferences().signalCleanup, SignalCleanup.off);
    for (final value in [null, 'future', 3, '']) {
      expect(
        DisplayPreferences.fromJson({'signalCleanup': value}).signalCleanup,
        SignalCleanup.off,
      );
    }
    for (final mode in SignalCleanup.values) {
      final saved = DisplayPreferences(signalCleanup: mode).toJson();
      expect(DisplayPreferences.fromJson(saved).signalCleanup, mode);
    }
  });

  test('only the drawn trace changes, in both units', () {
    for (final unit in GlucoseUnit.values) {
      for (final mode in SignalCleanup.values) {
        final series = _series(
          DisplayPreferences(unit: unit, signalCleanup: mode),
        );
        final samples = series.samples;
        expect(series.isCleaned, mode != SignalCleanup.off);
        for (final (i, sample) in samples.indexed) {
          expect(sample.reading.valueMgdl, _values[i]);
          expect(sample.value, unit.convertFromMgdl(_values[i]));
        }
        expect(samples[6].trace, samples[6].value, reason: 'a low is exact');
        expect(samples.last.trace, samples.last.value);
        if (mode == SignalCleanup.off) {
          expect(samples.every((s) => s.trace == s.value), isTrue);
        }
        if (mode == SignalCleanup.spikes) {
          expect(
            samples[3].trace,
            closeTo(unit.convertFromMgdl(103), 1e-9),
          );
        }
      }
    }
  });

  test('a personal lower limit above 70 also protects its values', () {
    final series = ChartSeries(
      readings: [
        for (final (i, value) in [
          118.0,
          119.0,
          120.0,
          85.0,
          122.0,
          123.0,
          124.0,
        ].indexed)
          CgmReading(
            source: CgmRecordSource.vendor,
            sensorMinute: i * 5,
            valueMgdl: value,
          ),
      ],
      preferences: const DisplayPreferences(
        targetLowMgdl: 90,
        signalCleanup: SignalCleanup.smooth,
      ),
      minutes: 0,
    );
    expect(series.samples[3].trace, 85);
  });

  test('candles keep the observed values', () {
    final series = _series(
      const DisplayPreferences(
        chartStyle: ChartStyle.candles,
        signalCleanup: SignalCleanup.smooth,
      ),
    );
    expect(series.isCleaned, isFalse);
    expect(series.samples.every((s) => s.trace == s.value), isTrue);
  });

  test('cleanup uses context before the window without exposing it', () {
    for (final mode in [SignalCleanup.spikes, SignalCleanup.smooth]) {
      final prefs = DisplayPreferences(signalCleanup: mode);
      final full = _series(prefs);
      for (final untimed in [false, true]) {
        final readings = [
          for (final reading in _readings())
            if (untimed)
              CgmReading(
                valueMgdl: reading.valueMgdl,
                sensorMinute: reading.sensorMinute,
                source: reading.source,
              )
            else
              reading,
        ];
        for (final now in [null, if (!untimed) readings.last.recordedAt]) {
          final series = ChartSeries(
            readings: readings.reversed.toList(),
            preferences: prefs,
            now: now,
            minutes: 25,
          );
          expect(series.samples.map((s) => s.reading), readings.skip(3));
          expect(series.samples.first.position, series.start);
          expect(
            series.samples.first.trace,
            closeTo(full.samples[3].trace, 1e-8),
          );
          expect(series.samples[series.nearest(0)!].reading, same(readings[3]));
          expect(series.samples.first.value, 180);
          expect(series.samples.last.trace, readings.last.valueMgdl);
          expect(series.historyMinutes, 40);
          expect(series.cadence, full.cadence);
        }
      }
    }
  });

  test('cleanup stops at an outage, provisional change or sensor reset', () {
    final readings = _readings();
    for (final earlier in [
      for (final reading in [
        readings[2].copyWith(isDisplayProvisional: true),
        readings[2].copyWith(sensorMinute: 900),
      ])
        [readings[0], readings[1], reading],
      readings.take(2),
    ]) {
      final series = ChartSeries(
        readings: [...earlier, ...readings.skip(3)],
        preferences: const DisplayPreferences(
          signalCleanup: SignalCleanup.spikes,
        ),
        minutes: 25,
        now: readings.last.recordedAt,
      );
      expect(series.samples.first.trace, 180);
    }
  });

  test('context does not reorder readings with matching timestamps', () {
    final readings = [
      for (var i = 0; i < 100; i++)
        CgmReading(
          source: CgmRecordSource.vendor,
          sensorMinute: i ~/ 2,
          recordedAt: _start.add(Duration(minutes: i ~/ 2)),
          valueMgdl: 100.0 + i % 9,
        ),
    ];
    // Out-of-order backfill strictly before a sorted live window.
    readings[0] = readings[10];
    ChartSeries series(SignalCleanup mode) => ChartSeries(
      readings: readings,
      preferences: DisplayPreferences(signalCleanup: mode),
      now: readings.last.recordedAt,
      minutes: 35,
    );
    final original = series(SignalCleanup.off);
    final cleaned = series(SignalCleanup.smooth);
    expect(
      cleaned.samples.map((s) => s.reading),
      original.samples.map((s) => s.reading),
    );
  });

  test('reuses a trace while time advances, but never reuses stale values', () {
    const prefs = DisplayPreferences(signalCleanup: SignalCleanup.spikes);
    final cache = ChartTraceCache();
    final readings = _readings();
    final end = readings.last.recordedAt!;
    ChartSeries build({
      int seconds = 0,
      DisplayPreferences preferences = prefs,
      bool forDisplay = true,
    }) => ChartSeries(
      readings: readings,
      preferences: preferences,
      minutes: 26,
      now: end.add(Duration(seconds: seconds)),
      forDisplay: forDisplay,
      traceCache: cache,
    );

    final first = build();
    expect(first.samples.first.trace, 103);
    final shifted = build(seconds: 30);
    expect(shifted.samples, same(first.samples));
    expect(shifted.start, first.start + Duration.microsecondsPerSecond * 30);
    expect(shifted.end, first.end + Duration.microsecondsPerSecond * 30);
    expect(build(seconds: 61).samples.first.reading, same(readings[4]));

    // Replace observations in the same list, without changing time or length.
    expect(build().samples.first.trace, 103);
    readings[2] = readings[2].copyWith(valueMgdl: 104);
    expect(build().samples.first.trace, 104, reason: 'earlier context changed');
    readings[4] = readings[4].copyWith(valueMgdl: 106);
    final corrected = build();
    expect(corrected.samples.first.trace, 105);
    expect(corrected.samples[1].reading, same(readings[4]));
    expect(
      build(
        preferences: prefs.copyWith(calibrationOffset: 4),
      ).samples.first.trace,
      109,
    );
    expect(
      build(
        preferences: prefs.copyWith(unit: GlucoseUnit.mmolL),
      ).samples.first.trace,
      GlucoseUnit.mmolL.convertFromMgdl(105),
    );
    expect(
      build(
        preferences: prefs.copyWith(targetLowMgdl: 110),
      ).samples.first.trace,
      180,
      reason: 'the replacement would now draw a low',
    );
    final analysis = build(forDisplay: false);
    expect(analysis.isCleaned, isFalse);
    expect(analysis.samples.first.trace, 180);
    final empty = build(seconds: 27 * 60);
    expect(empty.isCleaned, isFalse);
    expect(empty.samples, isEmpty);
  });

  test('future data cannot clean the newest visible sample', () {
    final readings = _readings();
    final series = ChartSeries(
      readings: readings,
      preferences: const DisplayPreferences(
        signalCleanup: SignalCleanup.smooth,
      ),
      minutes: 5,
      now: readings[3].recordedAt,
    );
    expect(series.samples.last.reading, same(readings[3]));
    expect(series.samples.last.trace, 180);
  });

  testWidgets('the chart labels a cleaned line and selects the original', (
    tester,
  ) async {
    CgmReading? selected;
    Future<void> pump(SignalCleanup mode) => tester.pumpWidget(
      _app(
        CgmDashboardChart(
          readings: _readings(),
          preferences: DisplayPreferences(signalCleanup: mode),
          historySync: const CgmHistorySyncState(),
          initialHours: 0,
          onReadingSelected: (reading) => selected = reading,
        ),
      ),
    );
    await pump(SignalCleanup.off);
    expect(find.textContaining('Cleaned line'), findsNothing);
    await pump(SignalCleanup.smooth);
    expect(
      find.text('Cleaned line. Readings are unchanged.'),
      findsOneWidget,
    );
    final plot = tester.getRect(
      find
          .descendant(
            of: find.byType(CgmDashboardChart),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    // The fourth of nine samples. The right inset holds the axis labels.
    await tester.tapAt(
      Offset(plot.left + 5 + (plot.width - 40) * 3 / 8, plot.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(selected?.valueMgdl, 180);
  });

  testWidgets('settings explain each choice before saving it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    DisplayPreferences? saved;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showGlanceDisplaySettings(
              context,
              initial: const DisplayPreferences(),
              onSave: (value) async {
                saved = value;
                return true;
              },
            ),
            child: const Text('Edit'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('every reading without cleanup'),
      findsOneWidget,
    );
    await tester.tap(find.text('Remove spikes'));
    await tester.pump();
    expect(find.textContaining('are never changed'), findsOneWidget);
    await tester.tap(find.text('Candles'));
    await tester.pump();
    expect(find.textContaining('Candles always show'), findsOneWidget);
    await tester.tap(find.text('Smooth'));
    await tester.tap(find.text('Line'));
    await tester.pump();
    await tester.tap(find.text('Save settings'));
    await tester.pumpAndSettle();
    expect(saved?.signalCleanup, SignalCleanup.smooth);
    expect(tester.takeException(), isNull);
  });
}
