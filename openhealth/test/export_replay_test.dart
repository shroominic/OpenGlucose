import 'dart:io';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/chart_peak_inspector.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/fasting/fasting.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/journal/journal_controller.dart';
import 'package:openglucose/src/live_activity_payload.dart';
import 'package:openglucose/src/sensor_archive_export.dart';

import '../tool/export_replay.dart';
import '../tool/replay_dashboard.dart';
import 'support/rise_audit.dart';

void main() {
  test('only OpenGlucose headers are accepted and errors omit input', () {
    final end = DateTime.now();
    for (final header in [activeSensorCsvColumns, archivedSensorCsvColumns]) {
      expect(parseExportCsv(header.join(','), end: end), isEmpty);
      expect(
        parseExportCsv(
          [...header, ...sensorActivityCsvColumns].join(','),
          end: end,
        ),
        isEmpty,
      );
      expect(
        () => parseExportCsv('${header.join(',')}\nprivate', end: end),
        throwsA(
          isA<FormatException>().having(
            (error) => error.toString().contains('private'),
            'input echoed',
            false,
          ),
        ),
      );
    }
    expect(() => parseExportCsv('', end: end), throwsFormatException);
  });

  test('private playback starts with an empty, memory-only journal', () {
    final journal = JournalController.sample(events: const []);
    addTearDown(journal.dispose);
    expect(journal.isSample, isTrue);
    expect(journal.ready, isTrue);
    expect(journal.events, isEmpty);
  });

  testWidgets('no exports never falls back to generated glucose', (
    tester,
  ) async {
    await tester.pumpWidget(
      ReplayDashboard(sessions: const [], end: DateTime.now()),
    );
    expect(find.byType(GlanceDashboard), findsNothing);
    expect(find.text('No readable exports.'), findsOneWidget);
  });

  test('the comparison rejects a lone jump and splits at gaps', () {
    final start = DateTime.utc(2026);
    List<CgmReading> trace(List<double> values, {int step = 1}) => [
      for (final (i, value) in values.indexed)
        CgmReading(
          recordedAt: start.add(Duration(minutes: i * step)),
          source: CgmRecordSource.vendor,
          valueMgdl: value,
        ),
    ];
    final climb = <double>[
      100,
      100,
      100,
      117,
      121,
      120,
      118,
      117,
      100,
      100,
      100,
    ];
    expect(comparisonCrests(trace(climb)), [
      start.add(const Duration(minutes: 4)),
    ]);
    expect(comparisonCrests(trace(climb, step: 7)), isEmpty);
    for (final step in [1, 5]) {
      final jump = trace([100, 100, 100, 150, 100, 100, 100], step: step);
      expect(comparisonCrests(jump), isEmpty);
      final result = auditRises(jump);
      expect(result['isolatedShort'], step == 1 ? 1 : 0);
      expect(result['isolatedSparse'], step == 5 ? 1 : 0);
      expect(result['corrections'], 1);
      expect(result['correctionErrors'], 0);
    }
  });

  if (Platform.environment[replayVariable]?.isNotEmpty != true) return;
  test('compare private sessions with an independent median screen', () {
    for (final readings in loadExportReplays(end: DateTime.now())) {
      expect(readings.isNotEmpty, isTrue);
      final result = auditRises(readings);
      expect(result['timerDisagreements'], 0);
      expect(result['correctionErrors'], 0);
      if (Platform.environment['OPENGLUCOSE_REPLAY_AUDIT'] == '1') {
        debugPrint('Replay audit $result');
      }
    }
  });

  testWidgets('replay each local export in a separate dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final end = DateTime.now();
    final sessions = loadExportReplays(end: end);
    // Boolean assertions keep values, timestamps and file names out of reports.
    expect(sessions.isNotEmpty, isTrue);
    await tester.pumpWidget(ReplayDashboard(sessions: sessions, end: end));
    for (final (index, readings) in sessions.indexed) {
      expect(readings.isNotEmpty, isTrue);
      expect(readings.last.recordedAt!.isAtSameMomentAs(end), isTrue);
      expect(readings.every((r) => (r.sensorMinute ?? 60) >= 60), isTrue);
      await tester.tap(find.byKey(ValueKey('replaySession$index')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Local CSV replay'), findsOneWidget);
      expect(find.textContaining('Just now'), findsNothing);
      final chart = tester.widget<CgmDashboardChart>(
        find.byType(CgmDashboardChart),
      );
      expect(identical(chart.readings, readings), isTrue);
      expect(chart.events.isEmpty, isTrue);
      // Short exports can omit the day button. Choose the longest
      // available window up to one day.
      for (final hours in [24, 12, 6]) {
        final button = find.text('${hours}h');
        if (button.evaluate().isEmpty) continue;
        await tester.tap(button);
        await tester.pumpAndSettle();
        break;
      }
      final status = FastingStatus.from(
        plan: const FastingPlan(enabled: true),
        readings: readings,
        events: const [],
        preferences: chart.preferences,
        now: end,
      );
      final top = status.rise?.highest.reading.recordedAt;
      final questions = find.byIcon(Icons.question_mark_rounded);
      if (top != null && end.difference(top) <= const Duration(hours: 24)) {
        expect(questions.evaluate().length, inInclusiveRange(1, 3));
        // The icon ignores pointers. Its surrounding 44px target handles taps.
        await tester.tapAt(tester.getCenter(questions.first));
        await tester.pumpAndSettle();
        final inspector = tester.widget<ChartPeakInspector>(
          find.byType(ChartPeakInspector),
        );
        expect(
          inspector.peaks[inspector.index].highest.reading.recordedAt == top,
          isTrue,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
      } else {
        expect(questions, findsNothing);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  test('replay checks confirmed peaks and inferred food in both units', () {
    for (final readings in loadExportReplays(end: DateTime.now())) {
      expect(readings.isNotEmpty, isTrue);
      for (
        var now = readings.last.recordedAt!;
        !now.isBefore(readings.first.recordedAt!);
        now = now.subtract(const Duration(hours: 6))
      ) {
        final from = now.subtract(const Duration(hours: 24));
        final window = readings.where((reading) {
          final at = reading.recordedAt!;
          return !at.isBefore(from) && !at.isAfter(now);
        }).toList();
        List<int>? reference;
        for (final unit in GlucoseUnit.values) {
          final prefs = DisplayPreferences(unit: unit);
          final series = ChartSeries(
            readings: window,
            preferences: prefs,
            minutes: Duration.minutesPerDay,
            now: now,
            forDisplay: false,
          );
          final peaks = chartPeaks(series, prefs, includeUnfinished: true);
          final times = [for (final peak in peaks) peak.highest.position];
          reference ??= times;
          expect(listEquals(reference, times), isTrue);
          for (final peak in peaks) {
            expect(
              [peak.before, peak.highest, peak.after].every(
                (sample) => isConfirmedGlucose(sample.reading),
              ),
              isTrue,
            );
          }
          final status = FastingStatus.from(
            plan: const FastingPlan(enabled: true),
            readings: window,
            events: const [],
            preferences: prefs,
            now: now,
          );
          expect(status.foodAt != null, status.estimated);
          if (status.foodAt case final food?) {
            expect(
              window.any((r) => isConfirmedGlucose(r) && r.recordedAt == food),
              isTrue,
            );
          }
          if (status.rise case final rise?) {
            expect(times.contains(rise.highest.position), isTrue);
          }
        }
      }
    }
  });
}
