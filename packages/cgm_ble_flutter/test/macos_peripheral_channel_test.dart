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
    'Darwin uses the saved ID and waits for write and disconnect events',
    () async {
      FlutterBluePlusDarwin.registerWith();
      // All native traffic terminates at this in-memory channel.
      const channel = MethodChannel('flutter_blue_plus/methods');
      const savedId = '00000000-0000-0000-0000-0000000000ab';
      const nativeId = '00000000-0000-0000-0000-0000000000AB';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final started = Completer<void>();
      final writeStarted = Completer<void>();
      final disconnectStarted = Completer<void>();
      final events = <String>[];
      var cacheMiss = true;
      var staleDisconnect = true;
      const target = {
        'remote_id': nativeId,
        'service_uuid': '1234',
        'characteristic_uuid': '1235',
        'instance_id': 0,
      };
      const success = {'success': 1, 'error_code': 0, 'error_string': ''};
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
          case 'discoverServices':
            const writable = {
              ...target,
              'descriptors': [],
              'properties': {'write': 1, 'write_without_response': 0},
            };
            await send('OnDiscoveredServices', {
              'remote_id': nativeId,
              ...success,
              'services': [
                {
                  'remote_id': nativeId,
                  'service_uuid': '1234',
                  'characteristics': [
                    writable,
                    {...writable, 'service_uuid': '1236'},
                    {
                      ...writable,
                      'remote_id': '00000000-0000-0000-0000-0000000000AC',
                    },
                  ],
                },
              ],
            });
            return true;
          case 'writeCharacteristic':
            expect(call.arguments['remote_id'], nativeId);
            expect(call.arguments['service_uuid'], target['service_uuid']);
            expect(call.arguments['write_type'], 0); // with response
            writeStarted.complete();
            return true;
          case 'disconnect':
            expect(call.arguments, nativeId);
            if (staleDisconnect) return false;
            disconnectStarted.complete();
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
      expect(connection.supportsBondLifecycle, isFalse);
      expect(await connection.currentBondState(), BleBondState.unknown);
      expect(
        (connection as BleSensorBondRelease).supportsSensorBondRelease,
        isTrue,
      );

      final services = await connection.discoverServices();
      final ref = services.single.characteristics.single;
      var written = false;
      final write = connection.write(ref, [0]).then((_) => written = true);
      await writeStarted.future.timeout(const Duration(seconds: 3));
      await Future<void>.delayed(Duration.zero);
      expect(written, isFalse);
      await send('OnCharacteristicWritten', {
        ...target,
        ...success,
        'value': Uint8List(1),
      });
      await write;
      // A native "already disconnected" result contradicts the latest event.
      await expectLater(
        connection.disconnect(),
        throwsA(
          isA<BleFailure>().having(
            (e) => e.operation,
            'operation',
            BleOperation.disconnect,
          ),
        ),
      );
      staleDisconnect = false;
      var disconnected = false;
      final close = connection.disconnect().then((_) => disconnected = true);
      await disconnectStarted.future.timeout(const Duration(seconds: 3));
      await Future<void>.delayed(Duration.zero);
      expect(disconnected, isFalse);
      await send('OnConnectionStateChanged', {
        'remote_id': nativeId,
        'connection_state': 0,
      });
      await close;
      expect(
        await connection.connectionStates.first,
        BleConnectionState.disconnected,
      );
    },
    skip: !Platform.isMacOS,
  );
}
