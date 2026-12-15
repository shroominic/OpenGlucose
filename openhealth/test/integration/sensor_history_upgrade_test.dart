import 'dart:convert';
import 'dart:io';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/cgm_driver_registry.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/health_state_store_io.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/sensor_driver_policy.dart';
import 'package:openglucose/src/trends/glance_trends.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Freeze v0.1.7 on-disk keys, filenames and JSON independently of the current
// serializers. All three synthetic sessions intentionally reuse one sensor.
const _storageKey = 'serial:fixture';
const _activeKey = 'openHealth.history.$_storageKey';
const Map<String, Object?> _sensor = {
  'driverId': 'aidex',
  'deviceId': 'fixture',
  'displayName': 'Synthetic sensor',
  'storageKey': _storageKey,
  'rssi': -50,
  'capabilities': {
    'supportsDirectBle': true,
    'supportsVendorPairing': true,
    'supportsAdvertisementGlucose': true,
    'supportsHistory': true,
    'supportsRawHistory': true,
    'supportsCalibration': true,
    'supportsDiagnostics': true,
    'supportsUnsafeAdmin': true,
    'supportsCommunicationInterval': true,
    'supportsAutoUpdateControl': true,
  },
  'advertisement': null,
  'notes': null,
  'metadata': {'serial': 'fixture'},
};

typedef _Row = Map<String, Object?>;

List<_Row> _readings(DateTime start, int base) => [
  for (final minute in [15, 90, 120])
    {
      'valueMgdl': base + minute / 10,
      'source': minute == 15 ? 'broadcast' : 'vendor',
      'sensorMinute': minute,
      'recordedAt': start.add(Duration(minutes: minute)).toIso8601String(),
      'rawValue': base * 10 + minute,
      'qualifier': 1,
      'isDisplayProvisional': minute == 15,
    },
];

_Row _archive(DateTime start, String reason) {
  final id = base64Url
      .encode(utf8.encode('aidex|$_storageKey|${start.millisecondsSinceEpoch}'))
      .replaceAll('=', '');
  return {
    'id': id,
    'historyKey': 'openHealth.history.archive.$id',
    'storageKey': _storageKey,
    'driverId': 'aidex',
    'deviceId': 'fixture',
    'displayName': 'Synthetic sensor',
    'serial': 'fixture',
    'model': 'Sample',
    'firmware': 'Test',
    'reason': reason,
    'readingCount': 3,
    'startedAt': start.toIso8601String(),
    'endedAt': start.add(const Duration(hours: 3)).toIso8601String(),
    'lastReadingAt': start.add(const Duration(hours: 2)).toIso8601String(),
  };
}

class _OfflineDriver extends Fake implements CgmDriver {
  @override
  String get driverId => 'aidex';
}

class _OfflineRadio extends Fake implements BleTransport {}

class _LocalExport extends Fake implements GlucoseExporter {
  @override
  bool get isSupported => true;

  @override
  Future<HealthExportResult> export(
    List<CgmReading> readings, {
    DateTime? since,
  }) async => HealthExportResult(
    status: HealthExportStatus.ok,
    written: readings.length,
    latestReadingAt: readings.single.recordedAt,
  );
}

