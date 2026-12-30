import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:test/test.dart';

void main() {
  group('firmware-specific decoding', () {
    CgmSensorProfile<AidexReadingDecoder> route(
      AidexReadingDecoder decoder, {
      String? firmware,
      String? hardware,
      String? software = '1.8.1',
      String manufacturer = 'Microtech Medical',
    }) => CgmSensorProfile(
      protocolFamily: AidexDiscovery.driverId,
      source: CgmSensorVariantSource.deviceInformation,
      manufacturer: manufacturer,
      model: 'GX-01S',
      hardwareRevision: hardware,
      firmwareRevision: firmware,
      softwareRevision: software,
      value: decoder,
    );

    test(
      'selects on each link and uses one decoder for all reading paths',
      () async {
        final first = _CountingDecoder();
        final second = _CountingDecoder();
        final legacy = _CountingDecoder();
        final transport = _FakeBleTransport(
          configureLink: (link, attempt) {
            link.addRevision(AidexUuids.hardwareRevision, 'hardware'.codeUnits);
            link.addRevision(
              AidexUuids.firmwareRevision,
              (attempt == 1 ? 'F-01' : 'F-02').codeUnits,
            );
          },
        );
        final driver = _activationTestDriver(
          transport,
          firmwareRouter: CgmFirmwareRouter([
            route(legacy),
            route(second, firmware: 'F-02', hardware: 'hardware'),
            route(first, firmware: 'F-01', hardware: 'hardware'),
          ]),
        );
        for (final decoder in [first, second]) {
          final session =
              await driver.connect(_activationTestSensor()) as AidexSession;
          try {
            await session.initialize();
            expect(session.currentSnapshot.stage, CgmSyncStage.ready);
            final info = session.currentSnapshot.sessionInfo;
            expect(info.sensorVariant!.manufacturer, info.manufacturer);
            expect(info.sensorVariant!.hardwareRevision, 'hardware');
            expect(
              info.sensorVariant!.firmwareRevision,
              decoder == first ? 'F-01' : 'F-02',
            );
            expect(info.sensorVariant!.softwareRevision, '1.8.1');
            expect(info.firmware, '1.8.1');
            final link = transport.lastConnection;
            expect(
              link.operations,
              containsAllInOrder([
                'read:${AidexUuids.firmwareRevision}',
                'write:${AidexUuids.f001}',
                'setNotify:${AidexUuids.measurement}',
              ]),
            );
            await session.syncHistory();
            await session.refreshLiveData();
            link.emitMeasurementMinute(66);
            await Future<void>.delayed(Duration.zero);
            expect(
              decoder.paths,
              containsAll(['notification', 'broadcast', 'vendor']),
            );
            expect(
              link.operations.where(
                (op) => op == 'read:${AidexUuids.firmwareRevision}',
              ),
              hasLength(1),
            );
            if (decoder == first) expect(second.paths, isEmpty);
            expect(legacy.paths, isEmpty);
          } finally {
            await session.disconnect();
          }
        }
      },
    );

    test(
      'software-only route works on a legacy link without firmware',
      () async {
        final decoder = _CountingDecoder();
        final transport = _FakeBleTransport();
        final session =
            await _activationTestDriver(
                  transport,
                  firmwareRouter: CgmFirmwareRouter([route(decoder)]),
                ).connect(_activationTestSensor())
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(session.currentSnapshot.stage, CgmSyncStage.ready);
        await session.refreshLiveData();
        expect(decoder.paths, contains('broadcast'));
        expect(
          transport.operations,
          isNot(contains('read:${AidexUuids.firmwareRevision}')),
        );
      },
    );

    test('firmware route needs no separate software field', () async {
      final decoder = _CountingDecoder();
      final transport = _FakeBleTransport(
        configureLink: (link, _) {
          link.removeIdentityField(AidexUuids.softwareRevision);
          link.addRevision(AidexUuids.firmwareRevision, 'F-01'.codeUnits);
        },
      );
      final session =
          await _activationTestDriver(
                transport,
                firmwareRouter: CgmFirmwareRouter([
                  route(decoder, firmware: 'F-01', software: null),
                ]),
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      await session.initialize();
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(
        session.currentSnapshot.sessionInfo.sensorVariant!.softwareRevision,
        isNull,
      );
      expect(session.currentSnapshot.sessionInfo.firmware, isEmpty);
      await session.refreshLiveData();
      expect(decoder.paths, contains('broadcast'));
    });

    test(
      'optional identity fields cannot disable the shared legacy codec',
      () async {
        final transport = _FakeBleTransport(
          configureLink: (link, _) {
            link.addRevision(AidexUuids.firmwareRevision, [0xff, 0x01]);
            link.addRevision(AidexUuids.hardwareRevision, []);
            link._reads[AidexUuids.softwareRevision] = Uint8List.fromList(
              ' 1.8.1 '.codeUnits,
            );
          },
        );
        final session =
            await _activationTestDriver(
                  transport,
                ).connect(_activationTestSensor())
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(session.currentSnapshot.stage, CgmSyncStage.ready);
        final variant = session.currentSnapshot.sessionInfo.sensorVariant!;
        expect(variant.firmwareRevision, isNull);
        expect(variant.hardwareRevision, isNull);
        expect(variant.softwareRevision, '1.8.1');
      },
    );

    for (final fault in [
      'padded firmware',
      'missing manufacturer',
      'missing model',
      'missing software',
      'unknown firmware',
      'unreadable firmware',
      'wrong manufacturer',
      'duplicate characteristic',
      'ambiguous profile',
      'malformed revision',
      'wrong service',
      'missing required revision',
    ]) {
      test('$fault stops before vendor writes or decoding', () async {
        final decoder = _CountingDecoder();
        final transport = _FakeBleTransport(
          uninitialized: true,
          configureLink: (link, _) {
            switch (fault) {
              case 'padded firmware':
                link.addRevision(
                  AidexUuids.firmwareRevision,
                  ' F-01'.codeUnits,
                );
              case 'missing manufacturer':
                link.removeIdentityField(AidexUuids.manufacturerName);
              case 'missing model':
                link.removeIdentityField(AidexUuids.modelNumber);
              case 'missing software':
                link.removeIdentityField(AidexUuids.softwareRevision);
              case 'unknown firmware':
                link.addRevision(AidexUuids.firmwareRevision, 'F-99'.codeUnits);
              case 'unreadable firmware':
                link.addRevision(
                  AidexUuids.firmwareRevision,
                  [],
                  readable: false,
                );
              case 'duplicate characteristic':
                link.addRevision(
                  AidexUuids.softwareRevision,
                  '1.8.1'.codeUnits,
                );
              case 'malformed revision':
                link.addRevision(AidexUuids.firmwareRevision, [
                  ...'F-01'.codeUnits,
                  0,
                  1,
                ]);
              case 'wrong service':
                link.addRevision(
                  AidexUuids.firmwareRevision,
                  'F-01'.codeUnits,
                  service: 'FEED',
                );
            }
          },
        );
        final routes = [
          route(decoder, firmware: 'F-01'),
          if (!{'missing required revision', 'wrong service'}.contains(fault))
            route(
              decoder,
              manufacturer: fault == 'wrong manufacturer'
                  ? 'Other'
                  : 'Microtech Medical',
            ),
          if (fault == 'ambiguous profile') route(decoder),
        ];
        final session =
            await _activationTestDriver(
                  transport,
                  firmwareRouter: CgmFirmwareRouter(routes),
                ).connect(
                  _activationTestSensor(
                    allowSessionActivation: true,
                    metadata: const {'firmware': 'F-01'},
                  ),
                )
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        final failure = BleFailure.fromMetadata(
          session.currentSnapshot.metadata,
        )!;
        expect(failure.diagnosticCode, aidexUnsupportedRevisionCode);
        expect(failure.allowsAutomaticRetry, isFalse);
        expect(
          transport.operations.where((op) => op.startsWith('write:')),
          isEmpty,
        );
        expect(
          transport.operations.where((op) => op.startsWith('setNotify:')),
          isEmpty,
        );
        expect(
          transport.operations,
          isNot(contains('setNotify:${AidexUuids.measurement}')),
        );
        expect(transport.operations, contains('disconnect'));
        expect(decoder.paths, isEmpty);
      });
    }

    test(
      'subscription recovery cannot carry a decoder to a changed link',
      () async {
        final transport = _FakeBleTransport(
          configureLink: (link, attempt) => link.addRevision(
            AidexUuids.firmwareRevision,
            'F-0$attempt'.codeUnits,
          ),
          subscribeFailures: [
            (
              uuid: AidexUuids.f003,
              failure: BleFailure(
                kind: BleFailureKind.operationTimedOut,
                operation: BleOperation.subscribe,
                diagnosticCode: 'test.subscribe.timeout',
              ),
            ),
          ],
        );
        final decoder = _CountingDecoder();
        final session =
            await _activationTestDriver(
                  transport,
                  firmwareRouter: CgmFirmwareRouter([
                    route(decoder, firmware: 'F-01'),
                  ]),
                ).connect(_activationTestSensor())
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(transport.connections, hasLength(2));
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        expect(
          transport.lastConnection.operations,
          contains('read:${AidexUuids.firmwareRevision}'),
        );
        expect(
          transport.lastConnection.operations.where(
            (op) => op.startsWith('write:'),
          ),
          isEmpty,
        );
        expect(decoder.paths, isEmpty);
      },
    );
  });

  test('shared and standalone discovery preserve AiDEX identity', () async {
    final transport = _FakeBleTransport();
    final result = await transport.scan().first;
    const discovery = AidexDiscovery();
    final mapped = discovery.mapScanResult(result)!;
    final standalone = await AidexSensorDriver(transport).scan().first;
    expect(mapped.toJson(), standalone.toJson());
    expect(mapped.driverId, 'aidex');
    expect(mapped.storageKey, 'serial:${mapped.metadata['serial']}');
    expect(mapped.capabilities, same(AidexSensorDriver.capabilities));
    expect(AidexDiscovery.scanServiceUuids, [AidexUuids.cgmService]);
  });

  test('a shared CGM service alone does not identify AiDEX', () {
    const discovery = AidexDiscovery();
    expect(
      discovery.mapScanResult(
        const BleScanResult(
          deviceId: 'other',
          deviceName: 'Other sensor',
          rssi: -45,
          serviceUuids: [AidexUuids.cgmService],
        ),
      ),
      isNull,
    );
  });

  test('session initializes, pairs, and syncs vendor history', () async {
    final transport = _FakeBleTransport();
    final driver = AidexSensorDriver(
      transport,
      clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
      timingProfile: const AidexTimingProfile(
        gattGap: Duration.zero,
        postStartSession: Duration.zero,
        postSessionStartWrite: Duration.zero,
        vendorPairTimeout: Duration(seconds: 1),
        vendorCommandTimeout: Duration(seconds: 1),
      ),
    );
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'AA:BB:CC:DD:EE:FF',
      displayName: 'AiDEX-2222293Q2E',
      storageKey: 'serial:2222293Q2E',
      rssi: -40,
      capabilities: const CgmCapabilities(
        supportsDirectBle: true,
        supportsVendorPairing: true,
        supportsHistory: true,
        supportsDiagnostics: true,
        supportsCalibration: true,
        supportsAutoUpdateControl: true,
      ),
      metadata: const <String, String>{'serial': '2222293Q2E'},
    );

    final session = await driver.connect(sensor) as AidexSession;
    final logs = <CgmLogEntry>[];
    final logSubscription = session.logs.listen(logs.add);
    await session.initialize();
    final snapshots = <CgmSessionSnapshot>[];
    final snapshotSubscription = session.snapshots.listen(snapshots.add);
    await session.syncHistory();
    final diagnostics = await session.refreshDiagnostics();
    final ready = session.currentSnapshot;

    expect(
      ready.stage,
      CgmSyncStage.ready,
      reason: 'stage=${ready.stage} error=${ready.lastError}',
    );

    expect(ready.sessionInfo.serial, '2222293Q2E');
    expect(ready.sessionInfo.warmupMinutes, 60);
    expect(ready.sessionInfo.expectedLifetimeMinutes, 15 * 24 * 60);
    expect(ready.sessionInfo.sampleIntervalMinutes, 1);
    final variant = ready.sessionInfo.sensorVariant!;
    expect(variant.source, CgmSensorVariantSource.deviceInformation);
    expect(variant.protocolFamily, 'aidex');
    expect(variant.model, 'GX-01S');
    expect(variant.softwareRevision, '1.8.1');
    expect(variant.softwareRevision, ready.sessionInfo.firmware);
    expect(variant.firmwareRevision, isNull);
    expect(variant.hardwareRevision, isNull);
    expect(variant.region, isNull);
    expect(ready.history.map((reading) => reading.valueMgdl).toList(), <double>[
      85,
      86,
      87,
    ]);
    expect(
      snapshots.any(
        (snapshot) =>
            snapshot.history.isNotEmpty && snapshot.historySync.inProgress,
      ),
      isTrue,
    );
    expect(transport.lastConnection.requestedHistoryIndices, <int>[1, 3]);
    expect(diagnostics, isNotEmpty);

    final calibrations = await session.fetchCalibrations();
    expect(calibrations.length, 2);
    await session.submitCalibration(
      glucoseMgdl: 123,
      recordedAt: DateTime.parse('2026-04-02T04:20:00Z'),
    );

    final interval = await session.getCommunicationInterval();
    expect(interval.current, 1);

    final autoUpdate = await session.getAutoUpdateStatus();
    expect(autoUpdate, isTrue);

    await Future<void>.delayed(Duration.zero);
    final diagnosticText = logs.map((entry) => entry.message).join('\n');
    expect(diagnosticText, isNot(contains(sensor.displayName)));
    expect(diagnosticText, isNot(contains(sensor.deviceId)));
    expect(diagnosticText, isNot(contains('123 mg/dL')));
    expect(diagnosticText, isNot(contains('2026-04-02')));
    expect(diagnosticText, isNot(contains('caf41e38a00ab44dd1ce341c')));
    expect(diagnosticText, isNot(contains('55805684')));

    await snapshotSubscription.cancel();
    await logSubscription.cancel();
    await session.disconnect();
    expect(transport.lastConnection.didVendorUnpair, isFalse);
    expect(transport.lastConnection.didClearBondViaBms, isFalse);
    expect(transport.lastConnection.didRemoveBond, isFalse);
    expect(
      transport.operations,
      containsAllInOrder(<String>[
        'discoverServices',
        'ensureBonded',
        'setNotify:${AidexUuids.f001}',
        'setNotify:${AidexUuids.f003}',
      ]),
    );
  });

  test(
    'session automatically resumes deferred history sync after warmup',
    () async {
      final warmupEndsAt = DateTime.parse('2026-04-02T04:28:10Z');
      final now = warmupEndsAt.subtract(const Duration(minutes: 15));
      final transport = _FakeBleTransport(
        initialSessionStart: warmupEndsAt.subtract(const Duration(minutes: 60)),
        initialElapsedMinutes: 59,
      );
      final driver = AidexSensorDriver(
        transport,
        clock: () => now,
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
          warmupResumePollInterval: Duration(milliseconds: 100),
        ),
      );
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      final syncedSnapshot = session.snapshots.firstWhere(
        (snapshot) => snapshot.historySync.lastSyncAt != null,
      );

      await session.initialize();

      expect(transport.lastConnection.requestedHistoryRangeCount, 0);
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(session.currentSnapshot.lastError, isNull);
      expect(session.currentSnapshot.historySync.inProgress, isFalse);

      // The first scheduled poll still sees the authoritative minute 59. It
      // must reschedule rather than dropping the deferred catch-up.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(transport.lastConnection.requestedHistoryRangeCount, 0);

      final link = transport.lastConnection;
      link.onStatusRead = () => link._statusPayload(60);
      link.emitMeasurementMinute(60);
      final synced = await syncedSnapshot.timeout(const Duration(seconds: 1));

      expect(transport.lastConnection.requestedHistoryRangeCount, 1);
      expect(synced.history, isNotEmpty);

      await session.disconnect();
    },
  );

  for (final source in [CgmRecordSource.standard, CgmRecordSource.broadcast]) {
    for (final outcome in ['healthy', 'fault', 'bad CRC', 'older']) {
      test(
        'warmup gates early ${source.name} until the next status ($outcome)',
        () async {
          final now = DateTime.utc(2026, 4, 2, 6);
          final transport = _FakeBleTransport(
            initialSessionStart: now.subtract(const Duration(minutes: 59)),
            initialElapsedMinutes: 59,
          );
          final driver = AidexSensorDriver(
            transport,
            clock: () => now,
            timingProfile: const AidexTimingProfile(
              gattGap: Duration.zero,
              warmupResumePollInterval: Duration(milliseconds: 60),
            ),
          );
          final session =
              await driver.connect(_activationTestSensor()) as AidexSession;
          addTearDown(session.disconnect);
          await session.initialize();
          final link = transport.lastConnection;
          final emitted = <CgmSessionSnapshot>[];
          final subscription = session.snapshots.listen(emitted.add);
          addTearDown(subscription.cancel);
          final synced = session.snapshots.firstWhere(
            (s) => s.historySync.lastSyncAt != null,
          );
          var reads = 0;
          link.onStatusRead = () {
            if (++reads == 1) {
              if (outcome == 'bad CRC') {
                return link._statusPayload(60)..[5] ^= 1;
              }
              if (outcome == 'older') return link._statusPayload(59);
            }
            return link._statusPayload(60, malfunction: outcome == 'fault');
          };
          // Supply the frame before the status request, not during its read.
          if (source == CgmRecordSource.standard) {
            link.emitMeasurementMinute(60);
            await Future<void>.delayed(Duration.zero);
          } else {
            link.broadcastPayload = [1, 60, 0, 0, 0, 0, 110, 0x80, 2, 0, 0];
            await session.refreshLiveData();
            link.broadcastPayload = [0x55, 0];
          }
          expect(reads, 0);
          expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 59);
          expect(session.currentSnapshot.latestReading, isNull);
          expect(link.requestedHistoryRangeCount, 0);
          final result = await synced.timeout(const Duration(seconds: 2));
          expect(reads, greaterThanOrEqualTo(1));
          expect(result.health.malfunction, outcome == 'fault');
          if (outcome == 'healthy') {
            expect(result.latestReading?.sensorMinute, 60);
            expect(result.latestReading?.source, source);
          } else {
            expect(
              emitted
                  .expand((s) => s.history)
                  .every((r) => r.isDisplayProvisional),
              isTrue,
            );
          }
        },
      );
    }
  }

  test(
    'warmup retries read status even when all live readings are rejected',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final start = now.subtract(const Duration(minutes: 59));
      final transport = _FakeBleTransport(
        initialSessionStart: start,
        initialElapsedMinutes: 59,
      );
      final driver = AidexSensorDriver(
        transport,
        clock: () => now,
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          warmupResumePollInterval: Duration(milliseconds: 20),
        ),
      );
      final session =
          await driver.connect(
                _activationTestSensor(allowSessionActivation: true),
              )
              as AidexSession;
      addTearDown(session.disconnect);
      await session.initialize();
      final link = transport.lastConnection;
      link.broadcastPayload = [1, 60, 0, 0, 0, 0, 109, 0x88, 2, 0, 0];
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      // A late retry must not move the start time to fit a stale counter.
      now = now.add(const Duration(minutes: 25));
      final counters = <int?>[];
      link.onStatusRead = () {
        counters.add(session.currentSnapshot.sessionInfo.elapsedMinutes);
        return switch (counters.length) {
          1 => throw TimeoutException('Status unavailable'),
          2 => [60, 0],
          3 => link._statusPayload(60)..[5] ^= 1,
          4 => link._statusPayload(60, sessionStopped: true),
          5 => link._statusPayload(58),
          6 => link._statusPayload(59),
          _ => link._statusPayload(60),
        };
      };
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 59);
      final recovered = await synced.timeout(const Duration(seconds: 2));
      expect(counters, List.filled(7, 59));
      expect(recovered.sessionInfo.elapsedMinutes, 60);
      expect(recovered.sessionInfo.sessionStart, start);
      expect(recovered.health.liveReadingRejected, isTrue);
      expect(recovered.stage, CgmSyncStage.ready);
      expect(recovered.history, isNotEmpty);
      expect(recovered.history.every((r) => r.isDisplayProvisional), isTrue);
      expect(link.didRequestStartSession, isFalse);
      expect(link.didWriteSessionStart, isFalse);
    },
  );

  test(
    'warmup status applies a fault before the first post-warmup poll',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 59)),
        initialElapsedMinutes: 59,
      );
      final driver = AidexSensorDriver(
        transport,
        clock: () => now,
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          warmupResumePollInterval: Duration(milliseconds: 20),
        ),
      );
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      await session.initialize();
      final link = transport.lastConnection;
      link.onStatusRead = () => link._statusPayload(60, malfunction: true);
      link.broadcastPayload = [1, 60, 0, 0, 0, 0, 110, 0x80, 2, 0, 0];
      final emitted = <CgmSessionSnapshot>[];
      final subscription = session.snapshots.listen(emitted.add);
      addTearDown(subscription.cancel);
      await session.snapshots
          .firstWhere((s) => s.historySync.lastSyncAt != null)
          .timeout(const Duration(seconds: 2));
      expect(session.currentSnapshot.health.malfunction, isTrue);
      for (final s in emitted.where(
        (s) => s.sessionInfo.elapsedMinutes == 60,
      )) {
        expect(s.health.malfunction, isTrue);
        expect(s.health.liveReadingRejected, isTrue);
        expect(s.history.every((r) => r.isDisplayProvisional), isTrue);
      }
      link.emitMeasurementMinute(60);
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.malfunction, isTrue);
      expect(
        session.currentSnapshot.history.every((r) => r.isDisplayProvisional),
        isTrue,
      );
    },
  );

  for (final outcome in [
    'healthy',
    'fault',
    'bad CRC',
    'short',
    'timeout',
    'stopped',
    'older',
  ]) {
    test(
      'warmup holds a racing measurement until status is known ($outcome)',
      () async {
        final now = DateTime.utc(2026, 4, 2, 6);
        final transport = _FakeBleTransport(
          initialSessionStart: now.subtract(const Duration(minutes: 59)),
          initialElapsedMinutes: 59,
        );
        final driver = AidexSensorDriver(
          transport,
          clock: () => now,
          timingProfile: const AidexTimingProfile(
            gattGap: Duration.zero,
            warmupResumePollInterval: Duration(milliseconds: 20),
          ),
        );
        final session =
            await driver.connect(_activationTestSensor()) as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        final link = transport.lastConnection;
        final emitted = <CgmSessionSnapshot>[];
        final subscription = session.snapshots.listen(emitted.add);
        addTearDown(subscription.cancel);
        var reads = 0;
        link.onStatusRead = () {
          if (++reads > 1) {
            return link._statusPayload(60, malfunction: outcome == 'fault');
          }
          link.emitMeasurementMinute(60);
          return switch (outcome) {
            'fault' => link._statusPayload(60, malfunction: true),
            'bad CRC' => link._statusPayload(60)..[5] ^= 1,
            'short' => [60, 0],
            'timeout' => throw TimeoutException('No status'),
            'stopped' => link._statusPayload(60, sessionStopped: true),
            'older' => link._statusPayload(59),
            _ => link._statusPayload(60),
          };
        };
        final result = await session.snapshots
            .firstWhere((s) => s.historySync.lastSyncAt != null)
            .timeout(const Duration(seconds: 2));
        expect(result.health.malfunction, outcome == 'fault');
        if (outcome == 'healthy') {
          expect(result.latestReading?.source, CgmRecordSource.standard);
          expect(result.latestReading?.sensorMinute, 60);
        } else {
          expect(
            emitted
                .expand((s) => s.history)
                .any((r) => r.source == CgmRecordSource.standard),
            isFalse,
          );
          expect(result.history.every((r) => r.isDisplayProvisional), isTrue);
        }
      },
    );
  }

  test(
    'empty history waits one live interval and recovers new history',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final range = <int>[1, 85, 0, 85, 0, 0, 0];
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
        historyRangePayload: range,
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final initialSync = session.snapshots.firstWhere(
        (snapshot) => snapshot.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initialSync;

      final connection = transport.lastConnection;
      now = now.add(const Duration(seconds: 59));
      await session.refreshLiveData();
      await session.refreshLiveData();
      expect(connection.requestedHistoryRangeCount, 1);
      expect(connection.requestedHistoryIndices, isEmpty);
      expect(session.currentSnapshot.latestReading, isNull);

      range[5] = 1;
      now = now.add(const Duration(seconds: 1));
      final recovered = session.snapshots.firstWhere(
        (snapshot) =>
            snapshot.latestReading?.sensorMinute == 85 &&
            !snapshot.historySync.inProgress,
      );
      await session.refreshLiveData();
      await recovered.timeout(const Duration(seconds: 1));
      expect(connection.requestedHistoryRangeCount, 2);
      expect(connection.requestedHistoryIndices, [85]);
    },
  );

  test('delayed broadcasts cannot move the sensor clock backwards', () async {
    var now = DateTime.utc(2026, 4, 2, 6);
    final start = now.subtract(const Duration(minutes: 120));
    final transport = _FakeBleTransport(
      initialSessionStart: start,
      initialElapsedMinutes: 120,
      historyRangePayload: const [1, 80, 0, 80, 0, 1, 0],
    );
    final driver = _activationTestDriver(transport, clock: () => now);
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    transport.lastConnection.broadcastPayload = [
      1,
      100,
      0,
      0,
      0,
      0,
      115,
      0,
      2,
      0,
      0,
    ];
    final initial = session.snapshots.firstWhere(
      (s) => s.historySync.lastSyncAt != null,
    );
    await session.initialize();
    await initial.timeout(const Duration(seconds: 1));
    final at = start.add(const Duration(minutes: 100));
    expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 120);
    expect(session.currentSnapshot.latestReading?.recordedAt, at);
    now = now.add(const Duration(minutes: 25));
    await session.refreshLiveData();
    await session.syncHistory();
    expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 120);
    expect(session.currentSnapshot.latestReading?.recordedAt, at);
  });

  test('live checks precede and continue through a long backfill', () async {
    var now = DateTime.utc(2026, 4, 2, 6);
    final transport = _FakeBleTransport(
      initialSessionStart: now.subtract(const Duration(minutes: 85)),
      initialElapsedMinutes: 85,
    );
    final driver = _activationTestDriver(transport, clock: () => now);
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    final connection = transport.lastConnection;
    connection.broadcastPayload = [1, 85, 0, 0, 0, 0, 115, 0, 2, 0, 0];
    final observed = <int?>[];
    connection.sendVendorResponse = (opcode) {
      if (opcode == AidexVendorOpcode.getHistoryRange ||
          opcode == AidexVendorOpcode.getHistories) {
        observed.add(session.currentSnapshot.latestReading?.sensorMinute);
      }
      if (opcode == AidexVendorOpcode.getHistories) {
        now = now.add(const Duration(minutes: 1));
        connection.broadcastPayload[1]++;
      }
      return true;
    };
    final initial = session.snapshots.firstWhere(
      (s) => s.historySync.lastSyncAt != null,
    );
    await session.initialize();
    final synced = await initial.timeout(const Duration(seconds: 1));
    expect(observed.take(3), [85, 85, 86]);
    expect(connection.requestedHistoryIndices, [1, 3]);
    expect(synced.latestReading?.source, CgmRecordSource.broadcast);
    expect(synced.history.map((r) => r.sensorMinute), [1, 2, 3, 85, 86]);
  });

  test('empty page pauses at its cursor without blocking live data', () async {
    final transport = _FakeBleTransport();
    final driver = _activationTestDriver(transport);
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    final connection = transport.lastConnection;
    connection.historyPageRecords[3] = [];
    final paused = session.snapshots.firstWhere(
      (s) => !s.historySync.inProgress && s.historySync.startIndex == 3,
    );
    await session.initialize();
    final partial = await paused.timeout(const Duration(seconds: 1));
    expect(partial.historySync.latestStoredOffset, 2);
    expect(partial.historySync.retryPending, isTrue);
    expect(partial.historySync.isComplete, isFalse);
    expect(partial.historySync.lastSyncAt, isNull);
    await session.refreshLiveData();
    connection.broadcastPayload = [1, 85, 0, 0, 0, 0, 115, 0, 2, 0, 0];
    await session.refreshLiveData();
    expect(session.currentSnapshot.latestReading?.sensorMinute, 85);
    expect(connection.requestedHistoryIndices, [1, 3]);
    await session.syncHistory(includeRawHistory: true);
    expect(connection.requestedRawHistoryIndices, [1, 3]);
    expect(session.currentSnapshot.rawHistory, isNotEmpty);
    expect(session.currentSnapshot.historySync.retryPending, isTrue);
    connection.historyPageRecords.remove(3);
    await session.syncHistory();
    expect(connection.requestedHistoryIndices, [1, 3, 3, 3]);
    expect(session.currentSnapshot.historySync.retryPending, isFalse);
    expect(session.currentSnapshot.historySync.latestStoredOffset, 85);
    expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
      1,
      2,
      3,
      85,
    ]);
    expect(session.currentSnapshot.latestReading?.sensorMinute, 85);
  });

  test(
    'a failed manual range check leaves the paused gap recoverable',
    () async {
      final range = [1, 1, 0, 1, 0, 3, 0];
      final transport = _FakeBleTransport(historyRangePayload: range);
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      link.historyPageRecords[3] = [];
      final paused = session.snapshots.firstWhere(
        (s) => s.historySync.retryPending,
      );
      await session.initialize();
      await paused.timeout(const Duration(seconds: 1));

      range[0] = 0;
      await expectLater(session.syncHistory(), throwsStateError);
      expect(session.currentSnapshot.historySync.inProgress, isFalse);
      expect(session.currentSnapshot.historySync.retryPending, isFalse);
      expect(session.currentSnapshot.historySync.latestStoredOffset, 2);
      range[0] = 1;
      link.historyPageRecords.remove(3);
      // A stale session can already be polling again when the call returns.
      final completed = session.snapshots.firstWhere(
        (s) => s.historySync.isComplete,
      );
      await session.syncHistory();
      expect(link.requestedHistoryIndices, [1, 3, 3]);
      final result = (await completed.timeout(
        const Duration(seconds: 1),
      )).historySync;
      expect(result.latestStoredOffset, 3);
      expect(result.storedCount, 3);
      expect(result.totalAvailable, 3);
      expect(result.retryPending, isFalse);
      expect(result.inProgress, isFalse);
      expect(result.isComplete, isTrue);
    },
  );

  test(
    'unverified replies keep the link and wait for confirmed data',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      link.broadcastPayload = [1, 86, 0, 0, 0, 0, 109, 0x88, 2, 0, 0];
      final first = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      final rejected = await first.timeout(const Duration(seconds: 1));
      expect(rejected.health.liveReadingRejected, isTrue);
      expect(rejected.sessionInfo.elapsedMinutes, 85);
      expect(rejected.history.every((r) => r.isDisplayProvisional), isTrue);
      expect(rejected.history.map((r) => r.sensorMinute), [1, 2, 3]);
      await session.refresh();
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      link.broadcastPayload[7] = 0x80;
      await session.refreshLiveData();
      final accepted = session.currentSnapshot;
      expect(accepted.health.liveReadingRejected, isFalse);
      expect(accepted.latestReading?.source, CgmRecordSource.broadcast);
      expect(accepted.latestReading?.sensorMinute, 86);
    },
  );

  test(
    'diagnostics reuse the live reply and preserve its quality checks',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x88, 2, 0, 0];
      final first = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      expect(
        (await first.timeout(
          const Duration(seconds: 1),
        )).health.liveReadingRejected,
        isTrue,
      );

      var polls = 0;
      // Change the reply only inside the diagnostic sequence. A scheduled
      // post-history poll must not satisfy the test before that sequence.
      var inside = false;
      var flag = 0x80;
      link.sendVendorResponse = (opcode) {
        if (opcode == AidexVendorOpcode.getDeviceInfo) inside = true;
        if (opcode == AidexVendorOpcode.getBroadcastData && inside) {
          polls++;
          link.broadcastPayload[7] = flag;
        }
        if (opcode == AidexVendorOpcode.getStartTime) inside = false;
        return true;
      };
      final diagnostics = await session.refreshDiagnostics();
      expect(polls, 1);
      expect(diagnostics.any((d) => d.key == 'vendor-broadcast'), isTrue);
      final accepted = session.currentSnapshot;
      expect(accepted.health.liveReadingRejected, isFalse);
      expect(accepted.latestReading?.source, CgmRecordSource.broadcast);
      expect(accepted.latestReading?.sensorMinute, 85);

      link.broadcastPayload[1] = 86;
      flag = 0x88;
      await session.refreshDiagnostics();
      expect(polls, 2);
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 85);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 85);
    },
  );

  test(
    'delayed increasing status cannot turn a stale reading into a live one',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final start = now.subtract(const Duration(minutes: 85));
      final transport = _FakeBleTransport(
        initialSessionStart: start,
        initialElapsedMinutes: 85,
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await synced.timeout(const Duration(seconds: 1));
      final recorded = session.currentSnapshot.latestReading!.recordedAt;
      expect(recorded, now);
      final emitted = <CgmSessionSnapshot>[];
      final subscription = session.snapshots.listen(emitted.add);
      addTearDown(subscription.cancel);
      now = now.add(const Duration(minutes: 25));
      link.onStatusRead = () => link._statusPayload(86);
      await session.refresh();
      expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 86);
      expect(session.currentSnapshot.sessionInfo.sessionStart, start);
      expect(session.currentSnapshot.latestReading?.recordedAt, recorded);
      expect(
        emitted.map((s) => s.latestReading?.recordedAt),
        everyElement(recorded),
      );
      link.broadcastPayload[1] = 110;
      await session.refreshLiveData();
      final current = session.currentSnapshot;
      expect(current.latestReading?.recordedAt, now);
      expect(
        current.history.singleWhere((r) => r.sensorMinute == 85).recordedAt,
        recorded,
      );
    },
  );

  test(
    'a corrupt or older baseline cannot rebase a stale reading as current',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final start = now.subtract(const Duration(minutes: 85));
      final transport = _FakeBleTransport(
        initialSessionStart: start,
        initialElapsedMinutes: 85,
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await synced.timeout(const Duration(seconds: 1));
      final recorded = session.currentSnapshot.latestReading!.recordedAt;
      expect(recorded, now);
      now = now.add(const Duration(minutes: 25));
      for (final status in [
        link._statusPayload(86)..[5] ^= 1,
        [...link._statusPayload(86), 0],
        link._statusPayload(84),
        link._statusPayload(85),
        link._statusPayload(0xffff),
      ]) {
        link.onStatusRead = () => status;
        await session.refresh();
        final snapshot = session.currentSnapshot;
        expect(snapshot.sessionInfo.elapsedMinutes, 85);
        expect(snapshot.sessionInfo.sessionStart, start);
        expect(snapshot.latestReading?.recordedAt, recorded);
        expect(snapshot.stage, CgmSyncStage.ready);
      }
    },
  );

  for (final stopped in [false, true]) {
    test(
      'invalid first status cannot establish time or activate (stopped=$stopped)',
      () async {
        final transport = _FakeBleTransport(
          uninitialized: stopped,
          configureLink: (link, _) {
            link.onStatusRead = () =>
                link._statusPayload(stopped ? 0 : 85)..[5] ^= 1;
          },
        );
        final session =
            await _activationTestDriver(
                  transport,
                ).connect(_activationTestSensor(allowSessionActivation: true))
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        expect(session.currentSnapshot.sessionInfo.elapsedMinutes, isNull);
        expect(session.currentSnapshot.sessionInfo.sessionStart, isNull);
        expect(transport.lastConnection.didRequestStartSession, isFalse);
        expect(transport.lastConnection.didWriteSessionStart, isFalse);
      },
    );
  }

  for (final minute in [84, 85]) {
    test(
      'notification at minute $minute during a minute 85 baseline',
      () async {
        final now = DateTime.utc(2026, 4, 2, 6);
        final transport = _FakeBleTransport(
          initialSessionStart: now.subtract(const Duration(minutes: 85)),
          initialElapsedMinutes: 85,
          configureLink: (link, _) {
            link.onStatusRead = () {
              link.onStatusRead = null;
              link.emitMeasurementMinute(minute);
              return link._statusPayload(85);
            };
          },
        );
        final session =
            await _activationTestDriver(
                  transport,
                  clock: () => now,
                ).connect(_activationTestSensor())
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(session.currentSnapshot.stage, CgmSyncStage.ready);
        expect(session.currentSnapshot.latestReading?.sensorMinute, minute);
        expect(session.currentSnapshot.health.liveReadingRejected, minute < 85);
        expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 85);
      },
    );
  }

  test(
    'a newer notification during setup triggers one fresh status read',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      var reads = 0;
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 86)),
        configureLink: (link, _) {
          link.onStatusRead = () {
            if (++reads == 1) {
              link.emitMeasurementMinute(86);
              return link._statusPayload(85);
            }
            return link._statusPayload(86);
          };
        },
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final elapsed = <int?>[];
      final subscription = session.snapshots.listen(
        (s) => elapsed.add(s.sessionInfo.elapsedMinutes),
      );
      addTearDown(subscription.cancel);
      await session.initialize();
      final ready = session.currentSnapshot;
      expect(ready.stage, CgmSyncStage.ready);
      expect(reads, 2);
      expect(elapsed.whereType<int>(), everyElement(86));
      expect(ready.sessionInfo.elapsedMinutes, 86);
      expect(ready.latestReading?.sensorMinute, 86);
      expect(ready.latestReading?.recordedAt, now);
      expect(ready.health.liveReadingRejected, isFalse);
    },
  );

  for (final stopped in [false, true]) {
    test(
      'a second inconsistent status cannot roll back a newer notification (stopped=$stopped)',
      () async {
        var reads = 0;
        final transport = _FakeBleTransport(
          uninitialized: stopped,
          configureLink: (link, _) {
            link.onStatusRead = () {
              if (++reads == 1) link.emitMeasurementMinute(86);
              if (reads > 1 && stopped) return link._statusPayload(0);
              return link._statusPayload(85);
            };
          },
        );
        final session =
            await _activationTestDriver(
                  transport,
                ).connect(_activationTestSensor(allowSessionActivation: true))
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(reads, 2);
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 86);
        expect(session.currentSnapshot.sessionInfo.sessionStart, isNull);
        expect(transport.lastConnection.didRequestStartSession, isFalse);
        expect(transport.lastConnection.didWriteSessionStart, isFalse);
      },
    );
  }

  test(
    'a reconnect cannot present a delayed pre-fault sample as current',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
        historyRangePayload: const [1, 80, 0, 80, 0, 1, 0],
        configureLink: (link, attempt) {
          if (attempt == 1) {
            link.onStatusRead = () =>
                link._statusPayload(83, malfunction: true);
          }
          link.broadcastPayload = [1, 82, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
        },
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      Future<AidexSession> connect(List<CgmReading> saved) async {
        final sensor = _activationTestSensor(
          metadata: {'resumeHistory': jsonEncode(saved)},
        );
        final session = await driver.connect(sensor) as AidexSession;
        final synced = session.snapshots.firstWhere(
          (s) => s.historySync.lastSyncAt != null,
        );
        await session.initialize();
        await synced.timeout(const Duration(seconds: 1));
        return session;
      }

      final first = await connect([]);
      expect(first.currentSnapshot.health.malfunction, isTrue);
      final saved = first.currentSnapshot.history;
      expect(saved.single.sensorMinute, 80);
      await first.disconnect();

      final second = await connect(saved);
      addTearDown(second.disconnect);
      final link = transport.lastConnection;
      expect(second.currentSnapshot.health.malfunction, isFalse);
      expect(second.currentSnapshot.health.liveReadingRejected, isTrue);
      expect(second.currentSnapshot.history.map((r) => r.sensorMinute), [
        80,
        82,
      ]);
      link.emitMeasurementMinute(84);
      await second.refreshLiveData();
      expect(second.currentSnapshot.health.liveReadingRejected, isTrue);
      link.broadcastPayload[1] = 85;
      await second.refreshLiveData();
      expect(second.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(second.currentSnapshot.latestReading?.sensorMinute, 85);
      link.emitMeasurementMinute(82);
      await second.getCommunicationInterval();
      expect(second.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(second.currentSnapshot.latestReading?.sensorMinute, 85);
    },
  );

  for (final mode in [
    'reconnect',
    'restart',
    'restart without history',
    'restart with corrected zone',
    'restart with bad CRC and 24 minute offset',
    'restart with bad CRC and 60 minute offset',
    'reconnect with bad CRC and 24 minute offset',
    'restart with wrong origin',
    'new wear',
    'healthy restart',
    'healthy without history',
  ]) {
    test('a delayed counter cannot re-date a verified wear ($mode)', () async {
      // The fake vendor reports 04:28:10, exactly where a delayed status
      // would shift the origin if either source could re-date this wear.
      final start = DateTime.utc(2026, 4, 2, 4, 4, 10);
      final faultAt = start.add(const Duration(minutes: 83));
      var now = faultAt;
      final nextWear = mode == 'new wear';
      final secondStart = nextWear
          ? start.add(const Duration(days: 16))
          : start;
      final badStart = mode.contains('bad CRC');
      final corrected = mode == 'restart with corrected zone' || badStart;
      final offset = mode.contains('24 minute') ? 24 : 60;
      final delay = badStart ? offset : 24;
      final gatt = corrected ? start.add(Duration(minutes: offset)) : start;
      final transport = _FakeBleTransport(
        initialSessionStart: gatt,
        historyRangePayload: const [1, 80, 0, 80, 0, 1, 0],
        configureLink: (link, attempt) {
          if (attempt == 1) {
            if (badStart) {
              link._reads[AidexUuids.sessionStart]![10] ^= 1;
            }
            link.onStatusRead = () => link._statusPayload(
              83,
              malfunction: !mode.startsWith('healthy'),
            );
          } else {
            if (nextWear) {
              link._reads[AidexUuids.sessionStart] =
                  buildAidexSessionStartPayload(secondStart);
            }
            link.onStatusRead = () => link._statusPayload(84);
            link.broadcastPayload = [1, 84, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
          }
        },
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      Future<AidexSession> connect(
        AidexSensorDriver driver,
        Map<String, String> metadata,
      ) async {
        final session =
            await driver.connect(_activationTestSensor(metadata: metadata))
                as AidexSession;
        final synced = session.snapshots.firstWhere(
          (s) => s.historySync.lastSyncAt != null,
        );
        await session.initialize();
        await synced.timeout(const Duration(seconds: 1));
        return session;
      }

      final first = await connect(driver, {});
      final saved = first.currentSnapshot;
      expect(saved.sessionInfo.sessionStart, start);
      expect(saved.history.single.sensorMinute, 80);
      final boundary = saved.metadata['faultBoundaryV1'];
      expect(boundary != null, !mode.startsWith('healthy'));
      await first.disconnect();

      now = nextWear
          ? secondStart.add(const Duration(minutes: 84))
          : faultAt.add(Duration(minutes: delay + 1));
      final originHint = mode == 'restart with wrong origin'
          ? now.subtract(const Duration(minutes: 84))
          : saved.sessionInfo.sessionStart!;
      final second = await connect(
        mode.startsWith('reconnect')
            ? driver
            : _activationTestDriver(transport, clock: () => now),
        {
          if (!nextWear && !mode.endsWith('without history') && !corrected)
            'resumeHistory': jsonEncode(saved.history),
          if (mode == 'healthy without history')
            'resumeOriginUtcMs': originHint.millisecondsSinceEpoch.toString(),
          if (!mode.startsWith('reconnect') && boundary != null) ...{
            'faultBoundaryV1': boundary,
            if (mode != 'restart without history')
              'resumeOriginUtcMs': originHint.millisecondsSinceEpoch.toString(),
          },
        },
      );
      addTearDown(second.disconnect);
      final resumed = second.currentSnapshot;
      expect(resumed.sessionInfo.sessionStart, secondStart);
      expect(resumed.sessionInfo.elapsedMinutes, 84);
      expect(resumed.latestReading?.sensorMinute, 84);
      expect(
        resumed.latestReading?.recordedAt,
        secondStart.add(const Duration(minutes: 84)),
      );
      if (nextWear) {
        expect(resumed.health.liveReadingRejected, isFalse);
        expect(resumed.metadata, isNot(contains('faultBoundaryV1')));
        return;
      }
      expect(resumed.history.first.recordedAt, saved.history.first.recordedAt);
      expect(
        now.difference(resumed.latestReading!.recordedAt!),
        Duration(minutes: delay),
      );
      if (boundary != null) {
        expect(resumed.health.liveReadingRejected, isTrue);
        expect(resumed.metadata, contains('faultBoundaryV1'));
      }
      transport.lastConnection.broadcastPayload[1] = 84 + delay;
      await second.refreshLiveData();
      expect(second.currentSnapshot.latestReading?.recordedAt, now);
      expect(second.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(
        second.currentSnapshot.metadata,
        isNot(contains('faultBoundaryV1')),
      );
    });
  }

  for (final mode in [
    'reconnect',
    'cold',
    'unverified start',
    'cold with unverified start',
  ]) {
    test(
      'a delayed status and sample cannot clear a saved fault ($mode)',
      () async {
        var now = DateTime.utc(2026, 4, 2, 6);
        final start = now.subtract(const Duration(minutes: 83));
        final cold = mode.startsWith('cold');
        final unverified = mode.endsWith('unverified start');
        final transport = _FakeBleTransport(
          initialSessionStart: start,
          historyRangePayload: const [1, 80, 0, 80, 0, 1, 0],
          configureLink: (link, attempt) {
            link.onStatusRead = () => attempt == 1
                ? link._statusPayload(83, malfunction: true)
                : link._statusPayload(82);
            link.broadcastPayload = [1, 82, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
            if (unverified && attempt == 1) {
              link._reads[AidexUuids.sessionStart]![9] ^= 1;
            }
          },
        );
        final driver = _activationTestDriver(transport, clock: () => now);
        Future<AidexSession> connect(
          AidexSensorDriver driver,
          Map<String, String> metadata,
        ) async {
          final session =
              await driver.connect(_activationTestSensor(metadata: metadata))
                  as AidexSession;
          final done = session.snapshots.firstWhere(
            (s) => s.historySync.lastSyncAt != null,
          );
          await session.initialize();
          await done.timeout(const Duration(seconds: 1));
          return session;
        }

        final first = await connect(driver, {});
        final status = first.currentSnapshot;
        expect(status.health.malfunction, isTrue);
        expect(status.history.single.sensorMinute, 80);
        final saved = status.metadata['faultBoundaryV1']!;
        expect(jsonDecode(saved), {
          'startUtcMs': unverified ? null : start.millisecondsSinceEpoch,
          'minute': 83,
        });
        await first.disconnect();
        final second = await connect(
          cold ? _activationTestDriver(transport, clock: () => now) : driver,
          {
            'resumeHistory': jsonEncode(status.history),
            if (cold) 'faultBoundaryV1': saved,
          },
        );
        addTearDown(second.disconnect);
        final link = transport.lastConnection;
        expect(second.currentSnapshot.health.liveReadingRejected, isTrue);
        expect(
          jsonDecode(second.currentSnapshot.metadata['faultBoundaryV1']!),
          {'startUtcMs': start.millisecondsSinceEpoch, 'minute': 83},
        );
        link.emitMeasurementMinute(82);
        await second.refreshLiveData();
        expect(second.currentSnapshot.history.single.sensorMinute, 80);
        // Even a newer notification cannot clear a fault without a valid status.
        link.emitMeasurementMinute(84);
        await second.getCommunicationInterval();
        expect(second.currentSnapshot.health.liveReadingRejected, isTrue);
        now = now.add(const Duration(minutes: 1));
        link.onStatusRead = () => link._statusPayload(84);
        await second.refreshLiveData();
        expect(second.currentSnapshot.health.liveReadingRejected, isTrue);
        expect(
          jsonDecode(
            second.currentSnapshot.metadata['faultBoundaryV1']!,
          )['minute'],
          84,
        );
        link.broadcastPayload[1] = 84;
        await second.refreshLiveData();
        expect(second.currentSnapshot.latestReading?.sensorMinute, 84);
        expect(second.currentSnapshot.latestReading?.recordedAt, now);
        expect(second.currentSnapshot.health.liveReadingRejected, isFalse);
        expect(
          second.currentSnapshot.metadata,
          isNot(contains('faultBoundaryV1')),
        );
      },
    );
  }

  for (final mode in [
    'new wear',
    'invalid start',
    'still unverified',
    'invalid floor',
    'extra fields',
  ]) {
    test('fault metadata requires an exact, verified wear ($mode)', () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final start = now.subtract(const Duration(minutes: 82));
      final sensor = _activationTestSensor(
        metadata: {
          'faultBoundaryV1': jsonEncode({
            'startUtcMs': mode == 'still unverified'
                ? null
                : start.millisecondsSinceEpoch -
                      (mode == 'new wear' ? 86400000 : 0),
            'minute': mode == 'invalid floor' ? 21601 : 83,
            if (mode == 'extra fields') 'other': 1,
          }),
        },
      );
      final transport = _FakeBleTransport(
        initialSessionStart: start,
        initialElapsedMinutes: 82,
        configureLink: (link, _) {
          if (mode == 'invalid start' || mode == 'still unverified') {
            link._reads[AidexUuids.sessionStart]![9] ^= 1;
          }
          link.broadcastPayload = [1, 82, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
        },
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(sensor)
              as AidexSession;
      addTearDown(session.disconnect);
      await session.initialize();
      if (mode == 'invalid start' || mode == 'still unverified') {
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        expect(session.currentSnapshot.latestReading, isNull);
        return;
      }
      await session.refreshLiveData();
      expect(session.currentSnapshot.latestReading?.sensorMinute, 82);
      expect(session.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(
        session.currentSnapshot.metadata,
        isNot(contains('faultBoundaryV1')),
      );
    });
  }

  test(
    'only a verified CGM status can report or clear a sensor fault',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      final first = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await first.timeout(const Duration(seconds: 1));
      var reads = 0;
      var flags = 8;
      var valid = false;
      var minute = 85;
      link.onStatusRead = () {
        reads++;
        final body = [minute & 255, minute >> 8, flags, 0, 0];
        final crc = crc16CcittFalse(body) ^ (valid ? 0 : 1);
        return [...body, crc & 255, crc >> 8];
      };
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x88, 2, 0, 0];
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      expect(session.currentSnapshot.health.malfunction, isFalse);
      valid = true;
      await session.refreshLiveData();
      expect(reads, 1);
      minute = 86;
      now = now.add(const Duration(minutes: 1));
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.malfunction, isTrue);
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      link.broadcastPayload[7] = 0x80;
      flags = 0;
      for (final status in [(false, 86), (true, 85), (true, 0xffff)]) {
        (valid, minute) = status;
        now = now.add(const Duration(minutes: 1));
        await session.refreshLiveData();
        expect(session.currentSnapshot.health.malfunction, isTrue);
        expect(
          session.currentSnapshot.latestReading?.source,
          isNot(CgmRecordSource.broadcast),
        );
      }
      minute = 89;
      link.broadcastPayload[1] = 89;
      now = now.add(const Duration(minutes: 1));
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.malfunction, isFalse);
      expect(session.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(
        session.currentSnapshot.latestReading?.source,
        CgmRecordSource.broadcast,
      );
      expect(link.didRequestStartSession, isFalse);
      expect(link.didRemoveBond, isFalse);
    },
  );

  test(
    'a fault at connection blocks live data until a current recovery sample',
    () async {
      var now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
      );
      final session =
          await _activationTestDriver(
                transport,
                clock: () => now,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final link = transport.lastConnection;
      var fault = true;
      link.onStatusRead = () {
        final body = [fault ? 85 : 86, 0, fault ? 8 : 0, 0, 0];
        final crc = crc16CcittFalse(body);
        return [...body, crc & 255, crc >> 8];
      };
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
      final first = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await first.timeout(const Duration(seconds: 1));
      expect(session.currentSnapshot.health.malfunction, isTrue);
      link.emitMeasurementMinute(85);
      await session.refreshDiagnostics();
      expect(
        session.currentSnapshot.history.every((r) => r.isDisplayProvisional),
        isTrue,
      );
      fault = false;
      now = now.add(const Duration(minutes: 1));
      await session.refresh();
      expect(session.currentSnapshot.health.malfunction, isFalse);
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      link.emitMeasurementMinute(85);
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      link.broadcastPayload[1] = 86;
      await session.refreshLiveData();
      expect(session.currentSnapshot.health.liveReadingRejected, isFalse);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 86);
    },
  );

  test('older confirmations cannot clear a rejected live minute', () async {
    final now = DateTime.utc(2026, 4, 2, 6);
    final transport = _FakeBleTransport(
      initialSessionStart: now.subtract(const Duration(minutes: 85)),
      initialElapsedMinutes: 85,
      historyRangePayload: const [1, 85, 0, 85, 0, 1, 0],
    );
    final session =
        await _activationTestDriver(
              transport,
              clock: () => now,
            ).connect(_activationTestSensor())
            as AidexSession;
    addTearDown(session.disconnect);
    final link = transport.lastConnection;
    link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
    final first = session.snapshots.firstWhere(
      (s) => s.historySync.lastSyncAt != null,
    );
    await session.initialize();
    final ready = await first.timeout(const Duration(seconds: 1));
    expect(ready.latestReading?.source, CgmRecordSource.broadcast);

    Future<void> poll(int minute, int qualifier) async {
      link.broadcastPayload[1] = minute;
      link.broadcastPayload[7] = qualifier;
      await session.refreshLiveData();
    }

    await poll(86, 0x88);
    // An invalid offset beyond the sensor lifetime must not block recovery.
    link.broadcastPayload[2] = 255;
    await poll(255, 0x88);
    link.emitMeasurementMinute(0xffff);
    await poll(255, 0x80);
    await session.refreshDiagnostics();
    expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 85);
    expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
    link.broadcastPayload[2] = 0;
    await poll(85, 0x80);
    expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
    expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 85);
    await poll(86, 0x80);
    expect(session.currentSnapshot.health.liveReadingRejected, isFalse);
    await poll(87, 0x88);
    await poll(88, 0x88);
    await poll(87, 0x88);
    await poll(87, 0x80);
    expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
    expect(session.currentSnapshot.sessionInfo.elapsedMinutes, 87);
    final recovered = session.snapshots.firstWhere(
      (s) => s.latestReading?.sensorMinute == 89,
    );
    link.emitMeasurementMinute(89);
    final next = await recovered.timeout(const Duration(seconds: 1));
    expect(next.health.liveReadingRejected, isFalse);
    expect(next.latestReading?.source, CgmRecordSource.standard);
  });

  test('unchanged nonempty history also paces stale catch-up', () async {
    final transport = _FakeBleTransport();
    final driver = _activationTestDriver(transport);
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    final caughtUp = session.snapshots.firstWhere(
      (snapshot) =>
          !snapshot.historySync.inProgress &&
          snapshot.historySync.startIndex == 4,
    );
    await session.initialize();
    await caughtUp.timeout(const Duration(seconds: 1));

    await session.refreshLiveData();
    await session.refreshLiveData();
    expect(transport.lastConnection.requestedHistoryRangeCount, 2);
    expect(transport.lastConnection.requestedHistoryIndices, [1, 3]);
    expect(session.currentSnapshot.historySync.latestStoredOffset, 3);
  });

  test('a first live reading does not skip earlier vendor history', () async {
    final range = <int>[1, 1, 0, 1, 0, 0, 0];
    final transport = _FakeBleTransport(historyRangePayload: range);
    final driver = _activationTestDriver(transport);
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    final initial = session.snapshots.firstWhere(
      (s) => s.historySync.lastSyncAt != null,
    );
    await session.initialize();
    await initial;
    final live = session.snapshots.firstWhere(
      (s) => s.latestReading?.sensorMinute == 85,
    );
    transport.lastConnection.emitMeasurementMinute(85);
    await live;

    range[5] = 3;
    await session.syncHistory(requestedStartOffset: 86);
    expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
      1,
      2,
      3,
      85,
    ]);
    range[5] = 5;
    await session.syncHistory(requestedStartOffset: 86);
    expect(transport.lastConnection.requestedHistoryIndices, [1, 3, 4, 5]);
    expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
      1,
      2,
      3,
      4,
      5,
      85,
    ]);
    expect(session.currentSnapshot.latestReading?.sensorMinute, 85);
  });

  test(
    'a short restored range does not erase a live reading on this link',
    () async {
      final saved = [
        for (var minute = 1; minute <= 72; minute++)
          CgmReading(
            valueMgdl: 100,
            source: CgmRecordSource.vendor,
            sensorMinute: minute,
            isDisplayProvisional: true,
          ).toJson(),
      ];
      final radio = _FakeBleTransport(
        historyRangePayload: const [1, 1, 0, 65, 0, 65, 0],
      );
      final sensor = _activationTestSensor(
        metadata: {'resumeHistory': jsonEncode(saved)},
      );
      final session =
          await _activationTestDriver(radio).connect(sensor) as AidexSession;
      addTearDown(session.disconnect);
      final link = radio.lastConnection;
      link.broadcastPayload = [1, 73, 0, 0, 0, 0, 115, 0, 2, 0, 0];
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      final snapshot = await synced.timeout(const Duration(seconds: 2));
      expect(link.requestedHistoryIndices.first, 1);
      expect(snapshot.history.map((r) => r.sensorMinute), [
        for (var i = 1; i <= 65; i++) i,
        73,
      ]);
      expect(snapshot.latestReading?.source, CgmRecordSource.broadcast);
    },
  );

  test(
    'restore resumes missing history before an isolated live sample',
    () async {
      final saved = <CgmReading>[
        for (var minute = 1; minute <= 3; minute++)
          CgmReading(
            valueMgdl: 100,
            source: CgmRecordSource.vendor,
            sensorMinute: minute,
          ),
        const CgmReading(
          valueMgdl: 100,
          source: CgmRecordSource.standard,
          sensorMinute: 85,
        ),
        for (var minute = 86; minute <= 90; minute++)
          CgmReading(
            valueMgdl: 100,
            source: CgmRecordSource.vendor,
            sensorMinute: minute,
          ),
      ];
      final range = [1, 1, 0, 5, 0, 5, 0];
      final transport = _FakeBleTransport(historyRangePayload: range);
      final sensor = _activationTestSensor(
        allowSessionActivation: false,
        metadata: {
          'resumeOffset': '90',
          'resumeCount': saved.length.toString(),
          'resumeHistory': jsonEncode(saved.map((r) => r.toJson()).toList()),
        },
      );
      final session =
          await _activationTestDriver(transport).connect(sensor)
              as AidexSession;
      addTearDown(session.disconnect);
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await synced;
      expect(transport.lastConnection.requestedHistoryIndices, [4, 5]);
      expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
        1,
        2,
        3,
        4,
        5,
        for (var minute = 85; minute <= 90; minute++) minute,
      ]);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 90);
      // A caller can request newer pages explicitly. Such a request does not
      // cover the older gap when the normal incremental sync resumes.
      range[5] = 92;
      await session.syncHistory(requestedStartOffset: 89);
      // Legacy vendor rows can lack the provisional flag. An explicit
      // reread replaces them even when they were the latest restored row.
      final reread = session.currentSnapshot.history.where(
        (reading) => [89, 90].contains(reading.sensorMinute),
      );
      expect(reread, hasLength(2));
      expect(reread.every((reading) => reading.isDisplayProvisional), isTrue);
      await session.syncHistory(requestedStartOffset: 93);
      expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
        for (var minute = 1; minute <= 92; minute++) minute,
      ]);
      expect(transport.lastConnection.didRequestStartSession, isFalse);
    },
  );

  test(
    'unusable history pages advance coverage without storing glucose',
    () async {
      final range = [1, 61, 0, 61, 0, 0, 0];
      final transport = _FakeBleTransport(historyRangePayload: range);
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      final initial = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initial;
      final connection = transport.lastConnection;
      connection.returnUnusableHistory = true;
      range[5] = 3;
      await session.syncHistory();
      await session.syncHistory();
      expect(session.currentSnapshot.history, isEmpty);
      expect(session.currentSnapshot.latestReading, isNull);
      expect(connection.requestedHistoryIndices, [61, 62, 63]);
      connection.returnUnusableHistory = false;
      range[5] = 4;
      await session.syncHistory();
      expect(connection.requestedHistoryIndices, [61, 62, 63, 64]);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 64);
    },
  );

  test(
    'packed history and broadcasts advance fresh readings after warmup',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final range = [1, 81, 0, 81, 0, 2, 0];
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 82)),
        initialElapsedMinutes: 82,
        historyRangePayload: range,
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final connection = transport.lastConnection;
      connection.historyPageRecords[81] = [114, 0, 115, 0];
      final initial = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initial;

      expect(connection.requestedHistoryIndices, [81]);
      final history = session.currentSnapshot.history;
      expect(history.map((r) => r.sensorMinute), [81, 82]);
      expect(history.map((r) => r.valueMgdl), [114, 115]);
      expect(history.every((r) => r.source == CgmRecordSource.vendor), isTrue);
      expect(history.every((r) => r.isDisplayProvisional), isTrue);

      for (final (minute, value, priorSamples) in [
        (83, 124, <int>[]),
        (84, 126, [124, 0, 2, 115, 0, 2]),
      ]) {
        connection.broadcastPayload = [
          1,
          minute,
          0,
          0,
          0,
          0,
          value,
          0,
          2,
          ...priorSamples,
          0,
          0,
        ];
        await session.refreshLiveData();
        final snapshot = session.currentSnapshot;
        expect(snapshot.sessionInfo.elapsedMinutes, minute);
        expect(snapshot.latestReading?.sensorMinute, minute);
        expect(snapshot.latestReading?.valueMgdl, value);
        expect(snapshot.latestReading?.source, CgmRecordSource.broadcast);
        expect(snapshot.latestReading?.isDisplayProvisional, isFalse);
      }
      expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
        81,
        82,
        83,
        84,
      ]);
      range[5] = 4;
      connection.historyPageRecords[83] = [140, 0, 141, 0];
      await session.syncHistory(requestedStartOffset: 83);
      expect(connection.requestedHistoryIndices, [81, 83]);
      final overlap = session.currentSnapshot.history.skip(2);
      expect(overlap.map((r) => r.valueMgdl), [124, 126]);
      expect(
        overlap.map((r) => r.source),
        everyElement(CgmRecordSource.broadcast),
      );
    },
  );

  for (final (label, payload) in [
    ('a failed broadcast', [0, 92, 0, 0, 0, 0, 152, 0x80, 2, 0, 0]),
    ('a broadcast missing its high byte', [1, 92, 0, 0, 0, 0, 152]),
    ('a packed broadcast missing its trailer', [1, 92, 0, 0, 0, 0, 152, 0]),
    ('a truncated ten-bit broadcast', [1, 92, 0, 0, 0, 0, 102, 1]),
    (
      'a packed broadcast with only two sample slots',
      [1, 92, 0, 0, 0, 0, 152, 0, 2, 151, 0, 2, 0, 0],
    ),
    (
      'a truncated three-sample broadcast',
      [1, 92, 0, 0, 0, 0, 152, 0, 2, 151, 0, 2, 150, 0, 2, 0],
    ),
  ]) {
    test('$label preserves the reading and elapsed time', () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
        historyRangePayload: const [1, 85, 0, 85, 0, 0, 0],
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final initial = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initial;
      final received = session.snapshots.firstWhere(
        (s) => s.latestReading?.source == CgmRecordSource.standard,
      );
      final connection = transport.lastConnection;
      connection.emitMeasurementMinute(85);
      await received.timeout(const Duration(seconds: 1));
      connection.broadcastPayload = payload;
      await session.refreshLiveData();

      final snapshot = session.currentSnapshot;
      expect(snapshot.sessionInfo.elapsedMinutes, 85);
      expect(snapshot.latestReading?.sensorMinute, 85);
      expect(snapshot.latestReading?.valueMgdl, 100);
      expect(snapshot.latestReading?.source, CgmRecordSource.standard);
      expect(snapshot.history.map((r) => r.sensorMinute), [85]);
    });
  }

  test(
    'late history fills the gap without replacing a newer live reading',
    () async {
      final range = <int>[1, 61, 0, 63, 0, 3, 0];
      final transport = _FakeBleTransport(historyRangePayload: range);
      final driver = _activationTestDriver(transport);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final initial = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initial;
      final live = session.snapshots.firstWhere(
        (s) => s.latestReading?.sensorMinute == 69,
      );
      transport.lastConnection.emitMeasurementMinute(68);
      transport.lastConnection.emitMeasurementMinute(69);
      await live;
      final latestMinutes = <int?>[];
      final updates = session.snapshots.listen(
        (s) => latestMinutes.add(s.latestReading?.sensorMinute),
      );
      range[5] = 5;
      await session.syncHistory(requestedStartOffset: 64);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 69);
      expect(session.currentSnapshot.historySync.latestStoredOffset, 69);
      expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
        61,
        62,
        63,
        64,
        65,
        68,
        69,
      ]);

      range[5] = 9;
      await session.syncHistory();
      await updates.cancel();
      expect(latestMinutes, everyElement(69));
      expect(
        session.currentSnapshot.latestReading?.source,
        CgmRecordSource.standard,
      );
      expect(
        session.currentSnapshot.history.last.source,
        CgmRecordSource.standard,
      );
      expect(session.currentSnapshot.history.last.valueMgdl, 100);
      expect(
        session.currentSnapshot.history[7].source,
        CgmRecordSource.standard,
      );
      expect(
        session.currentSnapshot.history.last.isDisplayProvisional,
        isFalse,
      );
      expect(session.currentSnapshot.history.map((r) => r.sensorMinute), [
        61,
        62,
        63,
        64,
        65,
        66,
        67,
        68,
        69,
      ]);
    },
  );

  test(
    'empty range keeps live readings and explicit history sync available',
    () async {
      final transport = _FakeBleTransport(
        historyRangePayload: const [1, 1, 0, 1, 0, 0, 0],
      );
      final driver = _activationTestDriver(transport);
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      final initialSync = session.snapshots.firstWhere(
        (snapshot) => snapshot.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initialSync;

      final connection = transport.lastConnection;
      final receivedLive = session.snapshots.firstWhere(
        (snapshot) => snapshot.latestReading?.sensorMinute == 70,
      );
      for (var minute = 61; minute <= 67; minute++) {
        connection.emitMeasurementMinute(minute);
      }
      // Store this confirmed reading without marking the gap as covered.
      connection.emitMeasurementMinute(70);
      await receivedLive.timeout(const Duration(seconds: 1));
      await session.syncHistory(includeRawHistory: true);

      expect(connection.requestedHistoryRangeCount, 3);
      expect(connection.requestedHistoryIndices, isEmpty);
      expect(connection.requestedRawHistoryIndices, isEmpty);
      expect(session.currentSnapshot.latestReading?.sensorMinute, 70);
      expect(session.currentSnapshot.history.length, 8);
      expect(session.currentSnapshot.historySync.latestStoredOffset, 70);
      expect(session.currentSnapshot.rawHistory, isEmpty);
    },
  );

  test(
    'automatic post-warmup history failures become safe session errors',
    () async {
      final warmupEndsAt = DateTime.parse('2026-04-02T04:28:10Z');
      final now = warmupEndsAt.subtract(const Duration(minutes: 15));
      final transport = _FakeBleTransport(
        initialSessionStart: warmupEndsAt.subtract(const Duration(minutes: 60)),
        initialElapsedMinutes: 59,
        historyRangePayload: const <int>[],
      );
      final driver = AidexSensorDriver(
        transport,
        clock: () => now,
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
          warmupResumePollInterval: Duration(milliseconds: 100),
        ),
      );
      final session =
          await driver.connect(_activationTestSensor()) as AidexSession;
      final errorSnapshot = session.snapshots.firstWhere(
        (snapshot) => snapshot.stage == CgmSyncStage.error,
      );

      await session.initialize();
      expect(transport.lastConnection.requestedHistoryRangeCount, 0);

      Timer(const Duration(milliseconds: 50), () {
        final link = transport.lastConnection;
        link.onStatusRead = () => link._statusPayload(60);
        link.emitMeasurementMinute(60);
      });
      final failed = await errorSnapshot.timeout(const Duration(seconds: 1));

      expect(transport.lastConnection.requestedHistoryRangeCount, 1);
      expect(failed.lastError, 'syncing history failed (StateError)');

      await session.disconnect();
    },
  );

  test('unknown auto-update state is not a request to enable it', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;
    addTearDown(session.disconnect);
    final link = transport.lastConnection;
    link.autoUpdateReply = [1, 2];
    await session.initialize();
    expect(await session.getAutoUpdateStatus(), isNull);
    expect(link.didSetAutoUpdate, isFalse);
  });

  test('an unconfirmed auto-update write still permits polling', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;
    addTearDown(session.disconnect);
    final link = transport.lastConnection;
    link.autoUpdateReply = [1, 0];
    final warning = session.logs.firstWhere(
      (l) => l.message == 'Could not verify vendor auto-update',
    );
    await session.initialize();
    await warning.timeout(const Duration(seconds: 1));
    expect(link.didSetAutoUpdate, isTrue);
    await session.refreshLiveData();
    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
  });

  test(
    'session enables vendor auto-update when the sensor reports disabled',
    () async {
      final transport = _FakeBleTransport(autoUpdateEnabled: false);
      final driver = AidexSensorDriver(
        transport,
        clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
        ),
      );
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'AA:BB:CC:DD:EE:FF',
        displayName: 'AiDEX-2222293Q2E',
        storageKey: 'serial:2222293Q2E',
        rssi: -40,
        capabilities: const CgmCapabilities(
          supportsDirectBle: true,
          supportsVendorPairing: true,
          supportsHistory: true,
          supportsDiagnostics: true,
          supportsCalibration: true,
          supportsAutoUpdateControl: true,
        ),
        metadata: const <String, String>{'serial': '2222293Q2E'},
      );

      final session = await driver.connect(sensor) as AidexSession;
      await session.initialize();

      expect(transport.lastConnection.didSetAutoUpdate, isTrue);
      expect(await session.getAutoUpdateStatus(), isTrue);

      await session.disconnect();
    },
  );

  test(
    'session can sync raw vendor history when explicitly requested',
    () async {
      final transport = _FakeBleTransport();
      final driver = AidexSensorDriver(
        transport,
        clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
        ),
      );
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'AA:BB:CC:DD:EE:FF',
        displayName: 'AiDEX-2222293Q2E',
        storageKey: 'serial:2222293Q2E',
        rssi: -40,
        capabilities: const CgmCapabilities(
          supportsDirectBle: true,
          supportsVendorPairing: true,
          supportsHistory: true,
          supportsDiagnostics: true,
          supportsCalibration: true,
        ),
        metadata: const <String, String>{'serial': '2222293Q2E'},
      );

      final session = await driver.connect(sensor) as AidexSession;
      await session.initialize();
      await session.syncHistory(includeRawHistory: true);

      expect(
        session.currentSnapshot.rawHistory
            .map((reading) => reading.valueMgdl)
            .toList(),
        <double>[101, 102, 103],
      );

      await session.disconnect();
    },
  );

  test('legacy unsafe unpair is rejected without any bond operation', () async {
    final transport = _FakeBleTransport();
    final driver = AidexSensorDriver(
      transport,
      clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
      timingProfile: const AidexTimingProfile(
        gattGap: Duration.zero,
        postStartSession: Duration.zero,
        postSessionStartWrite: Duration.zero,
        vendorPairTimeout: Duration(seconds: 1),
        vendorCommandTimeout: Duration(seconds: 1),
      ),
    );
    final sensor = DiscoveredSensor(
      driverId: 'aidex',
      deviceId: 'AA:BB:CC:DD:EE:FF',
      displayName: 'AiDEX-2222293Q2E',
      storageKey: 'serial:2222293Q2E',
      rssi: -40,
      capabilities: const CgmCapabilities(
        supportsDirectBle: true,
        supportsVendorPairing: true,
        supportsHistory: true,
        supportsDiagnostics: true,
        supportsCalibration: true,
        supportsAutoUpdateControl: true,
      ),
      metadata: const <String, String>{'serial': '2222293Q2E'},
    );

    final session = await driver.connect(sensor) as AidexSession;
    await session.initialize();

    expect(
      session.unsafeAdmin.supportedOperations,
      isNot(contains(CgmUnsafeOperation.unpair)),
    );
    await expectLater(
      session.unsafeAdmin.perform(CgmUnsafeOperation.unpair),
      throwsA(isA<UnsupportedError>()),
    );

    expect(transport.lastConnection.didVendorUnpair, isFalse);
    expect(transport.lastConnection.didClearBondViaBms, isFalse);
    expect(transport.lastConnection.didRemoveBond, isFalse);
    expect(
      transport.operations,
      isNot(contains('write:${AidexUuids.bondManagementControlPoint}')),
    );

    await session.disconnect();
  });

  test(
    'session can pair using the GATT serial when the BLE name lacks it',
    () async {
      final transport = _FakeBleTransport();
      final driver = AidexSensorDriver(
        transport,
        clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
        ),
      );
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'AA:BB:CC:DD:EE:FF',
        displayName: 'AiDEX',
        storageKey: 'AA:BB:CC:DD:EE:FF',
        rssi: -40,
        capabilities: const CgmCapabilities(
          supportsDirectBle: true,
          supportsVendorPairing: true,
          supportsHistory: true,
          supportsDiagnostics: true,
          supportsCalibration: true,
        ),
      );

      final session = await driver.connect(sensor) as AidexSession;
      await session.initialize();
      await session.syncHistory();
      expect(
        session.currentSnapshot.sessionInfo.serial,
        '2222293Q2E',
        reason: 'error=${session.currentSnapshot.lastError}',
      );
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      await session.disconnect();
    },
  );

  test(
    'explicit connection may activate an uninitialised stopped sensor',
    () async {
      final transport = _FakeBleTransport(uninitialized: true);
      final driver = _activationTestDriver(transport);
      final session =
          await driver.connect(
                _activationTestSensor(allowSessionActivation: true),
              )
              as AidexSession;
      final emitted = <CgmSessionSnapshot>[];
      final subscription = session.snapshots.listen(emitted.add);

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(
        emitted.where(
          (snapshot) =>
              snapshot.health.expired || snapshot.sessionInfo.sessionStopped,
        ),
        isEmpty,
        reason:
            'An activation-ready all-zero sensor must never look expired '
            'while its explicit start exchange is still in progress.',
      );
      expect(transport.lastConnection.didRequestStartSession, isTrue);
      expect(transport.lastConnection.didWriteSessionStart, isTrue);

      await subscription.cancel();
      await session.disconnect();
    },
  );

  test(
    'restored connection never activates an uninitialised stopped sensor',
    () async {
      final transport = _FakeBleTransport(uninitialized: true);
      final driver = _activationTestDriver(transport);
      final session =
          await driver.connect(
                _activationTestSensor(allowSessionActivation: false),
              )
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.error);
      expect(session.currentSnapshot.sessionInfo.sessionStopped, isFalse);
      expect(session.currentSnapshot.health.expired, isFalse);
      expect(session.currentSnapshot.metadata['activationRequired'], 'true');
      expect(session.currentSnapshot.lastError, contains('Choose this sensor'));
      expect(transport.lastConnection.didRequestStartSession, isFalse);
      expect(transport.lastConnection.didWriteSessionStart, isFalse);

      await session.disconnect();
    },
  );

  test('activation fails closed without explicit intent metadata', () async {
    final transport = _FakeBleTransport(uninitialized: true);
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(session.currentSnapshot.health.expired, isFalse);
    expect(session.currentSnapshot.metadata['activationRequired'], 'true');
    expect(transport.lastConnection.didRequestStartSession, isFalse);
    expect(transport.lastConnection.didWriteSessionStart, isFalse);
    await session.disconnect();
  });

  test('malformed session start can never trigger activation', () async {
    final transport = _FakeBleTransport(
      uninitialized: true,
      malformedSessionStart: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.activation,
    );
    expect(transport.lastConnection.didRequestStartSession, isFalse);
    expect(transport.lastConnection.didWriteSessionStart, isFalse);
    await session.disconnect();
  });

  test(
    'ended prior session is never restarted even with explicit activation',
    () async {
      final transport = _FakeBleTransport(
        initialSessionStart: DateTime.parse('2026-03-20T04:28:10Z'),
        initialSessionStopped: true,
      );
      final driver = _activationTestDriver(transport);
      final session =
          await driver.connect(
                _activationTestSensor(allowSessionActivation: true),
              )
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.error);
      expect(session.currentSnapshot.sessionInfo.sessionStopped, isTrue);
      expect(session.currentSnapshot.health.expired, isTrue);
      expect(session.currentSnapshot.lastError, contains('ended'));
      expect(transport.lastConnection.didRequestStartSession, isFalse);
      expect(transport.lastConnection.didWriteSessionStart, isFalse);

      await session.disconnect();
    },
  );

  test(
    'initialization failure never removes a local bond automatically',
    () async {
      final transport = _FakeBleTransport(failDiscoverServicesOnce: true);
      final driver = AidexSensorDriver(
        transport,
        clock: () => DateTime.parse('2026-04-02T04:28:10Z'),
        timingProfile: const AidexTimingProfile(
          gattGap: Duration.zero,
          postStartSession: Duration.zero,
          postSessionStartWrite: Duration.zero,
          vendorPairTimeout: Duration(seconds: 1),
          vendorCommandTimeout: Duration(seconds: 1),
        ),
      );
      final sensor = DiscoveredSensor(
        driverId: 'aidex',
        deviceId: 'AA:BB:CC:DD:EE:FF',
        displayName: 'AiDEX-2222293Q2E',
        storageKey: 'serial:2222293Q2E',
        rssi: -40,
        capabilities: const CgmCapabilities(
          supportsDirectBle: true,
          supportsVendorPairing: true,
          supportsHistory: true,
          supportsDiagnostics: true,
          supportsCalibration: true,
        ),
        metadata: const <String, String>{'serial': '2222293Q2E'},
      );

      final session = await driver.connect(sensor) as AidexSession;
      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.error);
      expect(
        session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
        AidexSetupPhase.discovery,
      );
      expect(transport.connections, hasLength(1));
      expect(
        transport.connections.every((connection) => !connection.didRemoveBond),
        isTrue,
      );
      expect(
        BleFailure.fromMetadata(
          session.currentSnapshot.metadata,
        )?.allowsAutomaticRetry,
        isFalse,
      );

      await session.disconnect();
    },
  );

  test(
    'session discovers before bonding and refreshes the GATT link',
    () async {
      final transport = _FakeBleTransport(
        initiallyBonded: false,
        requireDiscoveryBeforeBond: true,
        requireBondBeforeNotifications: true,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      final operations = transport.operations;
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(transport.connections, hasLength(2));
      expect(
        transport.connections.first.operations,
        contains('discoverServices'),
        reason: 'AiDEX requires service discovery before BLE security starts.',
      );
      expect(
        operations.indexOf('discoverServices'),
        lessThan(operations.indexOf('ensureBonded')),
      );
      expect(
        operations.indexOf('ensureBonded'),
        lessThan(operations.indexOf('disconnect')),
      );
      expect(
        operations,
        containsAllInOrder(<String>[
          'connect:1',
          'discoverServices',
          'currentBondState',
          'ensureBonded',
          'currentBondState',
          'disconnect',
          'connect:2',
          'currentBondState',
          'discoverServices',
          'setNotify:${AidexUuids.f001}',
        ]),
      );
      expect(
        operations.where((operation) => operation == 'discoverServices'),
        hasLength(2),
        reason:
            'A new bond requires fresh handles on the refreshed connection.',
      );
      await session.disconnect();
    },
  );

  test('a pre-existing Android bond discovers without GATT churn', () async {
    final transport = _FakeBleTransport(initialVendorPairState: 0x01);
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(transport.connections, hasLength(1));
    expect(
      transport.connections.first.operations,
      contains('discoverServices'),
    );
    expect(
      transport.operations,
      containsAllInOrder(<String>[
        'connect:1',
        'discoverServices',
        'currentBondState',
        'ensureBonded',
        'currentBondState',
      ]),
    );
    expect(transport.operations, isNot(contains('disconnect')));
    expect(transport.operations, isNot(contains('connect:2')));
    expect(transport.operations, isNot(contains('read:${AidexUuids.f005}')));
    expect(
      transport.connections.where(
        (connection) => connection.didRequestStartSession,
      ),
      isEmpty,
    );
    expect(
      transport.connections.where(
        (connection) => connection.didWriteSessionStart,
      ),
      isEmpty,
    );
    await session.disconnect();
  });

  test(
    'bonded Android reconnect keeps history until a current sample arrives',
    () async {
      final now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialVendorPairState: 0x01,
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
        historyRangePayload: const [1, 83, 0, 85, 0, 3, 0],
        configureLink: (link, attempt) {
          // The second link replies to polls but does not confirm a new sample.
          link.broadcastPayload = [
            1,
            85,
            0,
            0,
            0,
            0,
            109,
            attempt == 1 ? 0x80 : 0x88,
            2,
            0,
            0,
          ];
        },
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      Future<AidexSession> connect() async {
        final session =
            await driver.connect(_activationTestSensor()) as AidexSession;
        final ready = session.snapshots.firstWhere(
          (s) => s.historySync.lastSyncAt != null,
        );
        await session.initialize();
        await ready.timeout(const Duration(seconds: 2));
        return session;
      }

      final first = await connect();
      expect(first.currentSnapshot.health.liveReadingRejected, isFalse);
      final lost = first.snapshots.firstWhere(
        (s) => s.stage == CgmSyncStage.disconnected,
      );
      transport.lastConnection.emitDisconnected();
      await lost.timeout(const Duration(seconds: 1));
      await first.disconnect();

      final second = await connect();
      addTearDown(second.disconnect);
      final link = transport.lastConnection;
      await second.refreshLiveData();
      final waiting = second.currentSnapshot;
      expect(waiting.stage, CgmSyncStage.ready);
      expect(waiting.health.liveReadingRejected, isTrue);
      expect(waiting.history.map((r) => r.sensorMinute), [83, 84, 85]);
      expect(waiting.history.every((r) => r.isDisplayProvisional), isTrue);
      final current = second.snapshots.firstWhere(
        (s) => !s.health.liveReadingRejected,
      );
      link.emitMeasurementMinute(86);
      final resumed = await current.timeout(const Duration(seconds: 1));
      expect(resumed.latestReading?.source, CgmRecordSource.standard);
      expect(resumed.history.map((r) => r.sensorMinute), [83, 84, 85, 86]);
      expect(transport.connections, hasLength(2));
      expect(transport.operations, isNot(contains('read:${AidexUuids.f005}')));
      for (final connection in transport.connections) {
        expect(connection.didRemoveBond, isFalse);
        expect(connection.didClearBondViaBms, isFalse);
        expect(connection.didVendorUnpair, isFalse);
        expect(connection.didRequestStartSession, isFalse);
        expect(connection.didWriteSessionStart, isFalse);
      }
    },
  );

  for (final reason in ['write failed', 'link lost', 'user cancelled']) {
    test('paired setup releases the vendor handshake when $reason', () async {
      final connected = Completer<void>();
      final resume = Completer<void>();
      final wrote = Completer<void>();
      final transport = _FakeBleTransport(
        initialVendorPairState: 0x01,
        initialConnectStarted: connected,
        initialConnectRelease: resume,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await connected.future;
      final connection = transport.connections.single;
      connection.onPairWrite = () {
        wrote.complete();
        if (reason == 'write failed') {
          throw BleFailure(
            kind: BleFailureKind.bondRejected,
            operation: BleOperation.write,
            diagnosticCode: 'fake.write.rejected',
          );
        }
        if (reason == 'link lost') connection.emitDisconnected();
      };
      resume.complete();
      await wrote.future;
      const limit = Duration(milliseconds: 500);
      if (reason == 'user cancelled') {
        await session.disconnect().timeout(limit);
        expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
      } else {
        await session.initialize().timeout(limit);
        final metadata = session.currentSnapshot.metadata;
        expect(
          metadata[aidexSetupPhaseMetadataKey],
          AidexSetupPhase.vendorPair,
        );
        final failure = BleFailure.fromMetadata(metadata)!;
        expect(
          failure.kind,
          reason == 'write failed'
              ? BleFailureKind.bondRejected
              : BleFailureKind.deviceDisconnected,
        );
        expect(failure.allowsAutomaticRetry, reason == 'link lost');
        await session.disconnect();
      }
      expect(connection.activeNotificationListenerCount, 0);
      expect(connection.operations, isNot(contains('read:${AidexUuids.f002}')));
      expect(connection.didRequestStartSession, isFalse);
      expect(connection.didRemoveBond, isFalse);
      expect(connection.didClearBondViaBms, isFalse);
      expect(connection.didVendorUnpair, isFalse);
    });
  }

  test('a discovery timeout gets one fresh bonded GATT retry', () async {
    final transport = _FakeBleTransport(
      discoverServicesFailures: <BleFailure>[
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.first',
        ),
      ],
      uninitialized: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(transport.connections, hasLength(2));
    expect(
      transport.operations,
      containsAllInOrder(<String>[
        'connect:1',
        'discoverServices',
        'disconnect',
        'connect:2',
        'discoverServices',
        'currentBondState',
        'ensureBonded',
        'currentBondState',
        'setNotify:${AidexUuids.f001}',
      ]),
    );
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(2),
    );
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
    );
    expect(
      transport.connections.where(
        (connection) => connection.didRequestStartSession,
      ),
      hasLength(1),
    );
    expect(
      transport.connections.where(
        (connection) => connection.didWriteSessionStart,
      ),
      hasLength(1),
    );
    expect(
      transport.connections.every((connection) => !connection.didRemoveBond),
      isTrue,
    );

    await session.disconnect();
  });

  test('a discovery disconnect gets the same single recovery', () async {
    final transport = _FakeBleTransport(
      discoverServicesFailures: <BleFailure>[
        BleFailure(
          kind: BleFailureKind.deviceDisconnected,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.disconnected',
        ),
      ],
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(session.currentSnapshot.lastError, isNull);
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(bleFailureKindMetadataKey)),
    );
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(bleFailureOperationMetadataKey)),
    );
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(bleFailureDiagnosticCodeMetadataKey)),
    );
    expect(transport.connections, hasLength(2));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(2),
    );
    expect(transport.operations, isNot(contains('connect:3')));

    transport.lastConnection.emitNotificationError(
      AidexUuids.measurement,
      StateError('Later runtime failure'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.lastError,
      'receiving BLE notifications failed (StateError)',
    );
    expect(BleFailure.fromMetadata(session.currentSnapshot.metadata), isNull);
    await session.disconnect();
  });

  test('a second discovery timeout is final and remains P04', () async {
    final transport = _FakeBleTransport(
      discoverServicesFailures: <BleFailure>[
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.first',
        ),
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.second',
        ),
      ],
      uninitialized: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.discovery,
    );
    expect(failure?.kind, BleFailureKind.unexpected);
    expect(failure?.operation, BleOperation.discoverServices);
    expect(
      failure?.diagnosticCode,
      'aidex.discovery.operationtimedout.recovery-exhausted',
    );
    expect(failure?.allowsAutomaticRetry, isFalse);
    expect(transport.connections, hasLength(2));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(2),
    );
    expect(transport.operations, isNot(contains('connect:3')));
    expect(
      transport.connections.every(
        (connection) => !connection.didRequestStartSession,
      ),
      isTrue,
    );
    expect(
      transport.connections.every((connection) => !connection.didRemoveBond),
      isTrue,
    );

    await session.disconnect();
  });

  test('disconnect cancels a pending discovery recovery', () async {
    final disconnectStarted = Completer<void>();
    final allowDisconnect = Completer<void>();
    final transport = _FakeBleTransport(
      discoverServicesFailures: <BleFailure>[
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.first',
        ),
      ],
      uninitialized: true,
      firstDisconnectStarted: disconnectStarted,
      firstDisconnectRelease: allowDisconnect,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await disconnectStarted.future.timeout(const Duration(seconds: 1));
    final disconnectFuture = session.disconnect();
    allowDisconnect.complete();
    await disconnectFuture;

    expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
    expect(transport.connections, hasLength(1));
    expect(transport.operations, isNot(contains('connect:2')));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(1),
    );
    expect(transport.connections.single.didRequestStartSession, isFalse);
    expect(transport.connections.single.didWriteSessionStart, isFalse);
  });

  test(
    'pre-bond discovery recovery ignores the expected bond GATT drop',
    () async {
      final transport = _FakeBleTransport(
        initiallyBonded: false,
        requireDiscoveryBeforeBond: true,
        requireBondBeforeNotifications: true,
        disconnectDuringBonding: true,
        discoverServicesFailures: <BleFailure>[
          BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.discoverServices,
            diagnosticCode: 'fake.discovery.timeout.first',
          ),
        ],
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(transport.connections, hasLength(3));
      expect(
        transport.operations,
        containsAllInOrder(<String>[
          'connect:1',
          'discoverServices',
          'disconnect',
          'connect:2',
          'discoverServices',
          'ensureBonded',
          'bondConnectionDropped',
          'disconnect',
          'connect:3',
          'discoverServices',
        ]),
      );
      expect(BleFailure.fromMetadata(session.currentSnapshot.metadata), isNull);

      await session.disconnect();
    },
  );

  test('discovery recovery budget spans pre- and post-bond tables', () async {
    final transport = _FakeBleTransport(
      initiallyBonded: false,
      requireDiscoveryBeforeBond: true,
      requireBondBeforeNotifications: true,
      discoverServicesOutcomes: <Object?>[
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.pre-bond',
        ),
        null,
        BleFailure(
          kind: BleFailureKind.deviceDisconnected,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.disconnected.post-bond',
        ),
      ],
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.discovery,
    );
    expect(failure?.kind, BleFailureKind.unexpected);
    expect(failure?.operation, BleOperation.discoverServices);
    expect(
      failure?.diagnosticCode,
      'aidex.discovery.devicedisconnected.recovery-exhausted',
    );
    expect(transport.connections, hasLength(3));
    expect(transport.operations, isNot(contains('connect:4')));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(3),
    );
    expect(
      transport.connections.every(
        (connection) => !connection.didRequestStartSession,
      ),
      isTrue,
    );

    await session.disconnect();
  });

  test('vendor authentication precedes protected notification setup', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(
      transport.operations,
      containsAllInOrder(<String>[
        'discoverServices',
        'setNotify:${AidexUuids.f001}',
        'setNotify:${AidexUuids.f002}',
        'write:${AidexUuids.f001}',
        'read:${AidexUuids.f002}',
        'setNotify:${AidexUuids.f003}',
        'setNotify:${AidexUuids.specificOps}',
        'setNotify:${AidexUuids.racp}',
        'setNotify:${AidexUuids.measurement}',
      ]),
    );
    expect(
      transport.connections.every(
        (connection) => !connection.didRequestStartSession,
      ),
      isTrue,
      reason: 'An existing sensor session must never be activated again.',
    );
    expect(
      transport.connections.every(
        (connection) => !connection.didWriteSessionStart,
      ),
      isTrue,
    );

    await session.disconnect();
  });

  test('a pre-auth subscribe failure recovers before vendor pairing', () async {
    final transport = _FakeBleTransport(
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
      ],
      uninitialized: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(transport.connections, hasLength(2));
    expect(transport.connections.first.activeNotificationListenerCount, 0);
    expect(transport.connections.first.notificationCancellationCount, 2);
    expect(
      transport.operations.where(
        (operation) => operation == 'write:${AidexUuids.f001}',
      ),
      hasLength(1),
      reason: 'The failed pre-auth attempt must not start vendor pairing.',
    );
    expect(
      transport.connections.where(
        (connection) => connection.didRequestStartSession,
      ),
      hasLength(1),
    );
    expect(
      transport.connections.where(
        (connection) => connection.didWriteSessionStart,
      ),
      hasLength(1),
    );
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(aidexSubscribeStepMetadataKey)),
    );
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(aidexSubscribeAttemptMetadataKey)),
    );
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(bleFailureKindMetadataKey)),
    );

    await session.disconnect();
  });

  test(
    'a post-auth subscribe failure reauthenticates one fresh link',
    () async {
      final transport = _FakeBleTransport(
        subscribeFailures: <({String uuid, BleFailure failure})>[
          (
            uuid: AidexUuids.specificOps,
            failure: BleFailure(
              kind: BleFailureKind.deviceDisconnected,
              operation: BleOperation.subscribe,
              diagnosticCode: 'fake.subscribe.disconnected.first',
            ),
          ),
        ],
        uninitialized: true,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(transport.connections, hasLength(2));
      expect(transport.connections.first.activeNotificationListenerCount, 0);
      expect(transport.connections.first.notificationCancellationCount, 4);
      expect(
        transport.operations.where(
          (operation) => operation == 'write:${AidexUuids.f001}',
        ),
        hasLength(2),
        reason: 'A fresh F002 token requires fresh link authentication.',
      );
      expect(
        transport.connections.where(
          (connection) => connection.didRequestStartSession,
        ),
        hasLength(1),
        reason: 'Recovery completes before the one-shot activation boundary.',
      );
      expect(
        transport.connections.where(
          (connection) => connection.didWriteSessionStart,
        ),
        hasLength(1),
      );
      expect(
        transport.connections.every((connection) => !connection.didRemoveBond),
        isTrue,
      );

      await session.disconnect();
    },
  );

  test('a second P05 failure is terminal with no third connection', () async {
    final transport = _FakeBleTransport(
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
        (
          uuid: AidexUuids.specificOps,
          failure: BleFailure(
            kind: BleFailureKind.deviceDisconnected,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.disconnected.second',
          ),
        ),
      ],
      uninitialized: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.subscribe,
    );
    expect(
      session.currentSnapshot.metadata[aidexSubscribeStepMetadataKey],
      AidexSubscribeStep.specificOps,
    );
    expect(
      session.currentSnapshot.metadata[aidexSubscribeAttemptMetadataKey],
      AidexSubscribeAttempt.recovery,
    );
    expect(failure?.kind, BleFailureKind.unexpected);
    expect(failure?.operation, BleOperation.subscribe);
    expect(
      failure?.diagnosticCode,
      'aidex.subscribe.devicedisconnected.recovery-exhausted',
    );
    expect(failure?.allowsAutomaticRetry, isFalse);
    expect(transport.connections, hasLength(2));
    expect(transport.operations, isNot(contains('connect:3')));
    expect(
      transport.connections.every(
        (connection) => connection.activeNotificationListenerCount == 0,
      ),
      isTrue,
    );
    expect(
      transport.connections.every(
        (connection) => !connection.didRequestStartSession,
      ),
      isTrue,
    );
    expect(
      transport.connections.every((connection) => !connection.didRemoveBond),
      isTrue,
    );

    await session.disconnect();
  });

  test('disconnect cancels a pending notification recovery', () async {
    final disconnectStarted = Completer<void>();
    final allowDisconnect = Completer<void>();
    final transport = _FakeBleTransport(
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
      ],
      uninitialized: true,
      firstDisconnectStarted: disconnectStarted,
      firstDisconnectRelease: allowDisconnect,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await disconnectStarted.future.timeout(const Duration(seconds: 1));
    final disconnectFuture = session.disconnect();
    allowDisconnect.complete();
    await disconnectFuture;

    expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
    expect(transport.connections, hasLength(1));
    expect(transport.operations, isNot(contains('connect:2')));
    expect(transport.connections.single.activeNotificationListenerCount, 0);
    expect(transport.connections.single.didRequestStartSession, isFalse);
    expect(transport.connections.single.didWriteSessionStart, isFalse);
  });

  test('a non-recoverable subscribe failure does not reconnect', () async {
    final transport = _FakeBleTransport(
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f001,
          failure: BleFailure(
            kind: BleFailureKind.bondRejected,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.authentication-required',
          ),
        ),
      ],
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(failure?.kind, BleFailureKind.bondRejected);
    expect(transport.connections, hasLength(1));
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
    );
    expect(transport.operations, isNot(contains('connect:2')));
    expect(transport.connections.single.activeNotificationListenerCount, 0);
    expect(transport.connections.single.didRemoveBond, isFalse);
    expect(transport.connections.single.didRequestStartSession, isFalse);

    await session.disconnect();
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
      reason: 'Terminal setup cleanup must disconnect the failed GATT once.',
    );

    final retrySession =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await retrySession.initialize();
    expect(retrySession.currentSnapshot.stage, CgmSyncStage.ready);
    expect(transport.connections, hasLength(2));
    await retrySession.disconnect();
  });

  test('P04 and P05 each use only their one bounded recovery', () async {
    final transport = _FakeBleTransport(
      discoverServicesFailures: <BleFailure>[
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.discovery.timeout.first',
        ),
      ],
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
      ],
      uninitialized: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(transport.connections, hasLength(3));
    expect(transport.operations, isNot(contains('connect:4')));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(3),
    );
    expect(
      transport.connections.where(
        (connection) => connection.didRequestStartSession,
      ),
      hasLength(1),
    );
    expect(
      transport.connections.every((connection) => !connection.didRemoveBond),
      isTrue,
    );

    await session.disconnect();
  });

  test('notification recovery reconnect failure remains in P03', () async {
    final transport = _FakeBleTransport(
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
      ],
      reconnectFailure: BleFailure(
        kind: BleFailureKind.sensorPossiblyInUse,
        operation: BleOperation.connect,
        diagnosticCode: 'fake.reconnect.in-use',
      ),
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.reconnect,
    );
    expect(failure?.kind, BleFailureKind.sensorPossiblyInUse);
    expect(failure?.operation, BleOperation.connect);
    expect(transport.connections, hasLength(1));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(1),
    );
    expect(transport.connections.single.didRequestStartSession, isFalse);

    await session.disconnect();
  });

  test('notification recovery rediscovery failure remains in P04', () async {
    final transport = _FakeBleTransport(
      discoverServicesOutcomes: <Object?>[
        null,
        BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.discoverServices,
          diagnosticCode: 'fake.rediscovery.timeout',
        ),
      ],
      subscribeFailures: <({String uuid, BleFailure failure})>[
        (
          uuid: AidexUuids.f002,
          failure: BleFailure(
            kind: BleFailureKind.operationTimedOut,
            operation: BleOperation.subscribe,
            diagnosticCode: 'fake.subscribe.timeout.first',
          ),
        ),
      ],
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
      AidexSetupPhase.discovery,
    );
    expect(failure?.kind, BleFailureKind.operationTimedOut);
    expect(failure?.operation, BleOperation.discoverServices);
    expect(transport.connections, hasLength(2));
    expect(transport.operations, isNot(contains('connect:3')));
    expect(
      transport.connections.every(
        (connection) => !connection.didRequestStartSession,
      ),
      isTrue,
    );

    await session.disconnect();
  });

  test('setup emits only the closed phase set at exact boundaries', () async {
    expect(AidexSetupPhase.values, const <String>{
      'P01',
      'P02',
      'P03',
      'P04',
      'P05',
      'P06',
      'P07',
      'P08',
      'P09',
      'P10',
    });
    final transport = _FakeBleTransport(
      initiallyBonded: false,
      requireDiscoveryBeforeBond: true,
      requireBondBeforeNotifications: true,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    final observed = <String>{
      if (session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey]
          case final String initialPhase)
        initialPhase,
    };
    final subscription = session.snapshots.listen((snapshot) {
      final phase = snapshot.metadata[aidexSetupPhaseMetadataKey];
      if (phase != null) {
        observed.add(phase);
      }
    });

    await session.initialize();

    expect(observed, AidexSetupPhase.values);
    expect(session.currentSnapshot.stage, CgmSyncStage.ready);
    expect(
      session.currentSnapshot.metadata,
      isNot(contains(aidexSetupPhaseMetadataKey)),
      reason: 'Completed setup phases must not mislabel runtime failures.',
    );
    await subscription.cancel();
    await session.disconnect();
  });

  test(
    'post-bond reconnect failure preserves a non-retryable BLE failure',
    () async {
      final transport = _FakeBleTransport(
        initiallyBonded: false,
        reconnectFailure: BleFailure(
          kind: BleFailureKind.sensorPossiblyInUse,
          operation: BleOperation.connect,
          diagnosticCode: 'fake.reconnect.in-use',
        ),
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
      expect(session.currentSnapshot.stage, CgmSyncStage.error);
      expect(failure?.kind, BleFailureKind.sensorPossiblyInUse);
      expect(failure?.operation, BleOperation.connect);
      expect(failure?.diagnosticCode, 'fake.reconnect.in-use');
      expect(failure?.allowsAutomaticRetry, isFalse);
      expect(
        session.currentSnapshot.metadata[aidexSetupPhaseMetadataKey],
        AidexSetupPhase.reconnect,
      );
      expect(
        transport.operations.where(
          (operation) => operation == 'discoverServices',
        ),
        hasLength(1),
      );
      expect(transport.connections.single.didRemoveBond, isFalse);
      expect(transport.connections.single.didRequestStartSession, isFalse);

      await session.disconnect();
    },
  );

  test(
    'bond-time disconnect event is ignored until the fresh GATT link',
    () async {
      final transport = _FakeBleTransport(
        initiallyBonded: false,
        disconnectDuringBonding: true,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(transport.connections, hasLength(2));
      expect(
        BleFailure.fromMetadata(session.currentSnapshot.metadata),
        isNull,
        reason: 'The intentional bond transition is not a lost connection.',
      );
      expect(
        transport.operations,
        containsAllInOrder(<String>[
          'ensureBonded',
          'bondConnectionDropped',
          'disconnect',
          'connect:2',
          'discoverServices',
        ]),
      );

      await session.disconnect();
    },
  );

  test(
    'post-bond reconnect cannot repeat explicit sensor activation',
    () async {
      final transport = _FakeBleTransport(
        initiallyBonded: false,
        uninitialized: true,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize();

      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(transport.connections, hasLength(2));
      expect(
        transport.connections
            .where((connection) => connection.didRequestStartSession)
            .length,
        1,
      );
      expect(
        transport.connections
            .where((connection) => connection.didWriteSessionStart)
            .length,
        1,
      );
      await session.disconnect();
    },
  );

  test('disconnect cancels a pending post-bond reconnect', () async {
    final disconnectStarted = Completer<void>();
    final allowDisconnect = Completer<void>();
    final transport = _FakeBleTransport(
      initiallyBonded: false,
      uninitialized: true,
      firstDisconnectStarted: disconnectStarted,
      firstDisconnectRelease: allowDisconnect,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await disconnectStarted.future.timeout(const Duration(seconds: 1));
    final disconnectFuture = session.disconnect();
    allowDisconnect.complete();
    await disconnectFuture;

    expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
    expect(transport.connections, hasLength(1));
    expect(transport.operations, isNot(contains('connect:2')));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(1),
    );
    expect(transport.connections.single.didRequestStartSession, isFalse);
    expect(transport.connections.single.didWriteSessionStart, isFalse);
  });

  test(
    'disconnect cancels setup while the initial connection is pending',
    () async {
      final connectStarted = Completer<void>();
      final allowConnect = Completer<void>();
      final transport = _FakeBleTransport(
        initialConnectStarted: connectStarted,
        initialConnectRelease: allowConnect,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await connectStarted.future.timeout(const Duration(seconds: 1));
      final disconnectFuture = session.disconnect();
      allowConnect.complete();
      await disconnectFuture;

      expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
      expect(transport.connections, hasLength(1));
      expect(
        transport.operations,
        containsAllInOrder(<String>['connect:1', 'disconnect']),
      );
      expect(transport.operations, isNot(contains('ensureBonded')));
      expect(transport.operations, isNot(contains('discoverServices')));
      expect(transport.connections.single.didRequestStartSession, isFalse);
      expect(transport.connections.single.didWriteSessionStart, isFalse);
    },
  );

  test('disconnect cancels setup before pairing can start', () async {
    final bondStateReadStarted = Completer<void>();
    final allowBondStateRead = Completer<void>();
    final transport = _FakeBleTransport(
      initialBondStateReadStarted: bondStateReadStarted,
      initialBondStateReadRelease: allowBondStateRead,
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await bondStateReadStarted.future.timeout(const Duration(seconds: 1));
    final disconnectFuture = session.disconnect();
    allowBondStateRead.complete();
    await disconnectFuture;

    expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
    expect(transport.operations, isNot(contains('ensureBonded')));
    expect(
      transport.operations.where(
        (operation) => operation == 'discoverServices',
      ),
      hasLength(1),
    );
    expect(transport.connections.single.didRequestStartSession, isFalse);
    expect(transport.connections.single.didWriteSessionStart, isFalse);
  });

  test('bond failure exposes only safe structured recovery metadata', () async {
    final transport = _FakeBleTransport(
      bondFailure: BleFailure(
        kind: BleFailureKind.sensorPossiblyInUse,
        operation: BleOperation.bond,
        diagnosticCode: 'fbp.android.bond.busy',
      ),
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    final logs = <CgmLogEntry>[];
    final subscription = session.logs.listen(logs.add);

    await session.initialize();
    await Future<void>.delayed(Duration.zero);

    final snapshot = session.currentSnapshot;
    final failure = BleFailure.fromMetadata(snapshot.metadata);
    expect(snapshot.stage, CgmSyncStage.error);
    expect(snapshot.lastError, 'Bluetooth setup could not be completed.');
    expect(snapshot.metadata[aidexSetupPhaseMetadataKey], AidexSetupPhase.bond);
    expect(failure?.kind, BleFailureKind.sensorPossiblyInUse);
    expect(failure?.operation, BleOperation.bond);
    expect(failure?.diagnosticCode, 'fbp.android.bond.busy');
    expect(failure?.allowsAutomaticRetry, isFalse);
    expect(transport.lastConnection.didRemoveBond, isFalse);
    expect(transport.lastConnection.didVendorUnpair, isFalse);
    expect(
      transport.operations,
      containsAllInOrder(<String>[
        'connect:1',
        'discoverServices',
        'currentBondState',
        'read:${AidexUuids.f005}',
        'ensureBonded',
        'disconnect',
      ]),
    );
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
    );
    expect(
      logs.map((entry) => entry.message).join('\n'),
      contains('fbp.android.bond.busy'),
    );
    expect(
      logs.map((entry) => entry.message).join('\n'),
      isNot(contains(session.sensor.deviceId)),
    );

    await subscription.cancel();
    await session.disconnect();
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
    );
  });

  test(
    'sensor-paired F005 with no OS bond exposes asymmetric bond diagnostic',
    () async {
      final transport = _FakeBleTransport(
        initialVendorPairState: 0x01,
        bondFailure: BleFailure(
          kind: BleFailureKind.sensorPossiblyInUse,
          operation: BleOperation.bond,
          diagnosticCode: 'fbp.android.bond.busy',
        ),
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;

      await session.initialize().timeout(const Duration(milliseconds: 100));
      await Future<void>.delayed(Duration.zero);

      final snapshot = session.currentSnapshot;
      final failure = BleFailure.fromMetadata(snapshot.metadata);
      expect(snapshot.stage, CgmSyncStage.error);
      expect(
        snapshot.metadata[aidexSetupPhaseMetadataKey],
        AidexSetupPhase.bond,
      );
      expect(failure?.kind, BleFailureKind.bondRejected);
      expect(failure?.operation, BleOperation.bond);
      expect(failure?.diagnosticCode, 'aidex.bond.sensor-paired-os-unbonded');
      expect(failure?.allowsAutomaticRetry, isFalse);
      expect(transport.lastConnection.didRemoveBond, isFalse);
      expect(transport.lastConnection.didVendorUnpair, isFalse);
      expect(
        transport.operations,
        containsAllInOrder(<String>[
          'connect:1',
          'discoverServices',
          'currentBondState',
          'read:${AidexUuids.f005}',
          'ensureBonded',
          'disconnect',
        ]),
      );
      expect(
        transport.operations.where((operation) => operation == 'disconnect'),
        hasLength(1),
      );

      await session.disconnect();
      expect(
        transport.operations.where((operation) => operation == 'disconnect'),
        hasLength(1),
      );
    },
  );

  test('sensor-paired F005 preserves an unrelated Bluetooth failure', () async {
    final transport = _FakeBleTransport(
      initialVendorPairState: 0x01,
      bondFailure: BleFailure(
        kind: BleFailureKind.bluetoothOff,
        operation: BleOperation.bond,
        diagnosticCode: 'fbp.android.bond.bluetooth-off',
      ),
    );
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;

    await session.initialize();
    await Future<void>.delayed(Duration.zero);

    final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
    expect(failure?.kind, BleFailureKind.bluetoothOff);
    expect(failure?.operation, BleOperation.bond);
    expect(failure?.diagnosticCode, 'fbp.android.bond.bluetooth-off');
    expect(transport.lastConnection.didRemoveBond, isFalse);
    expect(transport.lastConnection.didVendorUnpair, isFalse);
    expect(
      transport.operations.where((operation) => operation == 'disconnect'),
      hasLength(1),
    );

    await session.disconnect();
  });

  for (final testCase
      in <
        ({
          String name,
          bool includeFeature,
          List<int> feature,
          Object? readFailure,
          String expectedLabel,
          bool expectRead,
        })
      >[
        (
          name: '00 04 00 supported',
          includeFeature: true,
          feature: <int>[0x00, 0x04, 0x00],
          readFailure: null,
          expectedLabel:
              'bms-delete-all-le-without-authorization-code-operand-supported',
          expectRead: true,
        ),
        (
          name: '00 08 00 unsupported',
          includeFeature: true,
          feature: <int>[0x00, 0x08, 0x00],
          readFailure: null,
          expectedLabel:
              'bms-delete-all-le-without-authorization-code-operand-unsupported',
          expectRead: true,
        ),
        (
          name: 'missing feature unavailable',
          includeFeature: false,
          feature: <int>[0x00, 0x04, 0x00],
          readFailure: null,
          expectedLabel: 'bms-feature-unavailable',
          expectRead: false,
        ),
        (
          name: 'empty feature unavailable',
          includeFeature: true,
          feature: <int>[],
          readFailure: null,
          expectedLabel: 'bms-feature-unavailable',
          expectRead: true,
        ),
        (
          name: 'malformed feature unsupported',
          includeFeature: true,
          feature: <int>[0x04],
          readFailure: null,
          expectedLabel:
              'bms-delete-all-le-without-authorization-code-operand-unsupported',
          expectRead: true,
        ),
        (
          name: 'read failure',
          includeFeature: true,
          feature: <int>[0x00, 0x04, 0x00],
          readFailure: StateError('private simulated BMS read detail'),
          expectedLabel: 'bms-feature-read-failed',
          expectRead: true,
        ),
      ]) {
    test('debug BMS feature probe reports ${testCase.name} safely', () async {
      final transport = _FakeBleTransport(
        initialVendorPairState: 0x01,
        includeBondManagementFeature: testCase.includeFeature,
        bondManagementFeature: testCase.feature,
        bondManagementFeatureReadFailure: testCase.readFailure,
        bondFailure: BleFailure(
          kind: BleFailureKind.sensorPossiblyInUse,
          operation: BleOperation.bond,
          diagnosticCode: 'fbp.android.bond.busy',
        ),
      );
      late final AidexSession session;
      final debugOutput = <String>[];

      await runZoned(
        () async {
          session =
              await _activationTestDriver(
                    transport,
                  ).connect(_activationTestSensor(allowSessionActivation: true))
                  as AidexSession;
          await session.initialize().timeout(const Duration(milliseconds: 100));
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => debugOutput.add(line),
        ),
      );

      expect(
        debugOutput.where(
          (line) => line == 'OGBLE setup=${testCase.expectedLabel}',
        ),
        hasLength(1),
      );
      final combinedOutput = debugOutput.join('\n');
      expect(combinedOutput, isNot(contains(session.sensor.deviceId)));
      expect(combinedOutput, isNot(contains('2AA5')));
      expect(combinedOutput, isNot(contains('000400')));
      expect(combinedOutput, isNot(contains('00 04')));
      expect(combinedOutput, isNot(contains('private simulated')));
      expect(
        transport.operations.contains(
          'read:${AidexUuids.bondManagementFeature}',
        ),
        testCase.expectRead,
      );
      if (testCase.expectRead) {
        expect(
          transport.operations,
          containsAllInOrder(<String>[
            'discoverServices',
            'currentBondState',
            'read:${AidexUuids.f005}',
            'read:${AidexUuids.bondManagementFeature}',
            'ensureBonded',
          ]),
        );
        expect(
          transport.operations.where(
            (operation) =>
                operation == 'read:${AidexUuids.bondManagementFeature}',
          ),
          hasLength(1),
        );
      }
      expect(
        transport.operations,
        isNot(contains('write:${AidexUuids.bondManagementControlPoint}')),
      );
      expect(transport.lastConnection.didClearBondViaBms, isFalse);
      expect(transport.lastConnection.didVendorUnpair, isFalse);
      expect(transport.lastConnection.didRemoveBond, isFalse);
      expect(transport.lastConnection.didRequestStartSession, isFalse);
      final failure = BleFailure.fromMetadata(session.currentSnapshot.metadata);
      expect(failure?.kind, BleFailureKind.bondRejected);
      expect(failure?.diagnosticCode, 'aidex.bond.sensor-paired-os-unbonded');

      await session.disconnect();
    });
  }

  test('debug BMS feature probe requires the asymmetric pair state', () async {
    final unpairedTransport = _FakeBleTransport(
      initialVendorPairState: 0x00,
      bondFailure: BleFailure(
        kind: BleFailureKind.sensorPossiblyInUse,
        operation: BleOperation.bond,
        diagnosticCode: 'fbp.android.bond.busy',
      ),
    );
    final unpairedSession =
        await _activationTestDriver(
              unpairedTransport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await unpairedSession.initialize();

    expect(
      unpairedTransport.operations,
      isNot(contains('read:${AidexUuids.bondManagementFeature}')),
    );
    expect(
      unpairedTransport.operations,
      isNot(contains('write:${AidexUuids.bondManagementControlPoint}')),
    );
    expect(unpairedTransport.lastConnection.didClearBondViaBms, isFalse);
    expect(unpairedTransport.lastConnection.didVendorUnpair, isFalse);
    expect(unpairedTransport.lastConnection.didRemoveBond, isFalse);
    await unpairedSession.disconnect();

    final bondedTransport = _FakeBleTransport(initialVendorPairState: 0x01);
    final bondedSession =
        await _activationTestDriver(
              bondedTransport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await bondedSession.initialize();

    expect(
      bondedTransport.operations,
      isNot(contains('read:${AidexUuids.bondManagementFeature}')),
    );
    expect(
      bondedTransport.operations,
      isNot(contains('write:${AidexUuids.bondManagementControlPoint}')),
    );
    expect(bondedTransport.lastConnection.didClearBondViaBms, isFalse);
    expect(bondedTransport.lastConnection.didVendorUnpair, isFalse);
    expect(bondedTransport.lastConnection.didRemoveBond, isFalse);
    await bondedSession.disconnect();
  });

  for (final testCase
      in const <
        ({
          String name,
          List<int> feature,
          CgmBondTransferScope scope,
          int opcode,
        })
      >[
        (
          name: 'requesting-device LE',
          feature: <int>[0x10],
          scope: CgmBondTransferScope.requestingDeviceLe,
          opcode: 0x03,
        ),
        (
          name: 'all-LE',
          feature: <int>[0x00, 0x04, 0x00],
          scope: CgmBondTransferScope.allLe,
          opcode: 0x06,
        ),
      ]) {
    test('explicit transfer completes the ${testCase.name} BMS flow', () async {
      final transport = _FakeBleTransport(
        bondManagementFeature: testCase.feature,
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await session.initialize();
      transport.operations.clear();
      transport.lastConnection.operations.clear();

      final plan = await session.inspectBondTransfer();
      var acceptedStateCalls = 0;
      expect(plan.scope, testCase.scope);
      expect(plan.requiresManualCleanup, isFalse);
      await session.executeBondTransfer(
        plan,
        onSensorAccepted: () async {
          acceptedStateCalls += 1;
          transport.operations.add('persistSensorAccepted');
        },
      );

      expect(acceptedStateCalls, 1);
      expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
      expect(
        session.currentSnapshot.metadata[cgmBondTransferStateMetadataKey],
        'complete',
      );
      expect(transport.lastConnection.bondManagementOpcode, testCase.opcode);
      expect(
        transport.lastConnection.bondManagementWriteWithoutResponse,
        isFalse,
      );
      expect(transport.lastConnection.didRemoveBond, isTrue);
      expect(transport.lastConnection.didVendorUnpair, isFalse);
      expect(transport.lastConnection.didRequestStartSession, isFalse);
      expect(
        transport.operations,
        containsAllInOrder(<String>[
          'currentBondState',
          'read:${AidexUuids.bondManagementFeature}',
          'currentBondState',
          'read:${AidexUuids.bondManagementFeature}',
          'write:${AidexUuids.bondManagementControlPoint}',
          'persistSensorAccepted',
          'disconnect',
          'removeBond',
          'currentBondState',
        ]),
      );
      expect(
        transport.operations.where(
          (operation) =>
              operation == 'write:${AidexUuids.bondManagementControlPoint}',
        ),
        hasLength(1),
      );
      expect(
        transport.operations.indexOf('disconnect'),
        lessThan(transport.operations.indexOf('removeBond')),
      );

      await session.disconnect();
    });

    test(
      'manual cleanup accepts one ${testCase.name} request and disconnects',
      () async {
        final transport = _FakeBleTransport(
          supportsBondLifecycle: false,
          configureLink: (link, _) => link.supportsSensorBondRelease = true,
          bondManagementFeature: testCase.feature,
        );
        final session =
            await _activationTestDriver(
                  transport,
                ).connect(_activationTestSensor())
                as AidexSession;
        addTearDown(session.disconnect);
        await session.initialize();
        expect(transport.operations, isNot(contains('currentBondState')));
        expect(
          transport.operations,
          isNot(contains('read:${AidexUuids.bondManagementFeature}')),
        );
        transport.operations.clear();
        final plan = await session.inspectBondTransfer();
        expect(plan.requiresManualCleanup, isTrue);
        expect(plan.scope, testCase.scope);
        final connection = transport.lastConnection;
        expect(connection.bondManagementOpcode, isNull);
        await session.executeBondTransfer(
          plan,
          onSensorAccepted: () async => transport.operations.add('persist'),
        );
        expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
        expect(
          session.currentSnapshot.metadata[cgmBondTransferStateMetadataKey],
          'sensor-accepted',
        );
        expect(connection.bondManagementOpcode, testCase.opcode);
        expect(connection.bondManagementWriteWithoutResponse, isFalse);
        expect(connection.didVendorUnpair, isFalse);
        expect(connection.didRequestStartSession, isFalse);
        expect(connection.didRemoveBond, isFalse);
        expect(transport.operations, isNot(contains('currentBondState')));
        expect(
          transport.operations,
          containsAllInOrder([
            'read:${AidexUuids.serialNumber}',
            'read:${AidexUuids.bondManagementFeature}',
            'read:${AidexUuids.serialNumber}',
            'read:${AidexUuids.bondManagementFeature}',
            'write:${AidexUuids.bondManagementControlPoint}',
            'persist',
            'disconnect',
          ]),
        );
        await expectLater(
          session.executeBondTransfer(plan, onSensorAccepted: () async {}),
          throwsA(isA<CgmBondTransferException>()),
        );
        expect(
          transport.operations.where(
            (op) => op == 'write:${AidexUuids.bondManagementControlPoint}',
          ),
          hasLength(1),
        );
      },
    );
  }

  test(
    'accepted-state persistence failure disconnects without local removal',
    () async {
      final transport = _FakeBleTransport(
        bondManagementFeature: const <int>[0x10],
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await session.initialize();
      final plan = await session.inspectBondTransfer();
      var acceptedStateCalls = 0;

      await expectLater(
        session.executeBondTransfer(
          plan,
          onSensorAccepted: () async {
            acceptedStateCalls += 1;
            throw StateError('private durable-state failure');
          },
        ),
        throwsA(
          isA<CgmBondTransferException>()
              .having(
                (failure) => failure.kind,
                'kind',
                CgmBondTransferFailureKind.statePersistenceFailed,
              )
              .having(
                (failure) => failure.outcome,
                'outcome',
                CgmBondTransferOutcome.sensorAccepted,
              ),
        ),
      );

      expect(acceptedStateCalls, 1);
      expect(transport.lastConnection.didRemoveBond, isFalse);
      expect(transport.lastConnection.didVendorUnpair, isFalse);
      expect(
        transport.operations.where(
          (operation) =>
              operation == 'write:${AidexUuids.bondManagementControlPoint}',
        ),
        hasLength(1),
      );
      expect(transport.operations, contains('disconnect'));
      expect(
        session.currentSnapshot.metadata[cgmBondTransferStateMetadataKey],
        'sensor-accepted',
      );
      expect(
        session.currentSnapshot.metadata[cgmBondTransferDiagnosticMetadataKey],
        'cgm.bond-transfer.state-persistence-failed',
      );
      expect(
        session.currentSnapshot.lastError,
        isNot(contains('private durable-state failure')),
      );
      await session.disconnect();
    },
  );

  test('transfer revalidates the BMS feature before its one write', () async {
    final transport = _FakeBleTransport(
      bondManagementFeature: const <int>[0x10],
    );
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;
    await session.initialize();
    final plan = await session.inspectBondTransfer();
    transport.lastConnection.setBondManagementFeature(const <int>[0x00, 0x04]);

    await expectLater(
      session.executeBondTransfer(plan, onSensorAccepted: () async {}),
      throwsA(
        isA<CgmBondTransferException>().having(
          (failure) => failure.kind,
          'kind',
          CgmBondTransferFailureKind.featureChanged,
        ),
      ),
    );

    expect(transport.lastConnection.bondManagementOpcode, isNull);
    expect(transport.lastConnection.didRemoveBond, isFalse);
    await session.disconnect();
  });

  test(
    'ambiguous BMS write is terminal and never removes or retries',
    () async {
      final transport = _FakeBleTransport(
        bondManagementFeature: const <int>[0x10],
        bondManagementWriteFailure: BleFailure(
          kind: BleFailureKind.operationTimedOut,
          operation: BleOperation.write,
          diagnosticCode: 'fake.bms.write-timeout',
        ),
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await session.initialize();
      final plan = await session.inspectBondTransfer();

      await expectLater(
        session.executeBondTransfer(plan, onSensorAccepted: () async {}),
        throwsA(
          isA<CgmBondTransferException>()
              .having(
                (failure) => failure.kind,
                'kind',
                CgmBondTransferFailureKind.sensorResponseUnknown,
              )
              .having(
                (failure) => failure.outcome,
                'outcome',
                CgmBondTransferOutcome.unknown,
              ),
        ),
      );

      expect(transport.lastConnection.didRemoveBond, isFalse);
      expect(transport.lastConnection.didVendorUnpair, isFalse);
      expect(transport.lastConnection.bondManagementOpcode, 0x03);
      expect(session.currentSnapshot.stage, CgmSyncStage.error);
      expect(
        session.currentSnapshot.metadata[cgmBondTransferStateMetadataKey],
        'unknown',
      );
      expect(
        session.currentSnapshot.metadata[cgmBondTransferDiagnosticMetadataKey],
        'cgm.bond-transfer.sensor-response-unknown',
      );

      await expectLater(
        session.executeBondTransfer(plan, onSensorAccepted: () async {}),
        throwsA(
          isA<CgmBondTransferException>().having(
            (failure) => failure.kind,
            'kind',
            CgmBondTransferFailureKind.sessionNotReady,
          ),
        ),
      );
      expect(
        transport.operations.where(
          (operation) =>
              operation == 'write:${AidexUuids.bondManagementControlPoint}',
        ),
        hasLength(1),
      );
      await session.disconnect();
    },
  );

  test(
    'accepted transfer never removes local bond before disconnect success',
    () async {
      final transport = _FakeBleTransport(
        bondManagementFeature: const <int>[0x10],
        disconnectFailure: StateError('private disconnect failure'),
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await session.initialize();
      final plan = await session.inspectBondTransfer();

      await expectLater(
        session.executeBondTransfer(plan, onSensorAccepted: () async {}),
        throwsA(
          isA<CgmBondTransferException>()
              .having(
                (failure) => failure.kind,
                'kind',
                CgmBondTransferFailureKind.disconnectUnconfirmed,
              )
              .having(
                (failure) => failure.outcome,
                'outcome',
                CgmBondTransferOutcome.sensorAccepted,
              ),
        ),
      );

      expect(transport.lastConnection.didRemoveBond, isFalse);
      expect(transport.lastConnection.bondManagementOpcode, 0x03);
      expect(
        session.currentSnapshot.metadata[cgmBondTransferDiagnosticMetadataKey],
        'cgm.bond-transfer.disconnect-unconfirmed',
      );
      expect(
        session.currentSnapshot.lastError,
        isNot(contains('private disconnect failure')),
      );
      await session.disconnect();
    },
  );

  test(
    'accepted transfer reports local removal failure without a resend',
    () async {
      final transport = _FakeBleTransport(
        bondManagementFeature: const <int>[0x10],
        removeBondFailure: StateError('private remove failure'),
      );
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      await session.initialize();
      final plan = await session.inspectBondTransfer();

      await expectLater(
        session.executeBondTransfer(plan, onSensorAccepted: () async {}),
        throwsA(
          isA<CgmBondTransferException>().having(
            (failure) => failure.kind,
            'kind',
            CgmBondTransferFailureKind.localBondRemovalFailed,
          ),
        ),
      );

      expect(transport.lastConnection.didRemoveBond, isTrue);
      expect(
        transport.operations.where(
          (operation) =>
              operation == 'write:${AidexUuids.bondManagementControlPoint}',
        ),
        hasLength(1),
      );
      expect(
        transport.operations.indexOf('disconnect'),
        lessThan(transport.operations.indexOf('removeBond')),
      );
      expect(
        session.currentSnapshot.lastError,
        isNot(contains('private remove failure')),
      );
      await session.disconnect();
    },
  );

  test('accepted transfer verifies Android removed the local bond', () async {
    final transport = _FakeBleTransport(
      bondManagementFeature: const <int>[0x10],
      removeBondLeavesBonded: true,
    );
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;
    await session.initialize();
    final plan = await session.inspectBondTransfer();

    await expectLater(
      session.executeBondTransfer(plan, onSensorAccepted: () async {}),
      throwsA(
        isA<CgmBondTransferException>().having(
          (failure) => failure.kind,
          'kind',
          CgmBondTransferFailureKind.localBondRemovalUnconfirmed,
        ),
      ),
    );

    expect(transport.lastConnection.didRemoveBond, isTrue);
    expect(
      transport.operations.where(
        (operation) =>
            operation == 'write:${AidexUuids.bondManagementControlPoint}',
      ),
      hasLength(1),
    );
    expect(
      session.currentSnapshot.metadata[cgmBondTransferDiagnosticMetadataKey],
      'cgm.bond-transfer.local-bond-removal-unconfirmed',
    );
    await session.disconnect();
  });

  group('new device sync after unpair', () {
    // Both radios expose the same active session and retained history.
    // No app state, saved offsets or history rows cross between the hosts.
    _FakeBleTransport host({required bool android, required bool source}) {
      return _FakeBleTransport(
        supportsBondLifecycle: android,
        initiallyBonded: source || !android,
        configureLink: (link, _) => link.supportsSensorBondRelease = !android,
        bondManagementFeature: const [0x10],
        historyRangePayload: const [1, 1, 0, 5, 0, 5, 0],
        initialSessionStart: DateTime.utc(2026, 4, 2, 3, 3, 10),
        initialElapsedMinutes: 85,
      );
    }

    Future<AidexSession> connectFresh(_FakeBleTransport radio) async {
      final session =
          await _activationTestDriver(
                radio,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;
      addTearDown(session.disconnect);
      final synced = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await synced.timeout(const Duration(seconds: 3));
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      expect(session.currentSnapshot.history, isNotEmpty);
      expect(radio.lastConnection.requestedHistoryIndices.first, 1);
      return session;
    }

    for (final source in ['Apple', 'Android']) {
      for (final destination in ['Apple', 'Android']) {
        test(
          '$source to $destination reads retained history without restarting the session',
          () async {
            final oldHost = host(android: source == 'Android', source: true);
            final first = await connectFresh(oldHost);
            final prior = first.currentSnapshot.history;
            final plan = await first.inspectBondTransfer();
            var accepted = 0;
            await first.executeBondTransfer(
              plan,
              onSensorAccepted: () async {
                accepted++;
              },
            );
            expect(accepted, 1);
            expect(first.currentSnapshot.stage, CgmSyncStage.disconnected);
            expect(oldHost.lastConnection.didRemoveBond, source == 'Android');

            final newHost = host(
              android: destination == 'Android',
              source: false,
            );
            final second = await connectFresh(newHost);
            final synced = second.currentSnapshot.history;
            expect(synced, hasLength(prior.length));
            for (var index = 0; index < prior.length; index++) {
              expect(
                synced[index].sensorMinute == prior[index].sensorMinute,
                isTrue,
              );
              expect(synced[index].valueMgdl == prior[index].valueMgdl, isTrue);
            }
            for (final link in [
              ...oldHost.connections,
              ...newHost.connections,
            ]) {
              expect(link.didRequestStartSession, isFalse);
              expect(link.didWriteSessionStart, isFalse);
              expect(link.didVendorUnpair, isFalse);
            }
            expect(
              newHost.connections.every(
                (link) => link.bondManagementOpcode == null,
              ),
              isTrue,
            );
          },
        );
      }
    }
  });

  group('sensor-side unpair safeguards', () {
    Future<AidexSession> ready(_FakeBleTransport transport) async {
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor())
              as AidexSession;
      addTearDown(session.disconnect);
      await session.initialize();
      expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      return session;
    }

    for (final defect in [
      'duplicate service',
      'duplicate control point',
      'misplaced feature',
      'wrong parent reference',
      'unreadable feature',
      'write without response only',
    ]) {
      test('$defect blocks unpair without blocking sync', () async {
        final transport = _FakeBleTransport(
          supportsBondLifecycle: false,
          configureLink: (link, _) {
            link.supportsSensorBondRelease = true;
            final service = link._services.removeLast();
            final control = service.characteristics.first;
            final feature = service.characteristics.last;
            switch (defect) {
              case 'duplicate service':
                link._services.add(
                  const BleService(
                    uuid: '0000181e-0000-1000-8000-00805f9b34fb',
                    characteristics: [],
                  ),
                );
              case 'duplicate control point':
                service.characteristics.add(control);
              case 'misplaced feature':
                service.characteristics.removeLast();
                link._services.add(
                  BleService(
                    uuid: AidexUuids.cgmService,
                    characteristics: [
                      feature.copyWith(serviceUuid: AidexUuids.cgmService),
                    ],
                  ),
                );
              case 'wrong parent reference':
                service.characteristics[0] = control.copyWith(
                  serviceUuid: AidexUuids.cgmService,
                );
              case 'unreadable feature':
                service.characteristics[1] = feature.copyWith(
                  properties: const BleCharacteristicProperties(),
                );
              case 'write without response only':
                service.characteristics[0] = control.copyWith(
                  properties: const BleCharacteristicProperties(
                    writeWithoutResponse: true,
                  ),
                );
            }
            link._services.add(service);
          },
        );
        final session = await ready(transport);
        await expectLater(
          session.inspectBondTransfer(),
          throwsA(
            isA<CgmBondTransferException>().having(
              (e) => e.kind,
              'kind',
              CgmBondTransferFailureKind.serviceUnavailable,
            ),
          ),
        );
        expect(
          transport.operations,
          isNot(contains('read:${AidexUuids.bondManagementFeature}')),
        );
        expect(transport.lastConnection.bondManagementOpcode, isNull);
        expect(session.currentSnapshot.stage, CgmSyncStage.ready);
      });
    }

    test('a missing local bond cannot fall back to manual cleanup', () async {
      final transport = _FakeBleTransport(
        configureLink: (link, _) => link.supportsSensorBondRelease = true,
      );
      final session = await ready(transport);
      final plan = await session.inspectBondTransfer();
      expect(plan.requiresManualCleanup, isFalse);
      transport.lastConnection._isBonded = false;
      await expectLater(
        session.executeBondTransfer(plan, onSensorAccepted: () async {}),
        throwsA(
          isA<CgmBondTransferException>().having(
            (e) => e.kind,
            'kind',
            CgmBondTransferFailureKind.localBondMissing,
          ),
        ),
      );
      expect(transport.lastConnection.bondManagementOpcode, isNull);
    });

    test(
      'duplicate Device Information serial cannot authorize unpair',
      () async {
        final transport = _FakeBleTransport(
          supportsBondLifecycle: false,
          configureLink: (link, _) {
            link.supportsSensorBondRelease = true;
            link.addRevision(
              AidexUuids.serialNumber,
              link._reads[AidexUuids.serialNumber]!,
            );
          },
        );
        final session = await ready(transport);
        await expectLater(
          session.inspectBondTransfer(),
          throwsA(
            isA<CgmBondTransferException>().having(
              (e) => e.kind,
              'kind',
              CgmBondTransferFailureKind.linkNotAuthenticated,
            ),
          ),
        );
        expect(transport.lastConnection.bondManagementOpcode, isNull);
      },
    );

    for (final change in [
      'peripheral',
      'serial',
      'cleanup mode',
      'scope',
      'link loss',
    ]) {
      test('rechecks $change before writing', () async {
        final transport = _FakeBleTransport(
          supportsBondLifecycle: false,
          configureLink: (link, _) => link.supportsSensorBondRelease = true,
          bondManagementFeature: const [0x10],
        );
        final session = await ready(transport);
        var plan = await session.inspectBondTransfer();
        final link = transport.lastConnection;
        switch (change) {
          case 'peripheral':
            link.deviceId = 'different-peer';
          case 'serial':
            link._reads[AidexUuids.serialNumber] = Uint8List.fromList(
              'mismatch'.codeUnits,
            );
          case 'cleanup mode':
            plan = CgmBondTransferPlan(plan.scope);
          case 'scope':
            link.setBondManagementFeature(const [0, 4]);
          case 'link loss':
            link.onBondFeatureRead = link.emitDisconnected;
        }
        await expectLater(
          session.executeBondTransfer(
            plan,
            onSensorAccepted: () async => fail('unexpected write'),
          ),
          throwsA(
            isA<CgmBondTransferException>().having(
              (e) => e.outcome,
              'outcome',
              CgmBondTransferOutcome.notStarted,
            ),
          ),
        );
        expect(link.bondManagementOpcode, isNull);
        expect(link.didRemoveBond, isFalse);
      });
    }

    for (final lostResponse in [true, false]) {
      final step = lostResponse ? 'write' : 'disconnect';
      test('uncertain $step stops without retry or local removal', () async {
        final transport = _FakeBleTransport(
          supportsBondLifecycle: false,
          configureLink: (link, _) => link.supportsSensorBondRelease = true,
          bondManagementWriteFailure: lostResponse
              ? TimeoutException('write')
              : null,
          disconnectFailure: lostResponse
              ? null
              : TimeoutException('disconnect'),
        );
        final session = await ready(transport);
        final plan = await session.inspectBondTransfer();
        var accepted = false;
        await expectLater(
          session.executeBondTransfer(
            plan,
            onSensorAccepted: () async => accepted = true,
          ),
          throwsA(
            isA<CgmBondTransferException>().having(
              (e) => e.outcome,
              'outcome',
              lostResponse
                  ? CgmBondTransferOutcome.unknown
                  : CgmBondTransferOutcome.sensorAccepted,
            ),
          ),
        );
        expect(accepted, !lostResponse);
        expect(session.currentSnapshot.stage, CgmSyncStage.error);
        await expectLater(
          session.executeBondTransfer(plan, onSensorAccepted: () async {}),
          throwsA(isA<CgmBondTransferException>()),
        );
        expect(
          transport.operations.where(
            (op) => op == 'write:${AidexUuids.bondManagementControlPoint}',
          ),
          hasLength(1),
        );
        expect(transport.lastConnection.didRemoveBond, isFalse);
        expect(transport.operations, isNot(contains('currentBondState')));
      });
    }
  });

  test('a host without either capability does not read F005 or BMS', () async {
    final transport = _FakeBleTransport(supportsBondLifecycle: false);
    final session =
        await _activationTestDriver(transport).connect(_activationTestSensor())
            as AidexSession;
    await session.initialize();

    expect(transport.operations, isNot(contains('read:${AidexUuids.f005}')));
    await expectLater(
      session.inspectBondTransfer(),
      throwsA(
        isA<CgmBondTransferException>().having(
          (failure) => failure.kind,
          'kind',
          CgmBondTransferFailureKind.unsupportedPlatform,
        ),
      ),
    );
    expect(
      transport.operations,
      isNot(contains('read:${AidexUuids.bondManagementFeature}')),
    );
    expect(transport.lastConnection.didRemoveBond, isFalse);
    await session.disconnect();
  });

  test('connection-state stream errors become safe session errors', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await session.initialize();

    transport.lastConnection.emitConnectionError(
      BleFailure(
        kind: BleFailureKind.deviceDisconnected,
        operation: BleOperation.connect,
        diagnosticCode: 'fake.connection.stream',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      BleFailure.fromMetadata(session.currentSnapshot.metadata)?.kind,
      BleFailureKind.deviceDisconnected,
    );
    await session.disconnect();
  });

  test('disconnect events expose safe structured recovery metadata', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await session.initialize();

    transport.lastConnection.emitDisconnected();
    await Future<void>.delayed(Duration.zero);

    final snapshot = session.currentSnapshot;
    final failure = BleFailure.fromMetadata(snapshot.metadata);
    expect(snapshot.stage, CgmSyncStage.disconnected);
    expect(snapshot.metadata, isNot(contains(aidexSetupPhaseMetadataKey)));
    expect(failure?.kind, BleFailureKind.deviceDisconnected);
    expect(failure?.operation, BleOperation.connect);
    expect(failure?.diagnosticCode, 'aidex.connection.disconnected');
    expect(snapshot.lastError, isNot(contains(session.sensor.deviceId)));
    await session.disconnect();
  });

  test(
    'link loss interrupts pending history and ignores late packets',
    () async {
      final transport = _FakeBleTransport(
        historyRangePayload: const [1, 1, 0, 1, 0, 0, 0],
      );
      final driver = _activationTestDriver(transport);
      final sensor = _activationTestSensor();
      final session = await driver.connect(sensor) as AidexSession;
      final initial = session.snapshots.firstWhere(
        (s) => s.historySync.lastSyncAt != null,
      );
      await session.initialize();
      await initial;
      final link = transport.lastConnection;
      final pending = Completer<void>();
      link.sendVendorResponse = (opcode) {
        if (opcode == AidexVendorOpcode.getHistoryRange) {
          pending.complete();
          return false;
        }
        return true;
      };
      final disconnected = isA<BleFailure>().having(
        (e) => e.kind,
        'kind',
        BleFailureKind.deviceDisconnected,
      );
      final first = expectLater(session.syncHistory(), throwsA(disconnected));
      await pending.future;
      final queued = expectLater(session.syncHistory(), throwsA(disconnected));
      final lost = session.snapshots.firstWhere(
        (s) => s.stage == CgmSyncStage.disconnected,
      );
      link.emitDisconnected();
      await lost;
      link.emitMeasurementMinute(80);
      link.emitNotificationError(
        AidexUuids.measurement,
        StateError('stale link'),
      );
      await Future.wait([
        first,
        queued,
      ]).timeout(const Duration(milliseconds: 500));
      await Future<void>.delayed(Duration.zero);
      expect(session.currentSnapshot.stage, CgmSyncStage.disconnected);
      expect(session.currentSnapshot.historySync.inProgress, isFalse);
      expect(session.currentSnapshot.latestReading, isNull);
      expect(link.requestedHistoryRangeCount, 2);
      await session.disconnect();

      final resumed = await driver.connect(sensor) as AidexSession;
      addTearDown(resumed.disconnect);
      await resumed.initialize();
      final recovered = resumed.snapshots.firstWhere(
        (s) => s.latestReading?.sensorMinute == 81,
      );
      transport.lastConnection.emitMeasurementMinute(81);
      expect((await recovered).stage, CgmSyncStage.ready);
      expect(transport.lastConnection.didRequestStartSession, isFalse);
      expect(link.didVendorUnpair, isFalse);
      expect(link.didRemoveBond, isFalse);
    },
  );

  test('a failed vendor write releases its pending response timeout', () async {
    const timeout = Duration(milliseconds: 80);
    final transport = _FakeBleTransport(initialElapsedMinutes: 50);
    final driver = _activationTestDriver(
      transport,
      vendorCommandTimeout: timeout,
    );
    final session =
        await driver.connect(_activationTestSensor()) as AidexSession;
    addTearDown(session.disconnect);
    await session.initialize();
    final failure = BleFailure(
      kind: BleFailureKind.deviceDisconnected,
      operation: BleOperation.write,
      diagnosticCode: 'test.write.link-lost',
    );
    transport.lastConnection.sendVendorResponse = (_) => throw failure;
    await expectLater(session.refreshLiveData(), throwsA(same(failure)));
    // A timeout left on an unobserved response future fails the test zone.
    await Future<void>.delayed(timeout * 2);
  });

  test(
    'disconnect after pairing error preserves non-retryable failure',
    () async {
      final transport = _FakeBleTransport();
      final session =
          await _activationTestDriver(
                transport,
              ).connect(_activationTestSensor(allowSessionActivation: true))
              as AidexSession;
      await session.initialize();
      const diagnosticCode = 'fake.bond.rejected';

      transport.lastConnection.emitConnectionError(
        BleFailure(
          kind: BleFailureKind.bondRejected,
          operation: BleOperation.bond,
          diagnosticCode: diagnosticCode,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      transport.lastConnection.emitDisconnected();
      await Future<void>.delayed(Duration.zero);

      final snapshot = session.currentSnapshot;
      final failure = BleFailure.fromMetadata(snapshot.metadata);
      expect(snapshot.stage, CgmSyncStage.disconnected);
      expect(snapshot.metadata, isNot(contains(aidexSetupPhaseMetadataKey)));
      expect(failure?.kind, BleFailureKind.bondRejected);
      expect(failure?.operation, BleOperation.bond);
      expect(failure?.diagnosticCode, diagnosticCode);
      expect(failure?.allowsAutomaticRetry, isFalse);
      await session.disconnect();
    },
  );

  test('notification stream errors become safe session errors', () async {
    final transport = _FakeBleTransport();
    final session =
        await _activationTestDriver(
              transport,
            ).connect(_activationTestSensor(allowSessionActivation: true))
            as AidexSession;
    await session.initialize();

    transport.lastConnection.emitNotificationError(
      AidexUuids.measurement,
      BleFailure(
        kind: BleFailureKind.bondRejected,
        operation: BleOperation.subscribe,
        diagnosticCode: 'fake.notification.stream',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(session.currentSnapshot.stage, CgmSyncStage.error);
    expect(
      BleFailure.fromMetadata(session.currentSnapshot.metadata)?.kind,
      BleFailureKind.bondRejected,
    );
    await session.disconnect();
  });

  group('auto-update recovery', () {
    late DateTime now;
    late AidexSession session;
    late _FakeBleConnection link;
    late List<AidexVendorOpcode> commands;
    late Completer<void> polled;
    const get = AidexVendorOpcode.getAutoUpdateStatus;
    const set = AidexVendorOpcode.setAutoUpdateStatus;
    const poll = AidexVendorOpcode.getBroadcastData;

    setUp(() async {
      now = DateTime.utc(2026, 4, 2, 6);
      final transport = _FakeBleTransport(
        initialSessionStart: now.subtract(const Duration(minutes: 85)),
        initialElapsedMinutes: 85,
        historyRangePayload: const [1, 85, 0, 85, 0, 1, 0],
        autoUpdateEnabled: false,
      );
      final driver = _activationTestDriver(transport, clock: () => now);
      session = await driver.connect(_activationTestSensor()) as AidexSession;
      addTearDown(session.disconnect);
      link = transport.lastConnection;
      commands = [];
      polled = Completer<void>();
      link.autoUpdateReply = [1, 2];
      link.sendVendorResponse = (op) {
        if (op == get || op == set || op == poll) commands.add(op);
        if (op == poll &&
            !polled.isCompleted &&
            session.currentSnapshot.historySync.lastSyncAt != null) {
          polled.complete();
        }
        return true;
      };
    });

    Future<void> start() async {
      // Initial history schedules an immediate poll after its last page.
      // Let it finish before advancing the test clock or replacing the reply.
      await session.initialize();
      await polled.future.timeout(const Duration(seconds: 1));
      await session.getCommunicationInterval();
    }

    Future<void> refresh(Duration elapsed) async {
      now = now.add(elapsed);
      await session.refreshLiveData();
      // Drain any recheck queued behind the poll.
      await session.getCommunicationInterval();
    }

    test('a rejected poll precedes the recheck and verified enable', () async {
      await start();
      link.broadcastPayload = [1, 86, 0, 0, 0, 0, 109, 0x88, 2, 0, 0];
      link.autoUpdateReply = null;
      await refresh(const Duration(seconds: 59));
      expect(commands.where((op) => op == get), hasLength(1));
      expect(commands, isNot(contains(set)));
      commands.clear();
      await refresh(const Duration(seconds: 1));
      expect(commands, [poll, get, set, get]);
      expect(session.currentSnapshot.health.liveReadingRejected, isTrue);
      commands.clear();
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll]);
    });

    test('incomplete broadcasts allow only two spaced rechecks', () async {
      await start();
      for (var i = 0; i < 5; i++) {
        await refresh(const Duration(minutes: 1));
        await refresh(Duration.zero);
        expect(commands.where((op) => op == get), hasLength(i == 0 ? 2 : 3));
      }
      expect(commands, isNot(contains(set)));
    });

    test('a confirmed setup does not arm retries', () async {
      link.autoUpdateReply = [1, 1];
      await start();
      commands.clear();
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll]);
    });

    test('a failed setup read can recover without blocking the poll', () async {
      final record = link.sendVendorResponse!;
      link.sendVendorResponse = (op) {
        if (op == get) throw StateError('read unavailable');
        return record(op);
      };
      await start();
      final pending = Completer<void>();
      link.sendVendorResponse = (op) {
        record(op);
        if (op != get) return true;
        pending.complete();
        return false;
      };
      commands.clear();
      now = now.add(const Duration(minutes: 1));
      final primary = session.refreshLiveData();
      await pending.future.timeout(const Duration(seconds: 1));
      await primary.timeout(const Duration(milliseconds: 100));
      expect(commands, [poll, get]);
    });

    test('an unverified setup write is never repeated', () async {
      link.autoUpdateReply = [1, 0];
      await start();
      expect(commands.where((op) => op == set), hasLength(1));
      commands.clear();
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll]);
    });

    test('a working live channel needs no configuration change', () async {
      await start();
      link.autoUpdateReply = null;
      link.emitMeasurementMinute(86);
      await session.snapshots.firstWhere(
        (s) => s.latestReading?.source == CgmRecordSource.standard,
      );
      commands.clear();
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll]);
    });

    test('a lost write response never triggers another write', () async {
      await start();
      link.autoUpdateReply = null;
      final record = link.sendVendorResponse!;
      link.sendVendorResponse = (op) {
        record(op);
        if (op == set) throw StateError('unknown write outcome');
        return true;
      };
      commands.clear();
      await refresh(const Duration(minutes: 1));
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll, get, set, poll]);
    });

    test('manual disable wins during an in-flight status read', () async {
      await start();
      link.autoUpdateReply = null;
      final record = link.sendVendorResponse!;
      Future<void>? disable;
      link.sendVendorResponse = (op) {
        if (op == get) disable ??= session.setAutoUpdateStatus(false);
        return record(op);
      };
      commands.clear();
      await refresh(const Duration(minutes: 1));
      await disable!;
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll, get, set, poll]);
      expect(await session.getAutoUpdateStatus(), isFalse);
    });

    test('a disconnect during the recheck prevents any write', () async {
      await start();
      link.autoUpdateReply = null;
      final record = link.sendVendorResponse!;
      link.sendVendorResponse = (op) {
        if (op == get) link.emitDisconnected();
        return record(op);
      };
      final lost = session.snapshots.firstWhere(
        (s) => s.stage == CgmSyncStage.disconnected,
      );
      commands.clear();
      now = now.add(const Duration(minutes: 1));
      await session.refreshLiveData();
      await lost.timeout(const Duration(seconds: 1));
      expect(commands, [poll, get]);
      expect(link.didSetAutoUpdate, isFalse);
    });

    test('a timed-out live poll still queues a due recheck', () async {
      await start();
      final record = link.sendVendorResponse!;
      link.sendVendorResponse = (op) => record(op) && op != poll;
      link.autoUpdateReply = null;
      commands.clear();
      now = now.add(const Duration(minutes: 1));
      await expectLater(
        session.refreshLiveData(),
        throwsA(isA<TimeoutException>()),
      );
      await session.getCommunicationInterval();
      expect(commands, [poll, get, set, get]);
    });

    test('a repeated valid minute allows a recheck only once stale', () async {
      link.broadcastPayload = [1, 85, 0, 0, 0, 0, 109, 0x80, 2, 0, 0];
      await start();
      link.autoUpdateReply = null;
      commands.clear();
      await refresh(const Duration(minutes: 1));
      expect(commands, [poll]);
      final first = session.currentSnapshot.latestReading!;
      expect(first.source, CgmRecordSource.broadcast);
      commands.clear();
      await refresh(const Duration(minutes: 3));
      expect(commands.first, poll);
      expect(commands.where((op) => op != poll), [get, set, get]);
      expect(
        session.currentSnapshot.latestReading?.recordedAt,
        first.recordedAt,
      );
    });
  });
}

class _CountingDecoder extends AidexReadingDecoder {
  final paths = <String>{};

  @override
  List<CgmReading> measurements(List<int> bytes) {
    paths.add('notification');
    return super.measurements(bytes);
  }

  @override
  AidexVendorBroadcastData broadcast(List<int> bytes) {
    paths.add('broadcast');
    return super.broadcast(bytes);
  }

  @override
  AidexVendorHistoryPage? history(
    List<int> bytes, {
    required CgmRecordSource source,
  }) {
    paths.add(source.name);
    return super.history(bytes, source: source);
  }
}

AidexSensorDriver _activationTestDriver(
  _FakeBleTransport transport, {
  CgmFirmwareRouter<AidexReadingDecoder>? firmwareRouter,
  DateTime Function()? clock,
  Duration vendorCommandTimeout = const Duration(seconds: 1),
}) {
  return AidexSensorDriver(
    transport,
    firmwareRouter: firmwareRouter,
    clock: clock ?? () => DateTime.parse('2026-04-02T04:28:10Z'),
    timingProfile: AidexTimingProfile(
      gattGap: Duration.zero,
      discoveryRecoveryCloseGap: Duration.zero,
      discoveryRecoveryPostConnectSettle: Duration.zero,
      subscriptionRecoveryCloseGap: Duration.zero,
      subscriptionRecoveryPostConnectSettle: Duration.zero,
      postStartSession: Duration.zero,
      postSessionStartWrite: Duration.zero,
      vendorPairTimeout: const Duration(seconds: 1),
      vendorCommandTimeout: vendorCommandTimeout,
    ),
  );
}

DiscoveredSensor _activationTestSensor({
  bool? allowSessionActivation,
  Map<String, String> metadata = const {},
}) {
  return DiscoveredSensor(
    driverId: 'aidex',
    deviceId: 'AA:BB:CC:DD:EE:FF',
    displayName: 'AiDEX-2222293Q2E',
    storageKey: 'serial:2222293Q2E',
    rssi: -40,
    capabilities: const CgmCapabilities(
      supportsDirectBle: true,
      supportsVendorPairing: true,
      supportsHistory: true,
      supportsDiagnostics: true,
      supportsCalibration: true,
      supportsAutoUpdateControl: true,
    ),
    metadata: <String, String>{
      ...metadata,
      'serial': '2222293Q2E',
      if (allowSessionActivation != null)
        cgmAllowSessionActivationMetadataKey: allowSessionActivation.toString(),
    },
  );
}

class _FakeBleTransport implements BleTransport {
  _FakeBleTransport({
    this.configureLink,
    bool failDiscoverServicesOnce = false,
    List<BleFailure> discoverServicesFailures = const <BleFailure>[],
    List<Object?> discoverServicesOutcomes = const <Object?>[],
    List<({String uuid, BleFailure failure})> subscribeFailures =
        const <({String uuid, BleFailure failure})>[],
    this.autoUpdateEnabled = true,
    this.initialSessionStart,
    this.initialElapsedMinutes,
    this.initialSessionStopped,
    this.uninitialized = false,
    this.malformedSessionStart = false,
    this.initiallyBonded = true,
    this.requireDiscoveryBeforeBond = false,
    this.requireBondBeforeNotifications = false,
    this.disconnectDuringBonding = false,
    this.bondFailure,
    this.initialVendorPairState = 0x00,
    this.includeBondManagementFeature = true,
    this.bondManagementFeature = const <int>[0x00, 0x04, 0x00],
    this.bondManagementFeatureReadFailure,
    this.supportsBondLifecycle = true,
    this.bondManagementWriteFailure,
    this.disconnectFailure,
    this.removeBondFailure,
    this.removeBondLeavesBonded = false,
    this.historyRangePayload,
    this.reconnectFailure,
    this.initialConnectStarted,
    this.initialConnectRelease,
    this.initialBondStateReadStarted,
    this.initialBondStateReadRelease,
    this.firstDisconnectStarted,
    this.firstDisconnectRelease,
  }) : _isBonded =
           initiallyBonded &&
           !requireBondBeforeNotifications &&
           bondFailure == null,
       _discoverServicesOutcomes = <Object?>[
         if (failDiscoverServicesOnce) StateError('Device is disconnected'),
         if (discoverServicesOutcomes.isNotEmpty)
           ...discoverServicesOutcomes
         else
           ...discoverServicesFailures,
       ],
       _subscribeFailures = <({String uuid, BleFailure failure})>[
         ...subscribeFailures,
       ];

  final void Function(_FakeBleConnection, int)? configureLink;
  final bool autoUpdateEnabled;
  final DateTime? initialSessionStart;
  final int? initialElapsedMinutes;
  final bool? initialSessionStopped;
  final bool uninitialized;
  final bool malformedSessionStart;
  final bool initiallyBonded;
  final bool requireDiscoveryBeforeBond;
  final bool requireBondBeforeNotifications;
  final bool disconnectDuringBonding;
  final BleFailure? bondFailure;
  final int initialVendorPairState;
  final bool includeBondManagementFeature;
  final List<int> bondManagementFeature;
  final Object? bondManagementFeatureReadFailure;
  final bool supportsBondLifecycle;
  final Object? bondManagementWriteFailure;
  final Object? disconnectFailure;
  final Object? removeBondFailure;
  final bool removeBondLeavesBonded;
  final List<int>? historyRangePayload;
  final BleFailure? reconnectFailure;
  final Completer<void>? initialConnectStarted;
  final Completer<void>? initialConnectRelease;
  final Completer<void>? initialBondStateReadStarted;
  final Completer<void>? initialBondStateReadRelease;
  final Completer<void>? firstDisconnectStarted;
  final Completer<void>? firstDisconnectRelease;
  final List<_FakeBleConnection> connections = <_FakeBleConnection>[];
  final List<String> operations = <String>[];
  final List<Object?> _discoverServicesOutcomes;
  final List<({String uuid, BleFailure failure})> _subscribeFailures;
  bool _isBonded;
  late _FakeBleConnection lastConnection;

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final attempt = connections.length + 1;
    operations.add('connect:$attempt');
    final failure = reconnectFailure;
    if (attempt == 2 && failure != null) {
      throw failure;
    }
    lastConnection = _FakeBleConnection(
      deviceId,
      autoUpdateEnabled: autoUpdateEnabled,
      initialSessionStart: initialSessionStart,
      initialElapsedMinutes: initialElapsedMinutes,
      initialSessionStopped: initialSessionStopped,
      uninitialized: uninitialized,
      malformedSessionStart: malformedSessionStart,
      initiallyBonded: _isBonded,
      requireDiscoveryBeforeBond: requireDiscoveryBeforeBond,
      requireBondBeforeNotifications: requireBondBeforeNotifications,
      disconnectDuringBonding: disconnectDuringBonding,
      bondFailure: bondFailure,
      initialVendorPairState: initialVendorPairState,
      includeBondManagementFeature: includeBondManagementFeature,
      bondManagementFeature: bondManagementFeature,
      bondManagementFeatureReadFailure: bondManagementFeatureReadFailure,
      supportsBondLifecycle: supportsBondLifecycle,
      bondManagementWriteFailure: bondManagementWriteFailure,
      disconnectFailure: disconnectFailure,
      removeBondFailure: removeBondFailure,
      removeBondLeavesBonded: removeBondLeavesBonded,
      historyRangePayload: historyRangePayload,
      sharedOperations: operations,
      takeDiscoverServicesFailure: _takeDiscoverServicesFailure,
      takeSubscribeFailure: _takeSubscribeFailure,
      onBonded: () => _isBonded = true,
      onBondRemoved: () => _isBonded = false,
      disconnectStarted: connections.isEmpty ? firstDisconnectStarted : null,
      disconnectRelease: connections.isEmpty ? firstDisconnectRelease : null,
      bondStateReadStarted: connections.isEmpty
          ? initialBondStateReadStarted
          : null,
      bondStateReadRelease: connections.isEmpty
          ? initialBondStateReadRelease
          : null,
    );
    configureLink?.call(lastConnection, attempt);
    connections.add(lastConnection);
    if (attempt == 1) {
      final connectStarted = initialConnectStarted;
      if (connectStarted != null && !connectStarted.isCompleted) {
        connectStarted.complete();
      }
      await initialConnectRelease?.future;
    }
    return lastConnection;
  }

  Object? _takeDiscoverServicesFailure() {
    if (_discoverServicesOutcomes.isEmpty) {
      return null;
    }
    return _discoverServicesOutcomes.removeAt(0);
  }

  BleFailure? _takeSubscribeFailure(String uuid) {
    final index = _subscribeFailures.indexWhere(
      (candidate) => candidate.uuid == uuid,
    );
    if (index < 0) {
      return null;
    }
    return _subscribeFailures.removeAt(index).failure;
  }

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) async* {
    yield const BleScanResult(
      deviceId: 'AA:BB:CC:DD:EE:FF',
      deviceName: 'AiDEX-2222293Q2E',
      rssi: -40,
      serviceUuids: <String>[AidexUuids.cgmService],
      manufacturerData: <BleManufacturerData>[
        BleManufacturerData(
          companyId: 0x0059,
          bytes: <int>[
            0x00,
            0x01,
            0x00,
            0x08,
            0x02,
            0x00,
            0x55,
            0x88,
            0x00,
            0x56,
            0x80,
            0x00,
            0x57,
            0x84,
          ],
        ),
      ],
    );
  }
}

