import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_ble_flutter/cgm_ble_flutter.dart';
import 'package:cgm_ble_flutter/src/scan_cleanup.dart';
import 'package:cgm_ble_flutter/src/scan_hints.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import 'package:flutter_blue_plus_darwin/flutter_blue_plus_darwin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'a change in advertised connectability survives duplicate filtering',
    () async {
      for (final services in [
        const <String>[],
        const ['181F'],
      ]) {
        final packets = await _scanPackets(
          [
            {},
            {'connectable': 1},
            {'connectable': 1},
            {},
          ],
          withServices: services,
          allowDuplicates: false,
        );
        expect(packets, hasLength(3));
        expect(packets[1].connectable, isTrue);
        expect(packets.last.connectable, packets.first.connectable);
      }
      expect(advertisedConnectability(false, android: true), isFalse);
      expect(advertisedConnectability(false, android: false), isNull);
    },
  );

  test(
    'system hints return exact scan IDs and keep bonds distinct from links',
    () async {
      final calls = <String>[];
      final devices = [
        'near',
        'NEAR',
        'unrelated',
      ].map(fbp.BluetoothDevice.fromId).toList();
      Future<Map<String, BleLocalConnection>> lookup(
        String platform, {
        List<String> services = const ['181F'],
        Set<String> ids = const {'near', 'absent'},
      }) => lookupScanHints(
        platform: platform,
        deviceIds: ids,
        withServices: services,
        bonded: () async {
          calls.add('bonds');
          return devices;
        },
        connected: (filters) async {
          calls.add(filters.single.str);
          return devices;
        },
      );

      expect(await lookup('android'), {'near': BleLocalConnection.paired});
      for (final platform in ['ios', 'macos']) {
        expect(await lookup(platform), {'near': BleLocalConnection.connected});
        expect(await lookup(platform, services: const []), isEmpty);
      }
      expect(await lookup('linux'), isEmpty);
      expect(await lookup('android', ids: const {}), isEmpty);
      expect(calls, ['bonds', '181f', '181f']);
    },
  );

  test('lookup failure exposes no device or platform information', () async {
    for (final platform in ['android', 'ios']) {
      final hints = await lookupScanHints(
        platform: platform,
        deviceIds: const {'near'},
        withServices: const ['181F'],
        bonded: () => throw StateError('private'),
        connected: (_) async => throw StateError('private'),
      );
      expect(hints, isEmpty);
    }
  });

  test(
    'broad scans preserve exact advertised names without cache fallback',
    () async {
      for (final filter in <List<String>?>[null, const []]) {
        final results = await _scanPackets([
          {'platform_name': 'Cached name'},
          {'adv_name': '  Exact name  '},
          {'adv_name': '   '},
          {},
        ], withServices: filter);
        expect(results.map((result) => result.deviceName), [
          '',
          '  Exact name  ',
          '   ',
          '',
        ]);
      }
    },
  );

  test(
    'unfiltered scans retain service evidence when the local name is missing',
    () async {
      final results = await _scanPackets([
        {
          'platform_name': 'Cached name',
          'service_uuids': ['181f'],
          'service_data': {
            '181f': Uint8List.fromList([1, 2]),
          },
          'manufacturer_data': {
            89: Uint8List.fromList([3, 4]),
          },
        },
      ], withServices: const []);
      final result = results.single;
      expect(result.deviceName, isEmpty);
      expect(result.serviceUuids, ['181F']);
      expect(result.serviceData, {
        '181F': [1, 2],
      });
      expect(result.manufacturerData.single.companyId, 89);
      expect(result.manufacturerData.single.bytes, [3, 4]);
    },
  );

  test(
    'duplicate suppression keeps newly advertised name and service evidence',
    () async {
      final results = await _scanPackets(
        [
          {'platform_name': 'Cached name'},
          {'adv_name': 'Name'},
          {'adv_name': 'Name'},
          {
            'adv_name': 'Name',
            'service_data': {'abcd': Uint8List(0)},
          },
        ],
        withServices: const [],
        allowDuplicates: false,
      );
      expect(results.map((result) => result.deviceName), ['', 'Name', 'Name']);
      expect(results.last.serviceData.keys, ['ABCD']);
    },
  );

  test(
    'service-filtered scans keep the existing name preference and fallback',
    () async {
      final results = await _scanPackets(
        [
          {'platform_name': '  Platform name  ', 'adv_name': '  Local name  '},
          {'adv_name': '   '},
          {},
        ],
        withServices: const ['181F'],
      );
      expect(results.map((result) => result.deviceName), [
        'Local name',
        'Platform name',
        'Platform name',
      ]);
    },
  );

  testWidgets('stuck listeners cannot postpone the stop or block cleanup', (
    tester,
  ) async {
    final calls = <String>[];
    Future<void> hang(String name) {
      calls.add(name);
      return Completer<void>().future;
    }

    final result = expectLater(
      releaseScanResources(
        stop: () => hang('stop'),
        cancelResults: () => hang('results'),
        cancelScanning: () => hang('scanning'),
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(calls, ['stop', 'results', 'scanning']);
    await tester.pump(const Duration(seconds: 1));
    await result;
  });

  test(
    'the caller deadline survives a blocked native start and stop',
    () async {
      final radio = _Radio()..holdStart = Completer<void>();
      final transport = FlutterBluePlusTransport();
      var completed = false;
      const window = Duration(milliseconds: 500);
      const limit = Duration(seconds: 3);
      final results = transport.scan(timeout: window).toList().then((values) {
        completed = true;
        return values;
      });
      await radio.started.future.timeout(limit);
      expect(radio.events, ['start']);
      expect(completed, isFalse);
      expect(await results.timeout(limit), isEmpty);
      expect(completed, isTrue);

      // A late platform response can only finish the old stop. It cannot
      // publish an advertisement or stop the replacement scan.
      radio.holdStop = Completer<void>();
      radio.holdStart!.complete();
      await radio.stopped.future.timeout(limit);
      expect(radio.events, ['start', 'stop']);
      radio.started = Completer<void>();
      final subscription = transport.scan().listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(radio.events, ['start', 'stop']);
      radio.holdStop!.complete();
      await radio.started.future.timeout(limit);
      expect(radio.events, ['start', 'stop', 'start']);

      radio.holdStop = Completer<void>();
      await subscription.cancel().timeout(limit);
      expect(radio.events, ['start', 'stop', 'start', 'stop']);
      const retry = FlutterBluePlusTransport(
        operationTimeout: Duration(milliseconds: 50),
      );
      await expectLater(
        retry.connect('00000000-0000-0000-0000-0000000000AB').timeout(limit),
        throwsA(
          isA<BleFailure>()
              .having((f) => f.kind, 'kind', BleFailureKind.operationTimedOut)
              .having((f) => f.allowsAutomaticRetry, 'retryable', isTrue),
        ),
      );
      radio.holdStop!.complete();
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    'failed native stop is classified and the next scan can retry',
    () async {
      final radio = _Radio()..denyStop = true;
      const transport = FlutterBluePlusTransport();
      final subscription = transport.scan().listen((_) {});
      await radio.started.future.timeout(const Duration(seconds: 3));
      await expectLater(
        subscription.cancel(),
        throwsA(
          isA<BleFailure>()
              .having((f) => f.operation, 'operation', BleOperation.scan)
              .having((f) => f.kind, 'kind', BleFailureKind.permissionRequired)
              .having(
                (f) => f.toString(),
                'redaction',
                isNot(contains('fixture')),
              ),
        ),
      );
      radio.denyStop = false;
      radio.started = Completer<void>();
      final retry = transport.scan().listen((_) {});
      await radio.started.future.timeout(const Duration(seconds: 3));
      await retry.cancel();
      expect(radio.events, ['start', 'stop', 'start', 'stop']);
    },
  );

  test('overlapping discoveries finish independently without replay', () async {
    final radio = _Radio();
    final first = FlutterBluePlusTransport()
        .scan(timeout: const Duration(milliseconds: 500))
        .toList();
    await radio.started.future.timeout(const Duration(seconds: 2));
    await radio.advertise();
    await Future<void>.delayed(Duration.zero);
    final second = <BleScanResult>[];
    final done = Completer<void>();
    radio.started = Completer<void>();
    FlutterBluePlusTransport()
        .scan(timeout: const Duration(milliseconds: 1500))
        .listen(second.add, onDone: done.complete);
    await radio.started.future.timeout(const Duration(seconds: 2));
    expect(await first, hasLength(1));
    expect(radio.events, ['start', 'stop', 'start']);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(done.isCompleted, isFalse);
    expect(second, isEmpty);
    await radio.advertise();
    await done.future.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);
    expect(second, hasLength(1));
    expect(radio.events, ['start', 'stop', 'start', 'stop']);
  });
}

Future<List<BleScanResult>> _scanPackets(
  List<Map<String, Object>> packets, {
  required List<String>? withServices,
  bool allowDuplicates = true,
}) async {
  final radio = _Radio();
  final results = <BleScanResult>[];
  final subscription = const FlutterBluePlusTransport()
      .scan(withServices: withServices, allowDuplicates: allowDuplicates)
      .listen(results.add);
  try {
    await radio.started.future.timeout(const Duration(seconds: 3));
    for (final fields in packets) {
      await radio.advertise(fields);
      await Future<void>.delayed(Duration.zero);
    }
    return results;
  } finally {
    await subscription.cancel();
  }
}

/// Exercises FlutterBluePlus' real scanner, timers and mutex on an in-memory
/// channel. No platform radio, pairing or user data is used.
class _Radio {
  _Radio() {
    FlutterBluePlusDarwin.registerWith();
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      switch (call.method) {
        case 'setOptions':
          return true;
        case 'flutterRestart':
          return 0;
        case 'getAdapterState':
          return {'adapter_state': 4};
        case 'startScan':
          events.add('start');
          started.complete();
          await holdStart?.future;
          return true;
        case 'stopScan':
          events.add('stop');
          if (!stopped.isCompleted) stopped.complete();
          if (denyStop) {
            throw PlatformException(
              code: 'stopScan',
              message: 'fixture permission denied',
            );
          }
          await holdStop?.future;
          return true;
        default:
          throw UnsupportedError(call.method);
      }
    });
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
  }

  static const _channel = MethodChannel('flutter_blue_plus/methods');
  final _messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final events = <String>[];
  var started = Completer<void>();
  final stopped = Completer<void>();
  bool denyStop = false;
  Completer<void>? holdStart;
  Completer<void>? holdStop;

  Future<void> advertise([Map<String, Object> fields = const {}]) async {
    await _messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(
        MethodCall('OnScanResponse', {
          'advertisements': [
            {'remote_id': '00000000-0000-0000-0000-0000000000AB', ...fields},
          ],
        }),
      ),
      null,
    );
  }
}
