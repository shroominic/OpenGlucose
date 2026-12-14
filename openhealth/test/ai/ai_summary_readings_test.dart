import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/ai/ai_settings_pane.dart';
import 'package:openglucose/src/ai/ai_summary_readings.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/sensor_archive.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ArchiveDriver implements CgmDriver {
  @override
  String get driverId => 'fixture';

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) async* {}

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) =>
      throw StateError('Unexpected connection');
}

const _preferences = DisplayPreferences(
  calibrationScale: 1.1,
  calibrationOffset: 5,
  targetLowMgdl: 81,
  targetHighMgdl: 125,
);

List<CgmReading> _samples(DateTime now, {required bool conflict}) {
  final rows = List.generate(
    24,
    (i) => CgmReading(
      valueMgdl: 100,
      recordedAt: now.subtract(Duration(minutes: 15 + 32 * i)),
      sensorMinute: 1000 - 32 * i,
      source: CgmRecordSource.vendor,
    ),
  );
  return [
    ...rows,
    rows[10].copyWith(
      recordedAt: rows[10].recordedAt!.toUtc(),
      valueMgdl: conflict ? 130 : 100,
    ),
    rows[10].copyWith(source: CgmRecordSource.standard),
    rows[15].copyWith(valueMgdl: 170, isDisplayProvisional: true),
  ];
}

void main() {
  test(
    'adjusted duplicates count once and conflicting instants do not count',
    () {
      final now = DateTime.utc(2026, 6, 20);
      for (final conflict in [false, true]) {
        final rows = _samples(now, conflict: conflict);
        for (final input in [rows, rows.reversed]) {
          final samples = aiSummaryReadings(input, _preferences, now);
          expect(samples, hasLength(conflict ? 23 : 24));
          expect(
            samples.map((r) => r.valueMgdl),
            everyElement(closeTo(115, 1e-8)),
          );
          expect(rows.first.valueMgdl, 100);
          final coverage = GlucoseAnalytics.assessCoverage(
            samples,
            AnalyticsTimeframe.last24h,
            now: now,
          );
          expect(coverage.isSufficient, !conflict);
        }
      }
    },
  );

  testWidgets('Settings retains archive conflicts through AI preflight', (
    tester,
  ) async {
    final now = DateTime.now();
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final rows = _samples(now, conflict: true);
    final archive = ArchivedSensorSession(
      id: 'fixture',
      historyKey: 'openHealth.history.archive.fixture',
      storageKey: 'fixture',
      driverId: 'fixture',
      deviceId: 'fixture',
      displayName: 'Fixture',
      reason: SensorArchiveReason.replaced,
      readingCount: rows.length,
      startedAt: now.subtract(const Duration(days: 1)),
      endedAt: now,
      lastReadingAt: rows.first.recordedAt,
    );
    SharedPreferences.setMockInitialValues({
      'openHealth.onboarding.completed': true,
      'openHealth.displayPreferences': jsonEncode(_preferences.toJson()),
      'openHealth.sensorArchive': jsonEncode([archive.toJson()]),
      archive.historyKey: jsonEncode(rows.map((r) => r.toJson()).toList()),
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = CgmAppController(
      preferences: preferences,
      driver: _ArchiveDriver(),
    );
    await controller.initialize();
    addTearDown(controller.dispose);
    final at = rows[10].recordedAt!;
    expect(
      controller.allHistoricalReadings
          .where((row) => row.recordedAt!.isAtSameMomentAs(at))
          .map((r) => r.valueMgdl)
          .toSet(),
      {100, 130},
    );
    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        preferences: preferences,
        healthExport: HealthExportController(
          preferences: preferences,
          writesAllowed: false,
        )..initialize(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('AI & models'),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('AI & models'));
    await tester.pumpAndSettle();
    final pane = tester.widget<AiSettingsPane>(find.byType(AiSettingsPane));
    expect(pane.recentReadings, hasLength(23));
    expect(
      pane.recentReadings.map((r) => r.valueMgdl),
      everyElement(closeTo(115, 1e-8)),
    );
    expect(pane.bounds.lowMgdl, 81);
    expect(pane.bounds.highMgdl, 125);
    expect(
      controller.readingsForArchivedSensor(archive),
      hasLength(rows.length),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
