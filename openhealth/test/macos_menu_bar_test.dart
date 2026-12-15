import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/macos_menu_bar.dart';
import 'package:openglucose/src/session_presentation.dart';

void main() {
  final now = DateTime.utc(2026, 1, 3, 12);
  final sensor = DiscoveredSensor(
    driverId: 'aidex',
    deviceId: 'fixture',
    displayName: 'Test sensor',
    storageKey: 'fixture',
    rssi: -50,
    capabilities: const CgmCapabilities(),
  );
  final reading = CgmReading(
    valueMgdl: 101.2,
    recordedAt: now,
    sensorMinute: 120,
    source: CgmRecordSource.vendor,
  );
  final ready = CgmSessionSnapshot(
    stage: CgmSyncStage.ready,
    statusText: 'Ready',
    sensor: sensor,
    capabilities: sensor.capabilities,
    latestReading: reading,
  );

  MacosMenuBarReading? render(CgmSessionSnapshot snapshot, {int? restored}) =>
      currentMacosMenuBarReading(
        snapshot: snapshot,
        preferences: const DisplayPreferences(),
        now: now,
        restoredThroughMinute: restored,
      );

  CgmReading earlier(int minutes, {double? value}) => reading.copyWith(
    recordedAt: now.subtract(Duration(minutes: minutes)),
    sensorMinute: reading.sensorMinute! - minutes,
    valueMgdl: value,
  );

  test('sends localized change with an independent earlier deadline', () {
    final history = [earlier(1, value: 92.2), reading];
    final snapshot = ready.copyWith(history: history);
    final menu = currentMacosMenuBarReading(
      snapshot: snapshot,
      preferences: const DisplayPreferences(unit: GlucoseUnit.mmolL),
      language: AppLanguage.french,
      now: now,
    );
    expect(menu!.toMap(), {
      'text': '5,6 mmol/L',
      'recordedAtMs': now.millisecondsSinceEpoch,
      'expiresAtMs': now
          .add(const Duration(minutes: 10))
          .millisecondsSinceEpoch,
      'trend': '↑',
      'delta': '+0,5',
      'trendExpiresAtMs': now
          .add(const Duration(minutes: 9))
          .millisecondsSinceEpoch,
    });
    final nearlyExpired = currentMacosMenuBarReading(
      snapshot: snapshot,
      preferences: const DisplayPreferences(),
      now: now.add(const Duration(minutes: 9)),
    );
    expect(nearlyExpired!.change, isNull);
    final sensorEnd = now.add(const Duration(minutes: 2));
    final ending = render(
      snapshot.copyWith(
        sessionInfo: CgmSessionInfo(
          sessionStart: sensorEnd.subtract(kSensorLifeDuration),
        ),
      ),
    );
    expect(ending!.change!.expiresAtMs, sensorEnd.millisecondsSinceEpoch);
  });

  test('trace uses an hour ending at the reading, without raw history', () {
    final latest = reading.copyWith(valueMgdl: 110);
    final snapshot = ready.copyWith(
      latestReading: latest,
      history: [
        earlier(60, value: 100),
        earlier(59, value: 100),
        earlier(1, value: 110),
        latest,
      ],
    );
    final result = currentMacosMenuBarReading(
      snapshot: snapshot,
      preferences: const DisplayPreferences(),
      now: now.add(const Duration(minutes: 3)),
    );
    expect(result!.toMap(), {
      'text': '110 mg/dL',
      'recordedAtMs': now.millisecondsSinceEpoch,
      'expiresAtMs': now
          .add(const Duration(minutes: 10))
          .millisecondsSinceEpoch,
      'trend': '→',
      'delta': '',
      'trendExpiresAtMs': now
          .add(const Duration(minutes: 9))
          .millisecondsSinceEpoch,
      'trace': [
        [0, .625, 0],
        [1 / 60, .625, 1],
        [59 / 60, .375, 0],
        [1, .375, 1],
      ],
    });
    final scaled = currentMacosMenuBarReading(
      snapshot: snapshot,
      preferences: const DisplayPreferences(calibrationScale: 2),
      now: now,
    );
    expect((scaled!.toMap()['trace']! as List).last, [1, .25, 1]);
  });

  test('trace and change never cross invalid or unconfirmed samples', () {
    for (final skipped in [
      earlier(1).copyWith(isDisplayProvisional: true),
      earlier(1).copyWith(source: CgmRecordSource.raw),
      earlier(1).copyWith(source: CgmRecordSource.calibration),
      earlier(1).copyWith(valueMgdl: double.nan),
      earlier(1).copyWith(sensorMinute: 20),
      const CgmReading(valueMgdl: 100, source: CgmRecordSource.vendor),
    ]) {
      final result = render(
        ready.copyWith(history: [earlier(3), earlier(2), skipped, reading]),
      );
      expect(result!.change, isNull);
      final trace = result.toMap()['trace']! as List<List<double>>;
      expect(trace.map((point) => point.last), [0, 1, 0]);
    }
  });

  test('restored and cropped records cannot contribute to a change', () {
    final snapshot = ready.copyWith(
      history: [earlier(2), earlier(1), reading],
    );
    final payloads = [
      render(snapshot, restored: 119),
      currentMacosMenuBarReading(
        snapshot: snapshot,
        preferences: const DisplayPreferences(),
        restoredThroughTime: earlier(1).recordedAt,
        now: now,
      ),
      currentMacosMenuBarReading(
        snapshot: snapshot,
        preferences: const DisplayPreferences(cropFirstSamples: 2),
        now: now,
      ),
    ];
    for (final payload in payloads) {
      expect(payload!.toMap().keys, ['text', 'recordedAtMs', 'expiresAtMs']);
    }
  });

  test(
    'uses the sensor cadence and preserves holes after clock correction',
    () {
      final snapshot = ready.copyWith(
        sessionInfo: const CgmSessionInfo(
          sampleIntervalMinutes: 5,
          warmupMinutes: 0,
        ),
        history: [
          earlier(61),
          earlier(10, value: 102),
          earlier(5, value: 106.2),
          reading,
        ],
      );
      final result = render(snapshot)!;
      expect(result.change!.symbol, '↘');
      expect(result.change!.delta, '-5');
      final points = result.toMap()['trace']! as List<List<double>>;
      expect(points.map((point) => point.last), [0, 1, 1]);

      final rebased = render(
        snapshot.copyWith(
          history: [
            earlier(10).copyWith(sensorMinute: 105),
            earlier(5).copyWith(sensorMinute: 110),
            reading,
          ],
        ),
      )!;
      expect(rebased.change, isNull);
      final split = rebased.toMap()['trace']! as List<List<double>>;
      expect(split.map((point) => point.last), [0, 1, 0]);
    },
  );

  test(
    'missing or conflicting endpoints and disjoint histories omit detail',
    () {
      for (final history in [
        [earlier(5), earlier(3), reading],
        [earlier(3), earlier(2), earlier(1)],
        [earlier(2), earlier(1), reading.copyWith(valueMgdl: 100)],
        [earlier(2), earlier(1), reading.copyWith(sensorMinute: 121)],
        [earlier(2), earlier(1), reading.copyWith(isDisplayProvisional: true)],
        [earlier(1), earlier(2), reading],
        [earlier(1), earlier(1), reading],
      ]) {
        final result = render(ready.copyWith(history: history));
        expect(result!.toMap().keys, ['text', 'recordedAtMs', 'expiresAtMs']);
      }
    },
  );

  test('only the most recent 61 normalized points cross the channel', () {
    final samples = [
      for (var i = 100; i > 0; i--)
        reading.copyWith(
          recordedAt: now.subtract(Duration(seconds: i * 30)),
          sensorMinute: 120 - i,
        ),
      reading,
    ];
    final result = render(
      ready.copyWith(
        history: samples,
        sessionInfo: const CgmSessionInfo(warmupMinutes: 0),
      ),
    );
    final points = result!.toMap()['trace']! as List<List<double>>;
    expect(points, hasLength(61));
    expect(points.first, [.5, .5, 0]);
    expect(points.last, [1, .5, 1]);
  });

  test(
    'identical plots deduplicate, changed backfill and disconnect publish',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('com.openglucose.app/macos_status');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final menu = MacosMenuBar();
      final snapshot = ready.copyWith(
        history: [earlier(2), earlier(1), reading],
      );
      await menu.setReading(render(snapshot));
      await menu.setReading(render(snapshot));
      expect(calls, hasLength(1));
      final before = calls.single.arguments as Map;
      expect(before['trace'], hasLength(3));
      await menu.setReading(
        render(snapshot.copyWith(history: [earlier(3), ...snapshot.history])),
      );
      await menu.setReading(null);
      await menu.setReading(null);
      expect(calls, hasLength(3));
      expect((calls[1].arguments as Map)['trace'], hasLength(4));
      expect(calls.last.arguments, isNull);
    },
  );

  test('clears at the stale deadline and rejects future or missing times', () {
    final cutoff = now.subtract(const Duration(minutes: 10));
    expect(
      render(
        ready.copyWith(latestReading: reading.copyWith(recordedAt: cutoff)),
      ),
      isNull,
    );
    expect(
      render(
        ready.copyWith(
          latestReading: reading.copyWith(
            recordedAt: cutoff.add(const Duration(seconds: 1)),
          ),
        ),
      )?.expiresAtMs,
      now.add(const Duration(seconds: 1)).millisecondsSinceEpoch,
    );
    expect(
      render(
        ready.copyWith(
          latestReading: reading.copyWith(
            recordedAt: now.add(const Duration(seconds: 1)),
          ),
        ),
      ),
      isNull,
    );
    expect(
      render(
        ready.copyWith(
          latestReading: const CgmReading(
            valueMgdl: 108,
            source: CgmRecordSource.vendor,
          ),
        ),
      ),
      isNull,
    );
  });

  test('clears inactive, warming, provisional and cached values', () {
    for (final stage in CgmSyncStage.values.where(
      (v) => v != CgmSyncStage.ready,
    )) {
      expect(render(ready.copyWith(stage: stage)), isNull);
    }
    final unavailable = [
      ready.copyWith(sessionInfo: const CgmSessionInfo(elapsedMinutes: 15)),
      ready.copyWith(sessionInfo: const CgmSessionInfo(sessionStopped: true)),
      ready.copyWith(latestReading: reading.copyWith(sensorMinute: 10)),
      ready.copyWith(
        latestReading: reading.copyWith(isDisplayProvisional: true),
      ),
      ready.copyWith(health: const CgmHealthSnapshot(expired: true)),
      ready.copyWith(health: const CgmHealthSnapshot(signalLost: true)),
      ready.copyWith(health: const CgmHealthSnapshot(error: true)),
      ready.copyWith(lastError: 'test'),
      CgmSessionSnapshot(
        stage: CgmSyncStage.ready,
        statusText: 'Test history',
        sensor: sensor,
        capabilities: sensor.capabilities,
        history: [reading],
      ),
    ];
    for (final snapshot in unavailable) {
      expect(render(snapshot), isNull);
    }
    expect(render(ready, restored: 120), isNull);
    expect(render(ready, restored: 119)?.text, '101 mg/dL');
  });

  test('time-only sessions need a reading after the prior connection', () {
    final sample = CgmReading(
      valueMgdl: 100,
      source: CgmRecordSource.standard,
      recordedAt: now,
    );
    MacosMenuBarReading? menu(DateTime previous) => currentMacosMenuBarReading(
      snapshot: ready.copyWith(latestReading: sample),
      preferences: const DisplayPreferences(),
      now: now,
      restoredThroughTime: previous,
    );
    expect(menu(now), isNull);
    expect(menu(now.subtract(const Duration(minutes: 1)))?.text, '100 mg/dL');
    expect(
      render(ready.copyWith(latestReading: sample), restored: 119),
      isNull,
    );
  });

  test('shortens the live deadline to the driver-reported lifetime', () {
    final endsAt = now.add(const Duration(minutes: 2));
    final aboutToExpire = ready.copyWith(
      sessionInfo: CgmSessionInfo(
        sessionStart: endsAt.subtract(const Duration(days: 7)),
        expectedLifetimeMinutes: 7 * Duration.minutesPerDay,
      ),
    );
    expect(render(aboutToExpire)?.expiresAtMs, endsAt.millisecondsSinceEpoch);
    expect(
      render(
        aboutToExpire.copyWith(
          sessionInfo: aboutToExpire.sessionInfo.copyWith(
            sessionStart: now.subtract(const Duration(days: 7)),
          ),
        ),
      ),
      isNull,
    );
  });

  test('applies display calibration and expires when the sensor expires', () {
    final endsAt = now.add(const Duration(minutes: 2));
    final result = currentMacosMenuBarReading(
      snapshot: ready.copyWith(
        sessionInfo: CgmSessionInfo(
          sessionStart: endsAt.subtract(kSensorLifeDuration),
        ),
      ),
      preferences: const DisplayPreferences(
        unit: GlucoseUnit.mmolL,
        calibrationOffset: 7,
      ),
      now: now,
    );
    expect(result?.text, '6.0 mmol/L · Adjusted');
    expect(result?.expiresAtMs, endsAt.millisecondsSinceEpoch);
  });
}
