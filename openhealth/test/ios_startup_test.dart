import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/messaging/message_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('startup logo rotates without a tile ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      const frame = ValueKey('splashFrame');
      await tester.pumpWidget(
        const RepaintBoundary(key: frame, child: StartupSplash()),
      );
      await tester.pump(const Duration(milliseconds: 250));
      final bounds = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(frame),
      );
      await tester.runAsync(() async {
        final image = await bounds.toImage();
        addTearDown(image.dispose);
        final bytes = (await image.toByteData())!;
        final center = (image.height ~/ 2) * image.width + image.width ~/ 2;
        int pixel(int x, int y) =>
            bytes.getUint32(4 * (center + y * image.width + x));

        // At 45 degrees the inset points down and right. Pixels outside
        // the disk must still match the surrounding scaffold.
        final background = pixel(0, -120);
        expect(pixel(0, 0), isNot(background));
        expect(pixel(19, 19), background);
        expect(pixel(60, 0), background);
      });
    });
  }

  for (final earlyUnmount in [false, true]) {
    testWidgets(
      'root disposes its controller once when removed ${earlyUnmount ? 'during' : 'after'} startup',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        final controller = _OwnedController(preferences);
        final ready = Completer<void>();
        final root = OpenGlucoseBootstrap(
          start: () async {
            await ready.future;
            return (
              controller: controller,
              healthExport: HealthExportController(
                preferences: preferences,
                writesAllowed: false,
              ),
              messages: MessageController(
                preferences: preferences,
                messages: const [],
              ),
              preferences: preferences,
            );
          },
        );
        await tester.pumpWidget(root);
        if (earlyUnmount) {
          await tester.pumpWidget(const SizedBox.shrink());
        }
        ready.complete();
        await tester.pumpAndSettle();
        if (!earlyUnmount) {
          expect(find.byType(OpenGlucoseApp), findsOneWidget);
          expect(controller.disposals, 0);
          await tester.pumpWidget(const SizedBox.shrink());
        }
        expect(controller.disposals, 1);
      },
    );
  }

  testWidgets('startup waits for protected data and retries without paths', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    const channel = MethodChannel('com.openglucose.app/privacy_storage');
    final messenger = tester.binding.defaultBinaryMessenger;
    final unlocked = Completer<void>();
    var attempts = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'prepareStartup');
      attempts++;
      if (attempts == 1) {
        await unlocked.future;
        throw PlatformException(
          code: 'unavailable',
          message: 'Cannot open /private/test-only/state',
        );
      }
      return false;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    await tester.pumpWidget(const OpenGlucoseBootstrap());
    await tester.pump(const Duration(seconds: 30));
    expect(attempts, 1);
    expect(find.byType(OpenGlucoseApp), findsNothing);
    expect(find.text('Try again'), findsNothing);

    unlocked.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('OpenGlucose could not start'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    expect(find.textContaining('PlatformException'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(OpenGlucoseApp), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}

class _OwnedController extends CgmAppController {
  _OwnedController(SharedPreferences preferences)
    : super(preferences: preferences, driver: DemoCgmDriver());

  int disposals = 0;

  @override
  bool get isMockDriver => false;

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}