void main() {
  testWidgets(
    '0.1.7 active and archived sessions survive upgrade, export and relaunch',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('sensor-upgrade-');
      addTearDown(() => root.deleteSync(recursive: true));
      final state = '${root.path}/OpenGlucose/RestrictedHealthState';
      Directory('$state/HistoryBlobs').createSync(recursive: true);
      File blob(String key) => File(
        '$state/HistoryBlobs/history-${sha256.convert(utf8.encode(key))}.blob',
      );
      final now = DateTime.now().toUtc();
      final active = DateTime.utc(now.year, now.month, now.day, now.hour - 3);
      final first = active.subtract(const Duration(days: 40));
      final second = active.subtract(const Duration(days: 3));
      final archives = [
        _archive(first, 'replaced'),
        _archive(second, 'disconnected'),
      ];
      final histories = {
        archives.first['historyKey']! as String: _readings(first, 90),
        archives.last['historyKey']! as String: _readings(second, 100),
        _activeKey: _readings(active, 110),
      };
      for (final entry in histories.entries) {
        blob(entry.key).writeAsStringSync(jsonEncode(entry.value));
      }
      final watermark = active.add(const Duration(minutes: 90));
      File('$state/restricted-health-state.json').writeAsStringSync(
        jsonEncode({
          'schemaVersion': 3,
          'values': {
            'openHealth.lastSensor': jsonEncode(_sensor),
            'openHealth.sensorArchive': jsonEncode(archives),
            'openHealth.healthExport.watermarkMs': watermark
                .millisecondsSinceEpoch
                .toString(),
          },
        }),
      );
      SharedPreferences.setMockInitialValues({
        'openHealth.onboarding.completed': true,
        'openHealth.healthExport.enabled': true,
      });
      final preferences = await SharedPreferences.getInstance();
      final recent = [
        ...histories[archives.last['historyKey']]!.skip(1),
        ...histories[_activeKey]!.skip(1),
      ];

      // Open a fresh store each time. Cached readings must not hide file loss.
      for (final firstLaunch in [true, false]) {
        late final FileHealthStateStore store;
        await tester.runAsync(() async {
          store = FileHealthStateStore(
            legacyPreferences: preferences,
            directoryProvider: () async => root,
            requiresBackupExclusion: false,
          );
          await store.initialize();
        });
        final controller = CgmAppController(
          preferences: preferences,
          driver: CgmDriverRegistry(
            transport: _OfflineRadio(),
            registrations: [
              CgmDriverRegistration(
                driver: _OfflineDriver(),
                scanServiceUuids: const ['F00D'],
                discover: (_) => null,
                policy: SensorDriverPolicy.aidex,
              ),
            ],
          ),
          healthStateStore: store,
        );
        final export = HealthExportController(
          preferences: preferences,
          healthStateStore: store,
          service: _LocalExport(),
        );
        try {
          await tester.runAsync(controller.initialize);
          export.initialize();
          final snapshot = controller.snapshot!;
          expect(snapshot.sensor.toJson(), _sensor);
          expect(
            snapshot.history.map((r) => r.toJson()),
            histories[_activeKey],
          );
          expect(
            controller.archivedSensors.map((s) => s.toJson()),
            archives.reversed,
          );
          for (final session in controller.archivedSensors) {
            final rows = controller.readingsForArchivedSensor(session);
            expect(rows.map((r) => r.toJson()), histories[session.historyKey]);
          }

          await tester.pumpWidget(
            OpenGlucoseApp(
              controller: controller,
              healthExport: export,
              preferences: preferences,
            ),
          );
          final dashboard = tester.widget<GlanceDashboard>(
            find.byType(GlanceDashboard),
          );
          expect(
            dashboard.readings.map((r) => r.toJson()),
            histories[_activeKey]!.skip(1),
          );

          // New precise export progress shares the history directory. Writing
          // it must not edit or remove any existing sensor's record.
          expect(
            export.pendingCount(controller.visibleHistory),
            firstLaunch ? 1 : 0,
          );
          if (firstLaunch) {
            final result = await tester.runAsync(
              () => export.syncNow(controller.visibleHistory),
            );
            expect(result?.status, HealthExportStatus.ok);
            expect(
              blob('openHealth.healthExport.progress.v1').existsSync(),
              isTrue,
            );
          }
          for (final entry in histories.entries) {
            expect(blob(entry.key).readAsStringSync(), jsonEncode(entry.value));
          }
          if (!firstLaunch) {
            await tester.tap(find.byKey(const ValueKey('glance-trends')));
            await tester.pump();
            final trends = tester.widget<GlanceTrends>(
              find.byType(GlanceTrends),
            );
            // The 40-day-old archive is intact but outside every Trends window.
            expect(trends.readings.map((r) => r.toJson()), recent);
          }
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          export.dispose();
          controller.dispose();
        }
      }
    },
    tags: 'integration',
  );
}
