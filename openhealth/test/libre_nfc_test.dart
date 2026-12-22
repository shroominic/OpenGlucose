import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/libre_nfc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.openglucose.app/libre_nfc');
  const reader = LibreNfc();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? result;

  setUp(() {
    calls.clear();
    result = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'cancel') return null;
      final reply = result;
      if (reply is PlatformException) throw reply;
      return reply;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('availability checks never start the NFC reader', () async {
    result = true;
    expect(await reader.isAvailable(), isTrue);
    result = false;
    expect(await reader.isAvailable(), isFalse);
    result = PlatformException(code: 'unavailable');
    expect(await reader.isAvailable(), isFalse);
    await reader.cancel();
    expect(calls.map((c) => c.method), everyElement('isAvailable'));
    expect(calls.map((c) => c.arguments), everyElement(isNull));
  });

  test('non-Android hosts do not call the NFC bridge', () async {
    for (final target in TargetPlatform.values) {
      if (target == TargetPlatform.android) continue;
      debugDefaultTargetPlatformOverride = target;
      expect(await reader.isAvailable(), isFalse);
      expect(await reader.scan(), LibreNfcResult.unavailable);
      await reader.cancel();
    }
    expect(calls, isEmpty);
  });

  test('only closed status names cross the model-check boundary', () async {
    for (final status in LibreNfcResult.values) {
      result = status.name;
      expect(await reader.scan(), status);
    }
    expect(calls.map((c) => c.method), everyElement('scan'));
    expect(calls.map((c) => c.arguments), everyElement(isA<int>()));
    expect(calls.map((c) => c.arguments).toSet(), hasLength(calls.length));
  });

  test(
    'unexpected native results and exceptions cannot establish a model',
    () async {
      for (final raw in <Object?>[
        null,
        true,
        7,
        'unknown',
        'libre2Gen1 ',
        {'result': 'libre2Gen1'},
        PlatformException(code: 'private', message: 'do not display'),
      ]) {
        result = raw;
        expect(await reader.scan(), LibreNfcResult.failed);
      }
      messenger.setMockMethodCallHandler(channel, null);
      expect(await reader.isAvailable(), isFalse);
      expect(await reader.scan(), LibreNfcResult.unavailable);
    },
  );

  test('one reader, exact cancellation and no superseded success', () async {
    final first = Completer<String>();
    result = first.future;
    final firstResult = reader.scan();
    expect(await reader.scan(), LibreNfcResult.unavailable);
    await reader.cancel();
    await reader.cancel();
    expect(calls.map((c) => c.method), ['scan', 'cancel']);
    expect(calls.first.arguments, calls.last.arguments);
    final retry = Completer<String>();
    result = retry.future;
    final nextResult = reader.scan();
    first.complete('libre2Gen1');
    expect(await firstResult, LibreNfcResult.cancelled);
    expect(await reader.scan(), LibreNfcResult.unavailable);
    expect(calls.map((c) => c.method), ['scan', 'cancel', 'scan']);
    expect(calls.last.arguments, isNot(calls.first.arguments));
    retry.complete('unsupported');
    expect(await nextResult, LibreNfcResult.unsupported);
  });

  testWidgets('a missing native callback times out and cancels its owner', (
    tester,
  ) async {
    final delayed = Completer<String>();
    result = delayed.future;
    final outcome = reader.scan();
    await tester.pump(const Duration(seconds: 23));
    expect(await outcome, LibreNfcResult.timedOut);
    expect(calls.map((c) => c.method), ['scan', 'cancel']);
    expect(calls.first.arguments, calls.last.arguments);
    delayed.complete('libre2Gen1');
    await tester.pump();
    result = 'libre2Gen1';
    expect(await reader.scan(), LibreNfcResult.libre2Gen1);
  });
}
