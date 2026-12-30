import 'package:cgm_core/cgm_core.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/live_activity_payload.dart';
import 'package:openglucose/src/session_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toMap omits an unavailable reading timestamp', () {
    const payload = LiveActivityPayload(
      sensorName: 'Demo sensor',
      stageCode: 'pending',
      stageLabel: 'Connecting',
      valueText: '--',
      unitText: 'mg/dL',
      lastReadingText: '--',
      lifeText: '',
      detailText: 'Waiting for glucose update',
      trendSymbol: '',
      deltaText: '',
      isStale: false,
    );

    expect(payload.toMap(), isNot(contains('recordedAtIso8601')));
  });

  test('live payload rejects unconfirmed, expired and future readings', () {
    final now = DateTime.utc(2026, 4, 13, 6, 58);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-1',
      displayName: 'LinX-222224SBWM',
      storageKey: 'aidex:sensor-1',
      rssi: -45,
      capabilities: const CgmCapabilities(
        supportsDirectBle: true,
        supportsHistory: true,
      ),
    );
    final latest = CgmReading(
      valueMgdl: 72,
      source: CgmRecordSource.vendor,
      sensorMinute: 123,
      recordedAt: now.add(const Duration(minutes: 1)),
    );
    final snapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Live',
      sensor: sensor,
      capabilities: sensor.capabilities,
      latestReading: latest,
      history: <CgmReading>[latest],
      sessionInfo: CgmSessionInfo(
        sessionStart: now.subtract(const Duration(days: 6)),
      ),
    );

    final advertised = snapshot.copyWith(
      lastAdvertisement: const CgmAdvertisement(
        payloadHex: '',
        displayValueMgdl: 123,
      ),
    );
    for (final candidate in <CgmReading?>[
      null,
      latest,
      latest.copyWith(recordedAt: now, isDisplayProvisional: true),
      latest.copyWith(recordedAt: now, source: CgmRecordSource.raw),
      latest.copyWith(recordedAt: now.subtract(const Duration(minutes: 10))),
    ]) {
      expect(
        shouldPublishLiveActivity(
          snapshot: advertised,
          latestReading: candidate,
          now: now,
        ),
        isFalse,
      );
      final payload = buildLiveActivityPayload(
        snapshot: advertised,
        latestReading: candidate,
        preferences: const DisplayPreferences(),
        now: now,
      );
      expect(payload.recordedAtIso8601, isNull);
      expect(payload.valueText, anyOf('--', '…'));
      expect(payload.lastReadingText, '--');
      expect(payload.trendSymbol, isEmpty);
    }
  });

  test('buildLiveActivityPayload emits the warmup countdown', () {
    final now = DateTime.utc(2026, 8, 14, 7);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-warmup',
      displayName: 'AiDEX sensor',
      storageKey: 'aidex:sensor-warmup',
      rssi: -47,
      capabilities: const CgmCapabilities(
        supportsDirectBle: true,
        supportsHistory: true,
      ),
    );
    final snapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Warming up',
      sensor: sensor,
      capabilities: sensor.capabilities,
      sessionInfo: CgmSessionInfo(
        sessionStart: now.subtract(const Duration(minutes: 3)),
        warmupMinutes: 60,
      ),
    );

    final payload = buildLiveActivityPayload(
      snapshot: snapshot,
      latestReading: null,
      preferences: const DisplayPreferences(),
      now: now,
    );

    expect(payload.stageCode, 'progress');
    expect(payload.sensorName, liveSurfaceBrandName);
    expect(payload.stageLabel, 'WARMUP');
    for (final (language, title, detail) in const [
      (AppLanguage.spanish, 'CALENTAMIENTO', 'En calentamiento'),
      (AppLanguage.german, 'AUFWÄRMPHASE', 'Aufwärmphase läuft'),
      (AppLanguage.french, 'PRÉCHAUFFAGE', 'Préchauffage en cours'),
    ]) {
      final localized = buildLiveActivityPayload(
        snapshot: snapshot,
        latestReading: null,
        preferences: const DisplayPreferences(),
        language: language,
        now: now,
      );
      expect(localized.toMap()['languageCode'], language.locale.languageCode);
      expect(localized.stageLabel, title);
      expect(localized.detailText, detail);
      expect(localized.isWarmup, isTrue);
      expect(localized.valueText, payload.valueText);
      expect(localized.stageCode, payload.stageCode);
      expect(localized.recordedAtIso8601, isNull);
    }
    expect(payload.valueText, '57');
    expect(payload.unitText, 'min');
    expect(payload.lastReadingText, '--');
    expect(payload.recordedAtIso8601, isNull);
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshot,
        latestReading: null,
        now: now,
      ),
      isTrue,
    );
  });

  test('live activity still requires a recent reading outside warmup', () {
    final now = DateTime.utc(2026, 8, 14, 9);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-active',
      displayName: 'AiDEX sensor',
      storageKey: 'aidex:sensor-active',
      rssi: -47,
      capabilities: const CgmCapabilities(supportsDirectBle: true),
    );
    final snapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Connected',
      sensor: sensor,
      capabilities: sensor.capabilities,
      sessionInfo: CgmSessionInfo(
        sessionStart: now.subtract(const Duration(hours: 2)),
        warmupMinutes: 60,
      ),
    );

    expect(
      shouldPublishLiveActivity(
        snapshot: snapshot,
        latestReading: null,
        now: now,
      ),
      isFalse,
    );
    final previous = CgmReading(
      valueMgdl: 100,
      source: CgmRecordSource.broadcast,
      sensorMinute: 119,
      recordedAt: now.subtract(const Duration(minutes: 1)),
    );
    for (final state in const [
      CgmHealthSnapshot(liveReadingRejected: true),
      CgmHealthSnapshot(malfunction: true),
    ]) {
      final blocked = snapshot.copyWith(health: state);
      expect(
        shouldPublishLiveActivity(
          snapshot: blocked,
          latestReading: previous,
          now: now,
        ),
        isFalse,
      );
      final payload = buildLiveActivityPayload(
        snapshot: blocked,
        latestReading: previous,
        now: now,
        preferences: const DisplayPreferences(),
      );
      expect(payload.recordedAtIso8601, isNull);
      expect(payload.valueText, '--');
    }
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshot,
        latestReading: previous,
        now: now,
      ),
      isTrue,
    );
  });

  test(
    'Watch presentation does not publish glucose outside the ready stage',
    () {
      final now = DateTime.utc(2026, 8, 16, 10);
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'sensor-watch-reconnect',
        displayName: 'AiDEX sensor',
        storageKey: 'aidex:sensor-watch-reconnect',
        rssi: -47,
        capabilities: const CgmCapabilities(supportsDirectBle: true),
      );
      final latest = CgmReading(
        valueMgdl: 108,
        source: CgmRecordSource.broadcast,
        sensorMinute: 180,
        recordedAt: now.subtract(const Duration(minutes: 5)),
      );
      final baseSnapshot = CgmSessionSnapshot(
        stage: CgmSyncStage.ready,
        statusText: 'Connected',
        sensor: sensor,
        capabilities: sensor.capabilities,
        latestReading: latest,
        history: <CgmReading>[latest],
        sessionInfo: CgmSessionInfo(
          sessionStart: now.subtract(const Duration(hours: 3)),
        ),
      );

      for (final stage in <CgmSyncStage>[
        CgmSyncStage.scanning,
        CgmSyncStage.connecting,
        CgmSyncStage.bonding,
        CgmSyncStage.pairing,
        CgmSyncStage.activating,
        CgmSyncStage.syncing,
        CgmSyncStage.disconnected,
        CgmSyncStage.error,
      ]) {
        expect(
          shouldPublishLiveActivity(
            snapshot: baseSnapshot.copyWith(stage: stage),
            latestReading: latest,
            now: now,
          ),
          isFalse,
          reason: '$stage must not retain glucose outside an active session',
        );
      }
    },
  );

  test('Watch presentation rejects expired and future values', () {
    final now = DateTime.utc(2026, 8, 16, 10);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-watch-expiry',
      displayName: 'AiDEX sensor',
      storageKey: 'aidex:sensor-watch-expiry',
      rssi: -47,
      capabilities: const CgmCapabilities(supportsDirectBle: true),
    );
    CgmSessionSnapshot snapshotFor(CgmReading reading, CgmSyncStage stage) {
      return CgmSessionSnapshot(
        stage: stage,
        statusText: 'Reconnecting',
        sensor: sensor,
        capabilities: sensor.capabilities,
        latestReading: reading,
        history: <CgmReading>[reading],
        sessionInfo: CgmSessionInfo(
          sessionStart: now.subtract(const Duration(hours: 3)),
        ),
      );
    }

    final expired = CgmReading(
      valueMgdl: 108,
      source: CgmRecordSource.broadcast,
      recordedAt: now.subtract(const Duration(minutes: 16)),
    );
    final future = CgmReading(
      valueMgdl: 109,
      source: CgmRecordSource.broadcast,
      recordedAt: now.add(const Duration(minutes: 3)),
    );
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshotFor(expired, CgmSyncStage.ready),
        latestReading: expired,
        now: now,
      ),
      isFalse,
    );
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshotFor(future, CgmSyncStage.ready),
        latestReading: future,
        now: now,
      ),
      isFalse,
    );
  });

  test('minute 59 is not published after warmup reaches minute 60', () {
    final boundary = DateTime.utc(2026, 8, 14, 8);
    final sessionStart = boundary.subtract(const Duration(minutes: 60));
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-boundary',
      displayName: 'AiDEX sensor',
      storageKey: 'aidex:sensor-boundary',
      rssi: -47,
      capabilities: const CgmCapabilities(supportsDirectBle: true),
    );
    final minute59 = CgmReading(
      valueMgdl: 171,
      source: CgmRecordSource.vendor,
      sensorMinute: 59,
      recordedAt: boundary.subtract(const Duration(minutes: 1)),
    );
    final snapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Warmup complete',
      sensor: sensor,
      capabilities: sensor.capabilities,
      latestReading: minute59,
      history: <CgmReading>[minute59],
      sessionInfo: CgmSessionInfo(
        sessionStart: sessionStart,
        warmupMinutes: 60,
      ),
    );

    final waitingPayload = buildLiveActivityPayload(
      snapshot: snapshot,
      latestReading: null,
      preferences: const DisplayPreferences(),
      now: boundary,
    );

    expect(waitingPayload.stageLabel, 'WAITING');
    expect(waitingPayload.valueText, '…');
    expect(waitingPayload.recordedAtIso8601, isNull);
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshot,
        latestReading: null,
        now: boundary,
      ),
      isFalse,
    );

    final minute60 = CgmReading(
      valueMgdl: 112,
      source: CgmRecordSource.vendor,
      sensorMinute: 60,
      recordedAt: boundary,
    );
    expect(
      shouldPublishLiveActivity(
        snapshot: snapshot.copyWith(latestReading: minute60),
        latestReading: minute60,
        now: boundary,
      ),
      isTrue,
    );
  });

  test('buildLiveActivityPayload exposes sync stage and trend delta', () {
    final now = DateTime.utc(2026, 4, 13, 7, 0);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-2',
      displayName: 'LinX-222224SBWM',
      storageKey: 'aidex:sensor-2',
      rssi: -52,
      capabilities: const CgmCapabilities(
        supportsDirectBle: true,
        supportsHistory: true,
      ),
    );
    final previous = CgmReading(
      valueMgdl: 110,
      source: CgmRecordSource.vendor,
      sensorMinute: 200,
      recordedAt: now.subtract(const Duration(minutes: 5)),
    );
    final latest = CgmReading(
      valueMgdl: 124,
      source: CgmRecordSource.vendor,
      sensorMinute: 205,
      recordedAt: now,
    );
    final snapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Syncing history',
      sensor: sensor,
      capabilities: sensor.capabilities,
      latestReading: latest,
      history: <CgmReading>[previous, latest],
      historySync: const CgmHistorySyncState(
        inProgress: true,
        storedCount: 3500,
        totalAvailable: 7000,
      ),
      sessionInfo: CgmSessionInfo(
        sessionStart: now.subtract(const Duration(days: 2)),
      ),
    );

    final payload = buildLiveActivityPayload(
      snapshot: snapshot,
      latestReading: latest,
      preferences: const DisplayPreferences(),
      now: now,
    );

    expect(payload.stageCode, 'live');
    expect(payload.sensorName, liveSurfaceBrandName);
    expect(payload.stageLabel, 'Connected');
    expect(payload.trendSymbol, '↑');
    expect(payload.deltaText, '+14');
    expect(payload.detailText, 'Updated ${readingTimeText(latest, now: now)}');

    for (final history in [
      [previous, latest.copyWith(isDisplayProvisional: true)],
      [previous.copyWith(isDisplayProvisional: true), latest],
      [previous.copyWith(source: CgmRecordSource.raw), latest],
      [previous, latest.copyWith(valueMgdl: 106)],
      [previous, latest.copyWith(sensorMinute: 204)],
      [
        previous,
        latest.copyWith(recordedAt: now.subtract(const Duration(seconds: 1))),
      ],
      [previous.copyWith(recordedAt: now), latest],
      [
        previous.copyWith(recordedAt: now.subtract(const Duration(minutes: 6))),
        latest,
      ],
      [
        previous.copyWith(recordedAt: now.add(const Duration(seconds: 1))),
        latest,
      ],
    ]) {
      final guarded = buildLiveActivityPayload(
        snapshot: snapshot.copyWith(history: history),
        latestReading: latest,
        preferences: const DisplayPreferences(),
        now: now,
      );
      expect(guarded.valueText, '124');
      expect(guarded.trendSymbol, isEmpty);
      expect(guarded.deltaText, isEmpty);
    }
  });

  test('post-warmup live activity starts and updates with fresh glucose', () {
    final now = DateTime.utc(2026, 8, 15, 10);
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'sensor-live-updates',
      displayName: 'AiDEX sensor',
      storageKey: 'aidex:sensor-live-updates',
      rssi: -44,
      capabilities: const CgmCapabilities(supportsDirectBle: true),
    );
    final first = CgmReading(
      valueMgdl: 112,
      source: CgmRecordSource.broadcast,
      sensorMinute: 60,
      recordedAt: now,
    );
    final baseSnapshot = CgmSessionSnapshot(
      stage: CgmSyncStage.ready,
      statusText: 'Connected',
      sensor: sensor,
      capabilities: sensor.capabilities,
      latestReading: first,
      history: <CgmReading>[first],
      sessionInfo: CgmSessionInfo(
        sessionStart: now.subtract(const Duration(minutes: 60)),
      ),
    );

    expect(
      shouldPublishLiveActivity(
        snapshot: baseSnapshot,
        latestReading: first,
        now: now,
      ),
      isTrue,
    );
    final started = buildLiveActivityPayload(
      snapshot: baseSnapshot,
      latestReading: first,
      preferences: const DisplayPreferences(),
      now: now,
    );
    expect(started.stageCode, 'live');
    expect(started.valueText, '112');
    expect(started.unitText, 'mg/dL');

    final nextTime = now.add(const Duration(minutes: 1));
    final next = CgmReading(
      valueMgdl: 118,
      source: CgmRecordSource.broadcast,
      sensorMinute: 61,
      recordedAt: nextTime,
    );
    final updatedSnapshot = baseSnapshot.copyWith(
      latestReading: next,
      history: <CgmReading>[first, next],
    );
    final updated = buildLiveActivityPayload(
      snapshot: updatedSnapshot,
      latestReading: next,
      preferences: const DisplayPreferences(),
      now: nextTime,
    );

    expect(
      shouldPublishLiveActivity(
        snapshot: updatedSnapshot,
        latestReading: next,
        now: nextTime,
      ),
      isTrue,
    );
    expect(updated.valueText, '118');
    expect(updated.lastReadingText, isNot(started.lastReadingText));
    expect(updated.recordedAtIso8601, nextTime.toIso8601String());
  });

  test(
    'stage label drops the sync percent once history is nearly complete',
    () {
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'sensor-3',
        displayName: 'LinX-222224SBWM',
        storageKey: 'aidex:sensor-3',
        rssi: -48,
        capabilities: const CgmCapabilities(
          supportsDirectBle: true,
          supportsHistory: true,
        ),
      );
      final snapshot = CgmSessionSnapshot(
        stage: CgmSyncStage.ready,
        statusText: 'Syncing history',
        sensor: sensor,
        capabilities: sensor.capabilities,
        historySync: const CgmHistorySyncState(
          inProgress: true,
          storedCount: 6840,
          totalAvailable: 7000,
        ),
      );

      expect(stageLabelForSnapshot(snapshot), 'Setting up');
    },
  );
}
