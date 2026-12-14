import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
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
