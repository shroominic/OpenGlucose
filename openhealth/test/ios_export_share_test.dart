import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/ios_export_share.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(IosExportShare.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  const csv = '/tmp/openglucose-export-1/glucose.csv';
  const bridge = IosExportShare(channel: channel);

  for (final outcome in ['completed', 'dismissed']) {
    test('personal CSV waits for Files to report $outcome', () async {
      final displayed = Completer<void>();
      final picker = Completer<String>();
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            displayed.complete();
            return picker.future;
          });

      var finished = false;
      final save = bridge
          .savePersonalCsv(filePath: csv)
          .whenComplete(() => finished = true);
      await displayed.future;
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse);
      picker.complete(outcome);
      await save;
      expect(finished, isTrue);
      expect(calls.single.method, 'savePersonalCsv');
      expect(calls.single.arguments, {'filePath': csv});
    });
  }

  test('Files failures never fall back to a general share', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return switch (calls.length) {
            1 => null,
            2 => 'unknown',
            _ => throw PlatformException(code: 'export_share_state_busy'),
          };
        });
    for (final code in [
      'export_share_failed',
      'export_share_failed',
      'export_share_state_busy',
    ]) {
      await expectLater(
        bridge.savePersonalCsv(filePath: csv),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
      );
    }
    expect(calls, List.filled(3, 'savePersonalCsv'));
  });

  test('rejects invalid CSV paths before opening Files', () async {
    var called = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          called = true;
          return 'completed';
        });
    for (final path in [' ', '$csv.txt', '$csv/other']) {
      await expectLater(
        bridge.savePersonalCsv(filePath: path),
        throwsArgumentError,
      );
    }
    expect(called, isFalse);
  });

  test('passes one prepared file and global origin to native iOS', () async {
    MethodCall? receivedCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          receivedCall = call;
          return 'dismissed';
        });

    await const IosExportShare(channel: channel).shareFile(
      filePath: '/tmp/openglucose-export-1/glucose.csv',
      subject: 'OpenGlucose sensor export',
      sharePositionOrigin: const Rect.fromLTWH(10, 20, 30, 40),
    );

    expect(receivedCall?.method, 'shareFile');
    expect(receivedCall?.arguments, <String, Object>{
      'filePath': '/tmp/openglucose-export-1/glucose.csv',
      'subject': 'OpenGlucose sensor export',
      'originX': 10.0,
      'originY': 20.0,
      'originWidth': 30.0,
      'originHeight': 40.0,
    });
  });

  test('fails closed when native iOS returns no result', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);

    await expectLater(
      const IosExportShare(channel: channel).shareFile(
        filePath: '/tmp/openglucose-export-1/glucose.csv',
        subject: 'OpenGlucose sensor export',
      ),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'export_share_failed',
        ),
      ),
    );
  });

  test('rejects unknown results and accepts a completed retry', () async {
    var attempt = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          attempt++;
          return attempt == 1 ? 'unknown' : 'completed';
        });
    Future<void> share() => const IosExportShare(channel: channel).shareFile(
      filePath: '/tmp/openglucose-export-1/glucose.csv',
      subject: 'OpenGlucose sensor export',
    );

    await expectLater(share(), throwsA(isA<PlatformException>()));
    await share();
    expect(attempt, 2);
  });

  test('rejects an empty file path before invoking native iOS', () async {
    var invocationCount = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          invocationCount += 1;
          return 'dismissed';
        });

    await expectLater(
      const IosExportShare(
        channel: channel,
      ).shareFile(filePath: ' ', subject: 'OpenGlucose sensor export'),
      throwsArgumentError,
    );
    expect(invocationCount, 0);
  });
}
