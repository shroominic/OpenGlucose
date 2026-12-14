import 'dart:async';
import 'dart:io';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_ble_flutter/cgm_ble_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus_darwin/flutter_blue_plus_darwin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the Darwin plugin reconnects only to the advertised saved ID',
    () async {
      FlutterBluePlusDarwin.registerWith();
      // All native traffic terminates at this in-memory channel.
      const channel = MethodChannel('flutter_blue_plus/methods');
      const savedId = '00000000-0000-0000-0000-0000000000ab';
      const nativeId = '00000000-0000-0000-0000-0000000000AB';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final started = Completer<void>();
      final events = <String>[];
      var cacheMiss = true;
      Future<void> send(String method, Object arguments) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, arguments)),
          null,
        );
      }

      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'setOptions':
            return true;
          case 'flutterRestart':
            return 0;
          case 'getAdapterState':
            return {'adapter_state': 4}; // powered on
          case 'connect':
            expect(call.arguments['remote_id'], nativeId);
            events.add('connect');
            if (cacheMiss) {
              throw PlatformException(
                code: 'connect',
                message: 'Peripheral not found',
                details: nativeId,
              );
            }
            await send('OnConnectionStateChanged', {
              'remote_id': nativeId,
              'connection_state': 1,
            });
            return true;
          case 'startScan':
            expect(call.arguments['with_remote_ids'], [nativeId]);
            events.add('scan');
            started.complete();
            return true;
          case 'stopScan':
            events.add('stop');
            return true;
          default:
            throw UnsupportedError(call.method);
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      const transport = FlutterBluePlusTransport();
      final attempt = transport.connect(savedId);
      await started.future.timeout(const Duration(seconds: 3));
      final queuedDiscovery = transport.scan().listen((_) {});
      final cancellation = queuedDiscovery.cancel();
      await send('OnScanResponse', {
        'advertisements': [
          {'remote_id': '00000000-0000-0000-0000-0000000000AC'},
        ],
      });
      await Future<void>.delayed(Duration.zero);
      expect(events, ['connect', 'scan']);
      cacheMiss = false;
      await send('OnScanResponse', {
        'advertisements': [
          {'remote_id': nativeId},
        ],
      });
      final connection = await attempt;
      await cancellation;
      expect(connection.deviceId, nativeId);
      expect(
        await connection.connectionStates.first,
        BleConnectionState.connected,
      );
      expect(events, ['connect', 'scan', 'stop', 'connect']);
    },
    skip: !Platform.isMacOS,
  );
}
