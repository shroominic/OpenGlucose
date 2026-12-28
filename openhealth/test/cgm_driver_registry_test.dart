import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/cgm_driver_registry.dart';
import 'package:openglucose/src/sensor_driver_policy.dart';

void main() {
  group('scan hints', () {
    (_HintTransport, CgmDriverRegistry) fixture() {
      final transport = _HintTransport();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: [
          CgmDriverRegistration(
            driver: _FakeDriver('fixture'),
            scanServiceUuids: const ['181F'],
            discover: (r) =>
                r.deviceName.isEmpty ? null : _sensor('fixture', r.deviceId),
          ),
          CgmDriverRegistration(
            driver: _FakeDriver('other'),
            scanServiceUuids: const ['181F'],
            discover: (r) => r.deviceName == 'conflict'
                ? _sensor('other', r.deviceId)
                : null,
          ),
        ],
      );
      return (transport, registry);
    }

    BleScanResult packet(
      String id, {
      bool? connectable,
      String name = 'near',
    }) => BleScanResult(
      deviceId: id,
      deviceName: name,
      rssi: -45,
      connectable: connectable,
    );

    test(
      'only the latest explicit false is unavailable, even with duplicate filtering',
      () async {
        final (transport, registry) = fixture();
        final results = <DiscoveredSensor>[];
        final sub = registry.scan(allowDuplicates: false).listen(results.add);
        await _pumpEventQueue();
        for (final flag in [null, false, false, true, false, null]) {
          transport.emit(packet('near', connectable: flag));
          await _pumpEventQueue();
          expect(registry.isUnavailable('near'), flag == false);
        }
        expect(results, hasLength(5));
        expect(results.last.toJson(), _sensor('fixture', 'near').toJson());
        transport.emit(packet('near', connectable: false, name: ''));
        await _pumpEventQueue();
        expect(registry.isUnavailable('near'), isTrue);
        await sub.cancel();
        final next = registry.scan().listen((_) {});
        expect(registry.isUnavailable('near'), isFalse);
        await next.cancel();
      },
    );

    test(
      'filters unrelated and conflicting identities without changing session policy',
      () async {
        final (transport, registry) = fixture();
        final sub = registry.scan().listen((_) {});
        await _pumpEventQueue();
        transport
          ..emit(packet('a', connectable: false))
          ..emit(packet('b'))
          ..emit(packet('c', connectable: false))
          ..emit(packet('c', name: 'conflict'))
          ..emit(packet('ignored', name: ''));
        await _pumpEventQueue();
        await sub.cancel();
        final refresh = registry.refreshLocalConnections();
        expect(transport.ids, {'a', 'b'});
        expect(transport.services, ['181F']);
        transport.response.complete({
          'a': BleLocalConnection.paired,
          'b': BleLocalConnection.connected,
          'c': BleLocalConnection.paired,
          'ignored': BleLocalConnection.connected,
        });
        await refresh;
        expect(registry.isUnavailable('a'), isTrue);
        expect(registry.isPairedHere('a'), isTrue);
        expect(registry.isConnectedHere('a'), isFalse);
        expect(registry.isConnectedHere('b'), isTrue);
        expect(registry.isPairedHere('b'), isFalse);
        expect(registry.hasConflictingEvidence('c'), isTrue);
        expect(registry.isPairedHere('c'), isFalse);
        expect(registry.permitsSession('c'), isFalse);
        expect(registry.isConnectedHere('ignored'), isFalse);
        final next = registry.scan().listen((_) {});
        expect(registry.isPairedHere('a'), isFalse);
        expect(registry.isConnectedHere('b'), isFalse);
        await next.cancel();
      },
    );

    test(
      'late answers cannot reidentify the same device in a replacement scan',
      () async {
        final (transport, registry) = fixture();
        await registry.refreshLocalConnections();
        expect(transport.ids, isNull);
        Future<void> scan() async {
          final sub = registry.scan().listen((_) {});
          await _pumpEventQueue();
          transport.emit(packet('near'));
          await _pumpEventQueue();
          await sub.cancel();
        }

        await scan();
        final first = registry.refreshLocalConnections();
        final old = transport.response;
        await scan();
        final next = registry.refreshLocalConnections();
        transport.response.complete({'near': BleLocalConnection.connected});
        await next;
        old.complete({'near': BleLocalConnection.paired});
        await first;
        expect(registry.isConnectedHere('near'), isTrue);
        expect(registry.isPairedHere('near'), isFalse);
        final failed = registry.refreshLocalConnections();
        transport.response.completeError(StateError('private'));
        await failed;
        expect(registry.isConnectedHere('near'), isFalse);
      },
    );

    testWidgets('stalled native lookup expires and discards its late result', (
      tester,
    ) async {
      final (transport, registry) = fixture();
      final sub = registry.scan().listen((_) {});
      await tester.pump();
      transport.emit(packet('near'));
      await tester.pump();
      await sub.cancel();
      final refresh = registry.refreshLocalConnections();
      await tester.pump(const Duration(seconds: 1));
      await refresh;
      transport.response.complete({'near': BleLocalConnection.paired});
      await tester.pump();
      expect(registry.isPairedHere('near'), isFalse);
    });
  });

  test('restores discovery state before starting the shared scan', () async {
    final ready = Completer<void>();
    final transport = _FakeBleTransport();
    var restored = false;
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: [
        CgmDriverRegistration(
          driver: _FakeDriver('restored'),
          scanServiceUuids: const ['FDE3'],
          prepareDiscovery: () async {
            await ready.future;
            restored = true;
          },
          discover: (r) => restored ? _sensor('restored', r.deviceId) : null,
        ),
      ],
    );
    final first = registry.scan().first;
    await _pumpEventQueue();
    expect(transport.scanCalls, 0);
    ready.complete();
    await _pumpEventQueue();
    expect(transport.scanCalls, 1);
    transport.emit(
      const BleScanResult(
        deviceId: 'synthetic',
        deviceName: 'synthetic',
        rssi: -45,
      ),
    );
    expect((await first).driverId, 'restored');
  });

  test(
    'failed restoration does not map stale state or block other drivers',
    () async {
      final transport = _FakeBleTransport();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: [
          CgmDriverRegistration(
            driver: _FakeDriver('unavailable'),
            scanServiceUuids: const ['FDE3'],
            prepareDiscovery: () async => throw StateError('synthetic failure'),
            discover: (r) => _sensor('unavailable', r.deviceId),
          ),
          CgmDriverRegistration(
            driver: _FakeDriver('available'),
            scanServiceUuids: const ['181F'],
            discover: (r) => _sensor('available', r.deviceId),
          ),
        ],
      );
      final first = registry.scan().first;
      await _pumpEventQueue();
      transport.emit(
        const BleScanResult(
          deviceId: 'synthetic',
          deviceName: 'synthetic',
          rssi: -45,
        ),
      );
      expect((await first).driverId, 'available');
    },
  );

  testWidgets('slow restoration cannot hide another vendor or widen its scan', (
    tester,
  ) async {
    final unavailable = Completer<void>();
    final transport = _FakeBleTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: [
        CgmDriverRegistration(
          driver: _FakeDriver('never-ready'),
          scanServiceUuids: const [],
          requiresUnfilteredScan: true,
          prepareDiscovery: () => unavailable.future,
          discover: (r) => _sensor('never-ready', r.deviceId),
        ),
        CgmDriverRegistration(
          driver: _FakeDriver('ready'),
          scanServiceUuids: const ['181F'],
          discover: (r) => _sensor('ready', r.deviceId),
        ),
      ],
    );
    final result = registry.scan(timeout: const Duration(seconds: 6)).first;
    await tester.pump();
    expect(transport.scanCalls, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(transport.scanCalls, 1);
    expect(transport.lastServices, ['181F']);
    unavailable.complete();
    await tester.pump();
    transport.emit(
      const BleScanResult(
        deviceId: 'synthetic',
        deviceName: 'synthetic',
        rssi: -45,
      ),
    );
    await tester.pump();
    expect((await result).driverId, 'ready');
  });

  test('cancel during restoration never starts a physical scan', () async {
    final ready = Completer<void>();
    final transport = _FakeBleTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: [
        CgmDriverRegistration(
          driver: _FakeDriver('restored'),
          scanServiceUuids: const ['FDE3'],
          prepareDiscovery: () => ready.future,
          discover: (_) => null,
        ),
      ],
    );
    final subscription = registry.scan().listen((_) {});
    await _pumpEventQueue();
    final cancellation = subscription.cancel();
    ready.complete();
    await cancellation;
    expect(transport.scanCalls, 0);
  });

  test('uses one physical scan and keeps vendor identities distinct', () async {
    final transport = _FakeBleTransport();
    final alpha = _FakeDriver('alpha');
    final beta = _FakeDriver('beta');
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: alpha,
          scanServiceUuids: const <String>['181F'],
          discover: (result) => result.deviceName == 'alpha'
              ? _sensor('alpha', result.deviceId)
              : null,
        ),
        CgmDriverRegistration(
          driver: beta,
          scanServiceUuids: const <String>['FDE3', '181f'],
          discover: (result) => result.deviceName == 'beta'
              ? _sensor('beta', result.deviceId)
              : null,
        ),
      ],
    );
    final sensors = <DiscoveredSensor>[];
    final subscription = registry
        .scan(allowDuplicates: false)
        .listen(sensors.add);
    await _pumpEventQueue();

    expect(transport.scanCalls, 1);
    expect(transport.lastServices, const <String>['181F', 'FDE3']);

    transport.emit(
      const BleScanResult(
        deviceId: 'same-platform-id',
        deviceName: 'alpha',
        serviceUuids: ['181F'],
        rssi: -45,
      ),
    );
    transport.emit(
      const BleScanResult(
        deviceId: 'same-platform-id',
        deviceName: 'alpha',
        serviceUuids: ['181F'],
        rssi: -45,
      ),
    );
    transport.emit(
      const BleScanResult(
        deviceId: 'same-platform-id',
        deviceName: 'beta',
        serviceUuids: ['FDE3'],
        rssi: -45,
      ),
    );
    await _pumpEventQueue();

    expect(
      sensors.map((sensor) => sensor.driverId),
      orderedEquals(<String>['alpha', 'beta']),
    );
    expect(
      sensors.map((sensor) => sensor.deviceId).toSet(),
      const <String>{'same-platform-id'},
    );

    await subscription.cancel();
  });

  test(
    'uses one unfiltered scan when a protocol can omit its service',
    () async {
      final transport = _FakeBleTransport();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: <CgmDriverRegistration>[
          CgmDriverRegistration(
            driver: _FakeDriver('filtered'),
            scanServiceUuids: const <String>['181F'],
            discover: (result) => _sensor('filtered', result.deviceId),
          ),
          CgmDriverRegistration(
            driver: _FakeDriver('name-only'),
            scanServiceUuids: const <String>['1000'],
            requiresUnfilteredScan: true,
            discover: (result) => result.deviceName == 'name-only'
                ? _sensor('name-only', result.deviceId)
                : null,
          ),
        ],
      );

      final first = registry.scan().first;
      await _pumpEventQueue();

      expect(registry.usesUnfilteredScan, isTrue);
      expect(transport.lastServices, isEmpty);
      transport.emit(
        const BleScanResult(
          deviceId: 'synthetic-device',
          deviceName: 'name-only',
          rssi: -50,
        ),
      );
      expect((await first).driverId, 'name-only');
    },
  );

  test('a broader scan retains each original service filter', () async {
    final transport = _FakeBleTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: [
        for (final name in ['181f', 'fde3'])
          CgmDriverRegistration(
            driver: _FakeDriver(name),
            scanServiceUuids: [name],
            discover: (r) => _sensor(name, r.deviceId),
          ),
      ],
    );
    final sensors = <DiscoveredSensor>[];
    final subscription = registry.scan().listen(sensors.add);
    await _pumpEventQueue();
    for (final services in [
      <String>[],
      ['1234'],
      ['0000181F-0000-1000-8000-00805F9B34FB'],
      ['FDE3'],
    ]) {
      transport.emit(
        BleScanResult(
          deviceId: 'synthetic',
          deviceName: 'synthetic',
          serviceUuids: services,
          rssi: -45,
        ),
      );
    }
    await _pumpEventQueue();
    expect(sensors.map((s) => s.driverId), ['181f', 'fde3']);
    await subscription.cancel();
  });

  test('drops an advertisement claimed by more than one driver', () async {
    final transport = _FakeBleTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: _FakeDriver('alpha'),
          scanServiceUuids: const <String>['181F'],
          discover: (result) => _sensor('alpha', result.deviceId),
        ),
        CgmDriverRegistration(
          driver: _FakeDriver('beta'),
          scanServiceUuids: const <String>['FDE3'],
          discover: (result) => _sensor('beta', result.deviceId),
        ),
      ],
    );
    final sensors = <DiscoveredSensor>[];
    final subscription = registry.scan().listen(sensors.add);
    await _pumpEventQueue();

    transport.emit(
      const BleScanResult(
        deviceId: 'ambiguous-device',
        deviceName: 'ambiguous',
        serviceUuids: ['181F', 'FDE3'],
        rssi: -45,
      ),
    );
    await _pumpEventQueue();

    expect(sensors, isEmpty);
    await subscription.cancel();
  });

  test('isolates a malformed vendor matcher', () async {
    final transport = _FakeBleTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: _FakeDriver('broken'),
          scanServiceUuids: const <String>['181F'],
          discover: (_) => throw const FormatException('synthetic malformed'),
        ),
        CgmDriverRegistration(
          driver: _FakeDriver('healthy'),
          scanServiceUuids: const <String>['FDE3'],
          discover: (result) => _sensor('healthy', result.deviceId),
        ),
      ],
    );
    final first = registry.scan().first;
    await _pumpEventQueue();
    transport.emit(
      const BleScanResult(
        deviceId: 'synthetic-device',
        deviceName: 'synthetic',
        serviceUuids: ['181F', 'FDE3'],
        rssi: -50,
      ),
    );

    expect((await first).driverId, 'healthy');
  });

  test('stops the shared scan before dispatching connect', () async {
    final transport = _FakeBleTransport();
    late final _FakeDriver driver;
    driver = _FakeDriver(
      'libre2',
      beforeConnect: () {
        expect(transport.scanCancelCount, 1);
      },
    );
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: driver,
          scanServiceUuids: const <String>['FDE3'],
          discover: (result) => _sensor('libre2', result.deviceId),
        ),
      ],
    );
    final subscription = registry.scan().listen((_) {});
    await _pumpEventQueue();

    final sensor = _sensor('libre2', 'synthetic-device');
    final session = await registry.connect(sensor);

    expect(session.sensor, same(sensor));
    expect(driver.connectCalls, 1);
    await subscription.cancel();
  });

  test(
    'a failed scan cancellation blocks connecting until a successful rescan',
    () async {
      final transport = _FakeBleTransport()
        ..cancelError = StateError('synthetic cancel failure');
      final driver = _FakeDriver('libre2');
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: <CgmDriverRegistration>[
          CgmDriverRegistration(
            driver: driver,
            scanServiceUuids: const <String>['FDE3'],
            discover: (result) => _sensor('libre2', result.deviceId),
          ),
        ],
      );
      final subscription = registry.scan().listen((_) {});
      await _pumpEventQueue();
      final sensor = _sensor('libre2', 'synthetic-device');

      await expectLater(registry.connect(sensor), throwsStateError);
      expect(transport.scanCancelCount, 1);
      expect(driver.connectCalls, 0);

      await expectLater(registry.connect(sensor), throwsStateError);
      expect(transport.scanCancelCount, 1);
      expect(driver.connectCalls, 0);

      await subscription.cancel();
      final retry = registry.scan().listen((_) {});
      await _pumpEventQueue();
      expect(transport.scanCalls, 2);
      await registry.connect(sensor);
      expect(transport.scanCancelCount, 2);
      expect(driver.connectCalls, 1);
      await retry.cancel();
    },
  );

  test(
    'source and cancellation failures do not escape the scan zone',
    () async {
      final uncaught = <Object>[];

      await runZonedGuarded<Future<void>>(
        () async {
          final transport = _FakeBleTransport()
            ..cancelError = StateError('synthetic cancel failure');
          final driver = _FakeDriver('libre2');
          final registry = CgmDriverRegistry(
            transport: transport,
            registrations: <CgmDriverRegistration>[
              CgmDriverRegistration(
                driver: driver,
                scanServiceUuids: const <String>['FDE3'],
                discover: (result) => _sensor('libre2', result.deviceId),
              ),
            ],
          );
          final iterator = StreamIterator<DiscoveredSensor>(registry.scan());
          final next = iterator.moveNext();
          await _pumpEventQueue();
          final sourceFailure = BleFailure(
            kind: BleFailureKind.unexpected,
            operation: BleOperation.scan,
            diagnosticCode: 'test.scan.source-failure',
          );

          transport.emitError(sourceFailure);

          await expectLater(next, throwsA(same(sourceFailure)));
          await _pumpEventQueue();
          await expectLater(
            registry.connect(_sensor('libre2', 'synthetic-device')),
            throwsStateError,
          );
          expect(driver.connectCalls, 0);
        },
        (error, _) => uncaught.add(error),
      );

      expect(uncaught, isEmpty);
    },
  );

  test(
    'a scan completes at its timeout when the transport never closes',
    () async {
      final transport = _FakeBleTransport();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: <CgmDriverRegistration>[
          CgmDriverRegistration(
            driver: _FakeDriver('alpha'),
            scanServiceUuids: const <String>['181F'],
            discover: (result) => _sensor('alpha', result.deviceId),
          ),
        ],
      );

      final sensors = <DiscoveredSensor>[];
      final finished = Completer<void>();
      final subscription = registry
          .scan(timeout: const Duration(milliseconds: 80))
          .listen(
            sensors.add,
            onDone: () {
              if (!finished.isCompleted) finished.complete();
            },
          );
      await _pumpEventQueue();
      expect(transport.scanCalls, 1);
      transport.emit(
        const BleScanResult(
          deviceId: 'synthetic',
          deviceName: 'synthetic',
          rssi: -45,
        ),
      );
      await _pumpEventQueue();
      expect(sensors, hasLength(1));

      await finished.future.timeout(const Duration(seconds: 2));
      expect(transport.scanCancelCount, 1);
      await subscription.cancel();

      final second = registry
          .scan(timeout: const Duration(milliseconds: 80))
          .listen((_) {});
      await _pumpEventQueue();
      expect(transport.scanCalls, 2);
      await second.cancel();
    },
  );

  test(
    'a deadline reached during discovery setup still ends the scan',
    () async {
      final transport = _FakeBleTransport();
      final slowPreparation = Completer<void>();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: <CgmDriverRegistration>[
          CgmDriverRegistration(
            driver: _FakeDriver('slow'),
            scanServiceUuids: const <String>['181F'],
            prepareDiscovery: () => slowPreparation.future,
            discover: (result) => _sensor('slow', result.deviceId),
          ),
        ],
      );

      final sensors = <DiscoveredSensor>[];
      final completed = Completer<void>();
      registry
          .scan(timeout: const Duration(milliseconds: 60))
          .listen(
            sensors.add,
            onDone: () {
              if (!completed.isCompleted) completed.complete();
            },
          );
      await _pumpEventQueue();
      expect(transport.scanCalls, 0);

      await completed.future.timeout(const Duration(seconds: 2));
      expect(sensors, isEmpty);
      expect(transport.scanCalls, 0);

      // The abandoned preparation must not resurrect a scan later.
      slowPreparation.complete();
      await _pumpEventQueue();
      expect(transport.scanCalls, 0);
    },
  );

  test('a transport that never confirms cancellation stays bounded', () async {
    final transport = _WedgedCancelTransport();
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: _FakeDriver('alpha'),
          scanServiceUuids: const <String>['181F'],
          discover: (result) => _sensor('alpha', result.deviceId),
        ),
      ],
    );

    final finished = Completer<void>();
    registry
        .scan(timeout: const Duration(milliseconds: 60))
        .listen((_) {}, onDone: finished.complete);
    await _pumpEventQueue();
    expect(transport.scanCalls, 1);

    // The configured deadline must not wait on an unconfirmable cancellation.
    await finished.future.timeout(const Duration(seconds: 2));
    expect(transport.cancelCalls, 1);
    expect(transport.scanCalls, 1);

    // A retry in the same session must reach the transport again. The
    // unconfirmed cancellation bounds this scan; it must not disable scanning
    // until the app restarts.
    final finishedAgain = Completer<void>();
    registry
        .scan(timeout: const Duration(milliseconds: 60))
        .listen((_) {}, onDone: finishedAgain.complete);
    await finishedAgain.future.timeout(const Duration(seconds: 6));
    expect(transport.scanCalls, 2);
  });

  test('a pending stop times out without opening a connection', () async {
    final transport = _WedgedCancelTransport();
    final driver = _FakeDriver('known');
    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: [
        CgmDriverRegistration(
          driver: driver,
          scanServiceUuids: const ['181F'],
          discover: (_) => null,
        ),
      ],
    );
    final scan = registry.scan().listen((_) {});
    await _pumpEventQueue();
    await expectLater(
      registry.connect(_sensor('known', 'synthetic')),
      throwsA(
        isA<BleFailure>()
            .having((f) => f.kind, 'kind', BleFailureKind.operationTimedOut)
            .having((f) => f.operation, 'operation', BleOperation.scan),
      ),
    );
    expect(transport.cancelCalls, 1);
    expect(driver.connectCalls, 0);
    await scan.cancel();
  });

  test('a mismatched session or initial snapshot is disconnected', () async {
    final expected = _sensor('known', 'synthetic');
    final wrongDriver = _sensor('other', 'synthetic');
    final wrongDevice = _sensor('known', 'other');
    final wrongStorage = DiscoveredSensor.fromJson({
      ...expected.toJson(),
      'storageKey': 'other',
    });
    for (final mismatch in [wrongDriver, wrongDevice, wrongStorage]) {
      for (final session in [
        _FakeSession(mismatch),
        _FakeSession(expected, snapshotSensor: mismatch),
      ]) {
        final registry = CgmDriverRegistry(
          transport: _FakeBleTransport(),
          registrations: [
            CgmDriverRegistration(
              driver: _FakeDriver('known', session: session),
              scanServiceUuids: const ['181F'],
              discover: (_) => null,
            ),
          ],
        );
        await expectLater(registry.connect(expected), throwsStateError);
        expect(session.disconnects, 1);
      }
    }
  });

  test(
    'a mapper cannot substitute a driver, device or empty identity',
    () async {
      final transport = _FakeBleTransport();
      final registry = CgmDriverRegistry(
        transport: transport,
        registrations: [
          CgmDriverRegistration(
            driver: _FakeDriver('known'),
            scanServiceUuids: const ['181F'],
            discover: (r) => switch (r.deviceName) {
              'spoof-driver' => _sensor('other', r.deviceId),
              'spoof-device' => _sensor('known', 'other'),
              'missing-key' => DiscoveredSensor.fromJson({
                ..._sensor('known', r.deviceId).toJson(),
                'storageKey': ' ',
              }),
              _ => _sensor('known', r.deviceId),
            },
          ),
        ],
      );
      final sensors = <DiscoveredSensor>[];
      final subscription = registry.scan().listen(sensors.add);
      await _pumpEventQueue();
      for (final kind in [
        'spoof-driver',
        'spoof-device',
        'missing-key',
        'ok',
      ]) {
        transport.emit(
          BleScanResult(
            deviceId: 'synthetic',
            deviceName: kind,
            rssi: -45,
          ),
        );
      }
      await _pumpEventQueue();
      expect(sensors.single.driverId, 'known');
      expect(sensors.single.deviceId, 'synthetic');
      await subscription.cancel();
    },
  );

  test('rejects duplicate and unknown driver IDs', () async {
    final transport = _FakeBleTransport();
    final duplicate = _FakeDriver('duplicate');

    expect(
      () => CgmDriverRegistry(
        transport: transport,
        registrations: <CgmDriverRegistration>[
          CgmDriverRegistration(
            driver: duplicate,
            scanServiceUuids: const <String>['181F'],
            discover: (_) => null,
          ),
          CgmDriverRegistration(
            driver: duplicate,
            scanServiceUuids: const <String>['FDE3'],
            discover: (_) => null,
          ),
        ],
      ),
      throwsArgumentError,
    );

    final registry = CgmDriverRegistry(
      transport: transport,
      registrations: <CgmDriverRegistration>[
        CgmDriverRegistration(
          driver: _FakeDriver('known'),
          scanServiceUuids: const <String>['181F'],
          discover: (_) => null,
        ),
      ],
    );
    expect(registry.containsDriver('known'), isTrue);
    expect(registry.containsDriver('unknown'), isFalse);
    expect(registry.policyFor('known'), same(const SensorDriverPolicy()));
    expect(registry.policyFor('unknown'), isNull);
    expect(registry.policyFor('known')!.automaticReconnect, isFalse);
    expect(registry.policyFor('known')!.allowActivation, isFalse);
    expect(
      registry.policyFor('known')!.historyResume,
      HistoryResume.driverManaged,
    );
    await expectLater(
      registry.connect(_sensor('known', ' ')),
      throwsArgumentError,
    );
    await expectLater(
      registry.connect(_sensor('unknown', 'synthetic-device')),
      throwsArgumentError,
    );
  });
}