class _FakeBleConnection implements BleSensorBondRelease {
  _FakeBleConnection(
    this.deviceId, {
    bool autoUpdateEnabled = true,
    DateTime? initialSessionStart,
    int? initialElapsedMinutes,
    bool? initialSessionStopped,
    bool uninitialized = false,
    bool malformedSessionStart = false,
    required bool initiallyBonded,
    bool requireDiscoveryBeforeBond = false,
    bool requireBondBeforeNotifications = false,
    bool disconnectDuringBonding = false,
    BleFailure? bondFailure,
    int initialVendorPairState = 0x00,
    bool includeBondManagementFeature = true,
    List<int> bondManagementFeature = const <int>[0x00, 0x04, 0x00],
    Object? bondManagementFeatureReadFailure,
    bool supportsBondLifecycle = true,
    Object? bondManagementWriteFailure,
    Object? disconnectFailure,
    Object? removeBondFailure,
    bool removeBondLeavesBonded = false,
    List<int>? historyRangePayload,
    required List<String> sharedOperations,
    required Object? Function() takeDiscoverServicesFailure,
    required BleFailure? Function(String uuid) takeSubscribeFailure,
    required void Function() onBonded,
    required void Function() onBondRemoved,
    Completer<void>? disconnectStarted,
    Completer<void>? disconnectRelease,
    Completer<void>? bondStateReadStarted,
    Completer<void>? bondStateReadRelease,
  }) : _autoUpdateEnabled = autoUpdateEnabled,
       _requireDiscoveryBeforeBond = requireDiscoveryBeforeBond,
       _requireBondBeforeNotifications = requireBondBeforeNotifications,
       _disconnectDuringBonding = disconnectDuringBonding,
       _bondFailure = bondFailure,
       _bondManagementFeatureReadFailure = bondManagementFeatureReadFailure,
       _supportsBondLifecycle = supportsBondLifecycle,
       _bondManagementWriteFailure = bondManagementWriteFailure,
       _disconnectFailure = disconnectFailure,
       _removeBondFailure = removeBondFailure,
       _removeBondLeavesBonded = removeBondLeavesBonded,
       _historyRangePayload = historyRangePayload,
       _sharedOperations = sharedOperations,
       _takeDiscoverServicesFailure = takeDiscoverServicesFailure,
       _takeSubscribeFailure = takeSubscribeFailure,
       _onBonded = onBonded,
       _onBondRemoved = onBondRemoved,
       _disconnectStarted = disconnectStarted,
       _disconnectRelease = disconnectRelease,
       _bondStateReadStarted = bondStateReadStarted,
       _bondStateReadRelease = bondStateReadRelease,
       _isBonded = initiallyBonded {
    _services = <BleService>[
      const BleService(
        uuid: AidexUuids.deviceInfoService,
        characteristics: <BleCharacteristicRef>[
          BleCharacteristicRef(
            serviceUuid: AidexUuids.deviceInfoService,
            characteristicUuid: AidexUuids.manufacturerName,
            properties: BleCharacteristicProperties(read: true),
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.deviceInfoService,
            characteristicUuid: AidexUuids.modelNumber,
            properties: BleCharacteristicProperties(read: true),
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.deviceInfoService,
            characteristicUuid: AidexUuids.serialNumber,
            properties: BleCharacteristicProperties(read: true),
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.deviceInfoService,
            characteristicUuid: AidexUuids.softwareRevision,
            properties: BleCharacteristicProperties(read: true),
          ),
        ],
      ),
      const BleService(
        uuid: AidexUuids.cgmService,
        characteristics: <BleCharacteristicRef>[
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.measurement,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.feature,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.status,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.sessionStart,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.sessionRunTime,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.racp,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.specificOps,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.f001,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.f002,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.f003,
          ),
          BleCharacteristicRef(
            serviceUuid: AidexUuids.cgmService,
            characteristicUuid: AidexUuids.f005,
          ),
        ],
      ),
      BleService(
        uuid: AidexUuids.bondManagementService,
        characteristics: <BleCharacteristicRef>[
          const BleCharacteristicRef(
            serviceUuid: AidexUuids.bondManagementService,
            characteristicUuid: AidexUuids.bondManagementControlPoint,
            properties: BleCharacteristicProperties(write: true),
          ),
          if (includeBondManagementFeature)
            const BleCharacteristicRef(
              serviceUuid: AidexUuids.bondManagementService,
              characteristicUuid: AidexUuids.bondManagementFeature,
              properties: BleCharacteristicProperties(read: true),
            ),
        ],
      ),
    ];

