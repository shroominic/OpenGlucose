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