DiscoveredSensor _sensor(String driverId, String deviceId) => DiscoveredSensor(
  driverId: driverId,
  deviceId: deviceId,
  displayName: 'Synthetic sensor',
  storageKey: '$driverId:synthetic',
  rssi: -45,
  capabilities: const CgmCapabilities(supportsDirectBle: true),
);

Future<void> _pumpEventQueue() => Future<void>.delayed(Duration.zero);

/// A transport whose scan cancellation never reports completion.
final class _WedgedCancelTransport implements BleTransport {
  int scanCalls = 0;
  int cancelCalls = 0;

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    scanCalls += 1;
    return StreamController<BleScanResult>(
      onCancel: () {
        cancelCalls += 1;
        return Completer<void>().future;
      },
    ).stream;
  }

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) => throw UnimplementedError();
}

final class _FakeBleTransport implements BleTransport {
  late StreamController<BleScanResult> _scanController;
  int scanCalls = 0;
  int scanCancelCount = 0;
  List<String>? lastServices;
  Error? cancelError;

  void emit(BleScanResult result) => _scanController.add(result);

  void emitError(Object error) => _scanController.addError(error);

  @override
  Stream<BleScanResult> scan({
    Duration? timeout,
    bool allowDuplicates = true,
    List<String>? withServices,
  }) {
    scanCalls += 1;
    lastServices = withServices;
    late final StreamController<BleScanResult> controller;
    controller = StreamController<BleScanResult>(
      onCancel: () {
        scanCancelCount += 1;
        final error = cancelError;
        cancelError = null;
        if (error != null) {
          throw error;
        }
      },
    );
    _scanController = controller;
    return controller.stream;
  }

