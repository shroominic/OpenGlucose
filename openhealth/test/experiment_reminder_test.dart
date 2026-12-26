import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/experiments/experiment_reminder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bridge = ExperimentReminder();
  const channel = MethodChannel(ExperimentReminder.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final at = DateTime.now().toUtc().add(const Duration(minutes: 20));
  const body = 'Your next step is ready.';

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'schedule' ? true : null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'sends only a deadline and a fixed message in the app language',
    () async {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(bridge.supported, isTrue);
        for (final locale in AppLocalizations.supportedLocales) {
          final text = lookupAppLocalizations(locale).experimentReminderBody;
          expect(await bridge.schedule(at: at.toLocal(), body: text), isTrue);
          expect(calls.last.method, 'schedule');
          expect(calls.last.arguments, {
            'at': at.millisecondsSinceEpoch,
            'body': text,
          });
        }
        await bridge.cancel();
        expect(calls.last.method, 'cancel');
        expect(calls.last.arguments, isNull);
      }
    },
  );

  test(
    'free text, elapsed times and dates beyond the meal window stay local',
    () async {
      expect(await bridge.schedule(at: at, body: 'Custom meal'), isFalse);
      expect(await bridge.schedule(at: DateTime.now(), body: body), isFalse);
      expect(
        await bridge.schedule(at: at.add(const Duration(hours: 2)), body: body),
        isFalse,
      );
      expect(calls, isEmpty);
    },
  );

  test('desktop never invokes the platform', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(bridge.supported, isFalse);
    expect(await bridge.schedule(at: at, body: body), isFalse);
    await bridge.cancel();
    expect(calls, isEmpty);
  });

  test('permission denial and native failures cannot report success', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    expect(await bridge.schedule(at: at, body: body), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'unavailable');
    });
    expect(await bridge.schedule(at: at, body: body), isFalse);
    await expectLater(bridge.cancel(), throwsA(isA<PlatformException>()));
    messenger.setMockMethodCallHandler(channel, null);
    expect(await bridge.schedule(at: at, body: body), isFalse);
  });
}
