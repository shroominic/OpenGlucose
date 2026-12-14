import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_ble_flutter/src/macos_peripheral_lookup.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Scanner scanner;
  setUp(() => scanner = _Scanner());
  tearDown(() => scanner.observations.close());
  final absent = isA<BleFailure>()
      .having((f) => f.kind, 'kind', BleFailureKind.deviceDisconnected)
      .having((f) => f.allowsAutomaticRetry, 'retryable', isTrue);

  test(
    'a known peripheral connects directly without accessing the scanner',
    () async {
      scanner.cached = true;
      await scanner.connect();
      expect(scanner.events, ['connect']);
    },
  );

  test(
    'only a fresh advertisement with the saved ID can trigger a retry',
    () async {
      final attempt = scanner.connect();
      await scanner.started.future;
      expect(scanner.observations.hasListener, isTrue);
      scanner.observations.add('another-fixture');
      await Future<void>.delayed(Duration.zero);
      expect(scanner.events, ['connect', 'start:saved-fixture']);
      scanner.cached = true;
      scanner.observations.add(_Scanner.savedId);
      await attempt;
      expect(scanner.events, [
        'connect',
        'start:saved-fixture',
        'stop',
        'connect',
      ]);
      expect(scanner.observations.hasListener, isFalse);
    },
  );

  test(
    'repeated absence queries native connect only once until the sensor returns',
    () async {
      await expectLater(
        scanner.connect(timeout: Duration.zero),
        throwsA(absent),
      );
      expect(scanner.events, ['connect', 'start:saved-fixture', 'stop']);
      expect(scanner.observations.hasListener, isFalse);
      for (var retry = 0; retry < 3; retry++) {
        await expectLater(
          scanner.connect(timeout: Duration.zero),
          throwsA(absent),
        );
      }
      expect(scanner.events.where((event) => event == 'connect'), hasLength(1));
      scanner.started = Completer<void>();
      final attempt = scanner.connect();
      await scanner.started.future;
      scanner.cached = true;
      scanner.observations.add(_Scanner.savedId);
      await attempt;
      expect(scanner.events.where((event) => event == 'connect'), hasLength(2));
      expect(scanner.events.where((event) => event == 'stop'), hasLength(5));
      await scanner.connect();
      expect(scanner.events.last, 'connect');
    },
  );

  test(
    'a second native lookup miss is surfaced after exactly one retry',
    () async {
      final attempt = scanner.connect();
      await scanner.started.future;
      scanner.observations.add(_Scanner.savedId);
      await expectLater(
        attempt,
        throwsA(
          absent.having(
            (f) => f.diagnosticCode,
            'safe support code',
            'macos.connect.peripheral-absent',
          ),
        ),
      );
      expect(scanner.events, [
        'connect',
        'start:saved-fixture',
        'stop',
        'connect',
      ]);
    },
  );

  test('a match cannot bypass a hung lookup startup', () async {
    scanner.startBarrier = Completer<void>().future;
    final result = expectLater(
      scanner.connect(timeout: Duration.zero),
      throwsA(absent),
    );
    await scanner.started.future;
    scanner.observations.add(_Scanner.savedId);
    await result.timeout(const Duration(seconds: 2));
    expect(scanner.events, ['connect', 'start:saved-fixture', 'stop']);
    expect(scanner.observations.hasListener, isFalse);
    expect(scanner.lookup.beginDiscovery(Object()), isNull);
  });

  test('a hung stop releases the lookup without connecting', () async {
    scanner.stopBarrier = Completer<void>().future;
    final result = expectLater(
      scanner.connect(),
      throwsA(
        isA<BleFailure>()
            .having((f) => f.operation, 'operation', BleOperation.scan)
            .having((f) => f.kind, 'kind', BleFailureKind.operationTimedOut)
            .having((f) => f.allowsAutomaticRetry, 'retryable', isTrue),
      ),
    );
    await scanner.started.future;
    scanner.observations.add(_Scanner.savedId);
    await result.timeout(const Duration(seconds: 2));
    expect(scanner.events, ['connect', 'start:saved-fixture', 'stop']);
    expect(scanner.observations.hasListener, isFalse);
    expect(scanner.lookup.beginDiscovery(Object()), isNull);
  });

  test(
    'manual discovery of the saved ID permits a direct connection',
    () async {
      final owner = Object();
      scanner.lookup.beginDiscovery(owner);
      await expectLater(scanner.connect(), throwsA(absent));
      scanner.lookup.observedAdvertisement('different-fixture');
      await expectLater(scanner.connect(), throwsA(absent));
      expect(scanner.events, ['connect']);
      scanner.lookup.observedAdvertisement(_Scanner.savedId);
      scanner.cached = true;
      await scanner.connect();
      expect(scanner.events, ['connect', 'connect']);
      expect(scanner.lookup.ownsDiscovery(owner), isTrue);
      scanner.lookup.endDiscovery(owner);
    },
  );

  test(
    'permissions and invalid saved identifiers do not start a scan',
    () async {
      for (final message in ['unauthorized', 'invalid remoteId']) {
        final error = PlatformException(code: 'connect', message: message);
        scanner.connectError = error;
        await expectLater(scanner.connect(), throwsA(same(error)));
      }
      expect(scanner.events, ['connect', 'connect']);
    },
  );

  test('a reported scan error releases the scanner and the listener', () async {
    final attempt = scanner.connect();
    await scanner.started.future;
    final denied = PlatformException(
      code: 'startScan',
      message: 'unauthorized',
    );
    scanner.observations.addError(denied);
    await expectLater(attempt, throwsA(same(denied)));
    expect(scanner.events, ['connect', 'start:saved-fixture', 'stop']);
    expect(scanner.observations.hasListener, isFalse);
    expect(scanner.lookup.beginDiscovery(Object()), isNull);
  });

  test(
    'an active plugin scan and a pending app scan both retain ownership',
    () async {
      scanner.otherScanActive = true;
      await expectLater(scanner.connect(), throwsA(absent));
      scanner.otherScanActive = false;
      final earlier = Object();
      final current = Object();
      expect(scanner.lookup.beginDiscovery(earlier), isNull);
      expect(scanner.lookup.beginDiscovery(current), isNull);
      scanner.lookup.endDiscovery(earlier);
      expect(scanner.lookup.ownsDiscovery(current), isTrue);
      await expectLater(scanner.connect(), throwsA(absent));
      expect(scanner.events, ['connect']);
      scanner.lookup.endDiscovery(current);
      await expectLater(
        scanner.connect(timeout: Duration.zero),
        throwsA(absent),
      );
      expect(scanner.events.last, 'stop');
    },
  );

  test(
    'overlapping requests cannot restart or stop the lookup scanner',
    () async {
      final stopped = Completer<void>();
      scanner.stopBarrier = stopped.future;
      final first = scanner.connect();
      await scanner.started.future;
      await expectLater(scanner.connect(), throwsA(absent));
      final discovery = Object();
      final waitForStop = scanner.lookup.beginDiscovery(discovery);
      expect(waitForStop, isNotNull);
      var released = false;
      unawaited(waitForStop!.then((_) => released = true));
      scanner.cached = true;
      scanner.observations.add(_Scanner.savedId);
      await Future<void>.delayed(Duration.zero);
      expect(scanner.events, ['connect', 'start:saved-fixture', 'stop']);
      expect(released, isFalse);
      stopped.complete();
      await first;
      expect(released, isTrue);
      expect(scanner.lookup.ownsDiscovery(discovery), isTrue);
      scanner.lookup.endDiscovery(discovery);
      expect(scanner.events.last, 'connect');
    },
  );
}

class _Scanner {
  static const savedId = 'saved-fixture';
  final lookup = MacosPeripheralLookup();
  final observations = StreamController<String>.broadcast(sync: true);
  final events = <String>[];
  final nativeMiss = PlatformException(
    code: 'connect',
    message: 'Peripheral not found',
    details: savedId,
  );
  var started = Completer<void>();
  Future<void>? startBarrier;
  Future<void>? stopBarrier;
  bool cached = false;
  bool otherScanActive = false;
  Object? connectError;

  Future<void> connect({Duration timeout = const Duration(seconds: 10)}) =>
      lookup.connect(
        deviceId: savedId,
        timeout: timeout,
        directConnect: () async {
          events.add('connect');
          if (!cached) throw connectError ?? nativeMiss;
        },
        isScanning: () => otherScanActive,
        advertisements: () => observations.stream,
        startScan: (id) async {
          events.add('start:$id');
          if (!started.isCompleted) started.complete();
          await startBarrier;
        },
        stopScan: () async {
          events.add('stop');
          await stopBarrier;
        },
      );
}