    final crypto = deriveAidexCrypto('2222293Q2E');
    _serialIv = crypto.iv;
    _expectedSecret = crypto.secret;
    _rawSeed = Uint8List.fromList(
      List<int>.generate(16, (index) => index + 16),
    );
    _sessionKey = Uint8List.fromList(List<int>.generate(16, (index) => index));
    final pairPlaintext = Uint8List.fromList(<int>[
      ..._sessionKey,
      vendorCrc8(_sessionKey),
    ]);
    _pairResponse = aesCfb128Encrypt(pairPlaintext, _rawSeed, _serialIv);

    final effectiveInitialStart =
        initialSessionStart ??
        (uninitialized ? null : DateTime.parse('2026-04-02T03:27:10Z'));
    final initialStart = effectiveInitialStart == null
        ? () {
            final zeroStart = Uint8List(9);
            final zeroStartCrc = crc16CcittFalse(zeroStart);
            return Uint8List.fromList(<int>[
              ...zeroStart,
              zeroStartCrc & 0xFF,
              (zeroStartCrc >> 8) & 0xFF,
            ]);
          }()
        : buildAidexSessionStartPayload(effectiveInitialStart);
    final initialElapsedMinute =
        initialElapsedMinutes ?? (effectiveInitialStart == null ? 0 : 61);
    _reads[AidexUuids.manufacturerName] = Uint8List.fromList(
      'Microtech Medical'.codeUnits,
    );
    _reads[AidexUuids.modelNumber] = Uint8List.fromList('GX-01S'.codeUnits);
    _reads[AidexUuids.serialNumber] = Uint8List.fromList(
      '2222293Q2E'.codeUnits,
    );
    _reads[AidexUuids.softwareRevision] = Uint8List.fromList('1.8.1'.codeUnits);
    _reads[AidexUuids.feature] = bytesFromHex('419101590c2b');
    _reads[AidexUuids.status] = _statusPayload(
      initialElapsedMinute,
      sessionStopped: initialSessionStopped,
    );
    _reads[AidexUuids.sessionStart] = initialStart;
    if (malformedSessionStart) {
      _reads[AidexUuids.sessionStart] = Uint8List.fromList(<int>[0x01, 0x02]);
    }
    _reads[AidexUuids.sessionRunTime] = bytesFromHex('6801ad8f');
    _reads[AidexUuids.f002] = _pairResponse;
    _reads[AidexUuids.f005] = Uint8List.fromList(<int>[initialVendorPairState]);
    _reads[AidexUuids.bondManagementFeature] = Uint8List.fromList(
      bondManagementFeature,
    );
  }

  @override
  String deviceId;

  @override
  bool supportsSensorBondRelease = false;

  late final List<BleService> _services;
  final StreamController<BleConnectionState> _connectionStates =
      StreamController<BleConnectionState>.broadcast();
  final Map<String, StreamController<List<int>>> _notifications =
      <String, StreamController<List<int>>>{};
  final Map<String, Uint8List> _reads = <String, Uint8List>{};
  late final Uint8List _expectedSecret;
  late final Uint8List _rawSeed;
  late final Uint8List _sessionKey;
  late final Uint8List _serialIv;
  late final Uint8List _pairResponse;
  bool _autoUpdateEnabled;
  final bool _requireDiscoveryBeforeBond;
  final bool _requireBondBeforeNotifications;
  final bool _disconnectDuringBonding;
  final BleFailure? _bondFailure;
  final Object? _bondManagementFeatureReadFailure;
  final bool _supportsBondLifecycle;
  final Object? _bondManagementWriteFailure;
  final Object? _disconnectFailure;
  final Object? _removeBondFailure;
  final bool _removeBondLeavesBonded;
  final List<int>? _historyRangePayload;
  final List<String> _sharedOperations;
  final Object? Function() _takeDiscoverServicesFailure;
  final BleFailure? Function(String uuid) _takeSubscribeFailure;
  final void Function() _onBonded;
  final void Function() _onBondRemoved;
  final Completer<void>? _disconnectStarted;
  final Completer<void>? _disconnectRelease;
  final Completer<void>? _bondStateReadStarted;
  final Completer<void>? _bondStateReadRelease;
  bool _didPauseBondStateRead = false;
  bool _isBonded;
  bool _didInjectInvalidHistoryFrame = false;
  bool didVendorUnpair = false;
  bool didClearBondViaBms = false;
  bool didRemoveBond = false;
  bool didSetAutoUpdate = false;
  List<int>? autoUpdateReply;
  bool didRequestStartSession = false;
  bool didWriteSessionStart = false;
  int? bondManagementOpcode;
  bool? bondManagementWriteWithoutResponse;
  int requestedHistoryRangeCount = 0;
  final List<int> requestedHistoryIndices = <int>[];
  final List<int> requestedRawHistoryIndices = <int>[];
  bool Function(AidexVendorOpcode)? sendVendorResponse;
  void Function()? onPairWrite;
  List<int> Function()? onStatusRead;
  void Function()? onBondFeatureRead;
  bool returnUnusableHistory = false;
  final Map<int, List<int>> historyPageRecords = {};
  List<int> broadcastPayload = [0x55, 0];
  final List<String> operations = <String>[];

  int get activeNotificationListenerCount => _notifications.values
      .where((controller) => controller.hasListener)
      .length;

  int get notificationCancellationCount => operations
      .where((operation) => operation.startsWith('cancelNotification:'))
      .length;

  @override
  Stream<BleConnectionState> get connectionStates => _connectionStates.stream;

  void removeIdentityField(String uuid) {
    final info = _services.first;
    _services[0] = BleService(
      uuid: info.uuid,
      characteristics: info.characteristics
          .where((ref) => ref.characteristicUuid != uuid)
          .toList(),
    );
  }

  void addRevision(
    String uuid,
    List<int> value, {
    bool readable = true,
    String service = AidexUuids.deviceInfoService,
  }) {
    final ref = BleCharacteristicRef(
      serviceUuid: service,
      characteristicUuid: uuid,
      properties: BleCharacteristicProperties(read: readable),
    );
    _services.add(BleService(uuid: service, characteristics: [ref]));
    _reads[uuid] = Uint8List.fromList(value);
  }

  void emitConnectionError(Object error) {
    _connectionStates.addError(error, StackTrace.current);
  }

  void emitDisconnected() {
    _connectionStates.add(BleConnectionState.disconnected);
  }

  void emitNotificationError(String uuid, Object error) {
    _notifications[uuid]!.addError(error, StackTrace.current);
  }

  void emitMeasurementMinute(int minute) {
    _notifications[AidexUuids.measurement]!.add(<int>[
      0x07,
      0x00,
      100,
      0x00,
      minute & 0xFF,
      (minute >> 8) & 0xFF,
      0x80,
    ]);
  }

  void setBondManagementFeature(List<int> value) {
    _reads[AidexUuids.bondManagementFeature] = Uint8List.fromList(value);
  }

  @override
  bool get supportsBondLifecycle => _supportsBondLifecycle;

  @override
  Future<BleBondState> currentBondState() async {
    _recordOperation('currentBondState');
    if (!_didPauseBondStateRead) {
      _didPauseBondStateRead = true;
      final bondStateReadStarted = _bondStateReadStarted;
      if (bondStateReadStarted != null && !bondStateReadStarted.isCompleted) {
        bondStateReadStarted.complete();
      }
      await _bondStateReadRelease?.future;
    }
    return _isBonded ? BleBondState.bonded : BleBondState.unbonded;
  }

  @override
  Future<List<BleService>> discoverServices() async {
    _recordOperation('discoverServices');
    final failure = _takeDiscoverServicesFailure();
    if (failure != null) {
      if (failure is BleFailure &&
          failure.kind == BleFailureKind.deviceDisconnected) {
        _connectionStates.add(BleConnectionState.disconnected);
        await Future<void>.delayed(Duration.zero);
      }
      throw failure;
    }
    return _services;
  }

  @override
  Future<void> disconnect() async {
    _recordOperation('disconnect');
    final disconnectFailure = _disconnectFailure;
    if (disconnectFailure != null) {
      throw disconnectFailure;
    }
    final disconnectStarted = _disconnectStarted;
    if (disconnectStarted != null && !disconnectStarted.isCompleted) {
      disconnectStarted.complete();
    }
    await _disconnectRelease?.future;
    if (!_connectionStates.isClosed) {
      _connectionStates.add(BleConnectionState.disconnected);
    }
    await _connectionStates.close();
    for (final controller in _notifications.values) {
      await controller.close();
    }
  }

  @override
  Future<void> ensureBonded() async {
    _recordOperation('ensureBonded');
    if (_requireDiscoveryBeforeBond &&
        !_sharedOperations.contains('discoverServices')) {
      throw StateError('Bonding attempted before service discovery');
    }
    final failure = _bondFailure;
    if (failure != null) {
      throw failure;
    }
    if (_disconnectDuringBonding) {
      _recordOperation('bondConnectionDropped');
      _connectionStates.add(BleConnectionState.disconnected);
      await Future<void>.delayed(Duration.zero);
    }
    _isBonded = true;
    _onBonded();
  }

  @override
  Future<void> removeBond() async {
    _recordOperation('removeBond');
    didRemoveBond = true;
    final removeBondFailure = _removeBondFailure;
    if (removeBondFailure != null) {
      throw removeBondFailure;
    }
    if (!_removeBondLeavesBonded) {
      _isBonded = false;
      _onBondRemoved();
    }
  }

  @override
  Stream<List<int>> notifications(BleCharacteristicRef characteristic) {
    return _notificationController(characteristic.characteristicUuid).stream;
  }

  @override
  Future<List<int>> read(BleCharacteristicRef characteristic) async {
    _recordOperation('read:${characteristic.characteristicUuid}');
    if (characteristic.characteristicUuid == AidexUuids.status &&
        onStatusRead != null) {
      return onStatusRead!();
    }
    if (characteristic.characteristicUuid == AidexUuids.bondManagementFeature) {
      onBondFeatureRead?.call();
    }
    if (characteristic.characteristicUuid == AidexUuids.bondManagementFeature &&
        _bondManagementFeatureReadFailure != null) {
      throw _bondManagementFeatureReadFailure;
    }
    return _reads[characteristic.characteristicUuid] ?? Uint8List(0);
  }

  @override
  Future<void> requestMtu(int mtu) async {
    _recordOperation('requestMtu:$mtu');
  }

  @override
  Future<void> setNotify(
    BleCharacteristicRef characteristic,
    bool enabled,
  ) async {
    final uuid = characteristic.characteristicUuid;
    _recordOperation('setNotify:$uuid');
    if (_requireBondBeforeNotifications && !_isBonded) {
      throw BleFailure(
        kind: BleFailureKind.bondRejected,
        operation: BleOperation.subscribe,
        diagnosticCode: 'fake.subscribe.authentication-required',
      );
    }
    _notificationController(uuid);
    final failure = _takeSubscribeFailure(uuid);
    if (failure != null) {
      if (failure.kind == BleFailureKind.deviceDisconnected) {
        _connectionStates.add(BleConnectionState.disconnected);
        await Future<void>.delayed(Duration.zero);
      }
      throw failure;
    }
  }

  StreamController<List<int>> _notificationController(String uuid) {
    return _notifications.putIfAbsent(
      uuid,
      () => StreamController<List<int>>.broadcast(
        onCancel: () => _recordOperation('cancelNotification:$uuid'),
      ),
    );
  }

  void _recordOperation(String operation) {
    operations.add(operation);
    _sharedOperations.add(operation);
  }

  @override
  Future<void> write(
    BleCharacteristicRef characteristic,
    List<int> value, {
    bool withoutResponse = false,
  }) async {
    final uuid = characteristic.characteristicUuid;
    _recordOperation('write:$uuid');
    if (uuid == AidexUuids.bondManagementControlPoint) {
      bondManagementOpcode = value.single;
      bondManagementWriteWithoutResponse = withoutResponse;
      final failure = _bondManagementWriteFailure;
      if (failure != null) {
        throw failure;
      }
      didClearBondViaBms = true;
      return;
    }
    if (uuid == AidexUuids.f001) {
      expect(value, _expectedSecret);
      final injected = onPairWrite;
      if (injected != null) {
        injected();
        return;
      }
      scheduleMicrotask(() {
        _notifications[AidexUuids.f001]!.add(_rawSeed);
      });
      return;
    }

    if (uuid == AidexUuids.specificOps) {
      final opcode = value.first;
      if (opcode == 0x1A) {
        didRequestStartSession = true;
        _reads[AidexUuids.sessionStart] = buildAidexSessionStartPayload(
          DateTime.parse('2026-04-02T04:28:10Z'),
        );
        _reads[AidexUuids.status] = _statusPayload(61);
        scheduleMicrotask(() {
          _notifications[AidexUuids.specificOps]!.add(<int>[0x1C, 0x1A, 0x01]);
        });
        return;
      }
      if (opcode == 0x02) {
        scheduleMicrotask(() {
          _notifications[AidexUuids.specificOps]!.add(
            buildSpecificOpsRequest(0x03, payload: const <int>[0x01]),
          );
        });
        return;
      }
      if (opcode == 0x01) {
        scheduleMicrotask(() {
          _notifications[AidexUuids.specificOps]!.add(<int>[
            0x1C,
            0x01,
            0x01,
            value[1],
          ]);
        });
        return;
      }
    }

    if (uuid == AidexUuids.sessionStart) {
      didWriteSessionStart = true;
      _reads[AidexUuids.sessionStart] = Uint8List.fromList(value);
      return;
    }

    if (uuid != AidexUuids.f002) {
      return;
    }

    final request = decryptVendorResponse(
      Uint8List.fromList(value),
      _sessionKey,
      _serialIv,
    )!;
    final opcode = AidexVendorOpcode.fromCode(request.opcode)!;
    final requestIndex = request.payload.length < 2
        ? null
        : request.payload[0] | (request.payload[1] << 8);
    if (opcode == AidexVendorOpcode.getHistories &&
        !_didInjectInvalidHistoryFrame) {
      _didInjectInvalidHistoryFrame = true;
      scheduleMicrotask(() {
        _notifications[AidexUuids.f002]!.add(<int>[0xAA, 0x55, 0x01]);
      });
    }
    if (opcode == AidexVendorOpcode.getHistories && requestIndex != null) {
      requestedHistoryIndices.add(requestIndex);
    }
    if (opcode == AidexVendorOpcode.getRawHistories && requestIndex != null) {
      requestedRawHistoryIndices.add(requestIndex);
    }
    if (opcode == AidexVendorOpcode.getHistoryRange) {
      requestedHistoryRangeCount += 1;
    }
    if (sendVendorResponse?.call(opcode) == false) {
      return;
    }
    final payload = switch (opcode) {
      AidexVendorOpcode.getHistoryRange =>
        _historyRangePayload == null
            ? bytesFromHex('01010001000300')
            : Uint8List.fromList(_historyRangePayload),
      AidexVendorOpcode.getHistories => _historyPage(request.payload),
      AidexVendorOpcode.getRawHistories => _rawHistoryPage(request.payload),
      AidexVendorOpcode.getDeviceInfo => bytesFromHex('01020304'),
      AidexVendorOpcode.getBroadcastData => Uint8List.fromList(
        broadcastPayload,
      ),
      AidexVendorOpcode.getStartTime => buildAidexDateTimeBody(
        DateTime.parse('2026-04-02T04:28:10Z'),
      ),
      AidexVendorOpcode.getSensorCheck => bytesFromHex('0102aa'),
      AidexVendorOpcode.getAutoUpdateStatus => Uint8List.fromList(
        autoUpdateReply ?? <int>[0x01, _autoUpdateEnabled ? 0x01 : 0x00],
      ),
      AidexVendorOpcode.setAutoUpdateStatus => () {
        didSetAutoUpdate = true;
        _autoUpdateEnabled =
            request.payload.isNotEmpty && request.payload.first == 0x01;
        return Uint8List.fromList(<int>[
          0x01,
          request.payload.isNotEmpty ? request.payload.first : 0x00,
        ]);
      }(),
      AidexVendorOpcode.setDynamicAdvMode => Uint8List.fromList(<int>[0x01]),
      AidexVendorOpcode.getCalibrationRange => bytesFromHex('01010002000200'),
      AidexVendorOpcode.getCalibration => Uint8List.fromList(<int>[
        0x01,
        ...request.payload,
        0x55,
        0x00,
      ]),
      AidexVendorOpcode.calibration => Uint8List.fromList(<int>[0x01]),
      AidexVendorOpcode.getLogRange => bytesFromHex('01010002000200'),
      AidexVendorOpcode.getLogs => Uint8List.fromList(<int>[
        0x01,
        ...request.payload,
        0xAB,
        0xCD,
      ]),
      AidexVendorOpcode.getErrorLogs => bytesFromHex('beef'),
      AidexVendorOpcode.unpair => () {
        didVendorUnpair = true;
        return Uint8List.fromList(<int>[0x01]);
      }(),
      AidexVendorOpcode.reset ||
      AidexVendorOpcode.shelfMode ||
      AidexVendorOpcode.clearStorage ||
      AidexVendorOpcode.setGcBiasTrimming ||
      AidexVendorOpcode.setGcImeasTrimming ||
      AidexVendorOpcode.newSensor => Uint8List.fromList(<int>[0x01]),
    };
    final response = buildVendorCommand(
      opcode,
      _sessionKey,
      _serialIv,
      payload: payload,
    );
    scheduleMicrotask(() {
      _notifications[AidexUuids.f002]!.add(response);
    });
  }

  Uint8List _historyPage(Uint8List payload) {
    if (returnUnusableHistory) {
      return Uint8List.fromList([0x01, ...payload, 0, 0]);
    }
    final index = payload[0] | (payload[1] << 8);
    final records = historyPageRecords[index];
    if (records != null) {
      return Uint8List.fromList([0x01, ...payload, ...records]);
    }
    if (index >= 3) {
      return Uint8List.fromList(<int>[0x01, ...payload, 87, 0x80]);
    }
    return Uint8List.fromList(<int>[
      0x01,
      ...payload,
      84 + index,
      0x80,
      85 + index,
      0x84,
    ]);
  }

  Uint8List _rawHistoryPage(Uint8List payload) {
    final index = payload[0] | (payload[1] << 8);
    if (index >= 3) {
      return Uint8List.fromList(<int>[0x01, ...payload, 103, 0x80]);
    }
    return Uint8List.fromList(<int>[
      0x01,
      ...payload,
      100 + index,
      0x80,
      101 + index,
      0x84,
    ]);
  }

  Uint8List _statusPayload(
    int minute, {
    bool? sessionStopped,
    bool malfunction = false,
  }) {
    final body = <int>[
      minute & 0xFF,
      (minute >> 8) & 0xFF,
      ((sessionStopped ?? minute == 0) ? 0x01 : 0x00) |
          (malfunction ? 0x08 : 0),
      0x02,
      0x00,
    ];
    final crc = crc16CcittFalse(body);
    return Uint8List.fromList(<int>[...body, crc & 0xFF, (crc >> 8) & 0xFF]);
  }
}
