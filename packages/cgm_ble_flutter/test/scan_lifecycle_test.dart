import 'dart:async';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_ble_flutter/cgm_ble_flutter.dart';
import 'package:cgm_ble_flutter/src/scan_cleanup.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus_darwin/flutter_blue_plus_darwin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  Future<void> advertise() async {
    await _messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(
        const MethodCall('OnScanResponse', {
          'advertisements': [
            {'remote_id': '00000000-0000-0000-0000-0000000000AB'},
          ],
        }),
      ),
      null,
    );
  }
}