  @override
  Future<BleConnection> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) => throw UnimplementedError();
}

final class _HintTransport extends _FakeBleTransport
    implements BleLocalConnectionLookup {
  Set<String>? ids;
  List<String>? services;
  late Completer<Map<String, BleLocalConnection>> response;

  @override
  Future<Map<String, BleLocalConnection>> localConnections({
    required Set<String> deviceIds,
    required List<String> withServices,
  }) {
    ids = deviceIds;
    services = withServices;
    response = Completer();
    return response.future;
  }
}

final class _FakeDriver implements CgmDriver {
  _FakeDriver(this.driverId, {this.beforeConnect, this.session});

  @override
  final String driverId;
  final void Function()? beforeConnect;
  final _FakeSession? session;
  int connectCalls = 0;

  @override
  Stream<DiscoveredSensor> scan({
    Duration? timeout,
    bool allowDuplicates = true,
  }) => throw StateError('The registry must own the physical scan.');

  @override
  Future<CgmSession> connect(DiscoveredSensor sensor) async {
    beforeConnect?.call();
    connectCalls += 1;
    return session ?? _FakeSession(sensor);
  }
}

final class _FakeSession implements CgmSession {
  _FakeSession(this.sensor, {DiscoveredSensor? snapshotSensor})
    : currentSnapshot = CgmSessionSnapshot(
        stage: CgmSyncStage.ready,
        statusText: 'Ready',
        sensor: snapshotSensor ?? sensor,
        capabilities: sensor.capabilities,
      );

  @override
  final DiscoveredSensor sensor;

  @override
  final CgmSessionSnapshot currentSnapshot;

  @override
  Stream<CgmLogEntry> get logs => const Stream<CgmLogEntry>.empty();

  @override
  Stream<CgmSessionSnapshot> get snapshots =>
      const Stream<CgmSessionSnapshot>.empty();

  @override
  CgmUnsafeAdmin? get unsafeAdmin => null;

  int disconnects = 0;

  @override
  Future<void> disconnect() async {
    disconnects++;
  }

  @override
  Future<List<CgmCalibrationEntry>> fetchCalibrations() async =>
      const <CgmCalibrationEntry>[];

  @override
  Future<void> refresh() async {}

  @override
  Future<List<CgmDiagnosticItem>> refreshDiagnostics() async =>
      const <CgmDiagnosticItem>[];

  @override
  Future<void> refreshLiveData() async {}

  @override
  Future<void> submitCalibration({
    required int glucoseMgdl,
    int? sensorMinute,
    DateTime? recordedAt,
  }) async {}

  @override
  Future<void> syncHistory({
    bool includeRawHistory = false,
    int? requestedStartOffset,
  }) async {}
}
