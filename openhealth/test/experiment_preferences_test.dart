import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/main.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/demo_driver.dart';
import 'package:openglucose/src/experiments/experiment_preferences.dart';
import 'package:openglucose/src/experiments/experiment_reminder.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/macos_preview_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _key = ExperimentPreferences.storageKey;
const Key _toggle = ValueKey('guided-experiments-toggle');

class _Reminder extends Fake implements ExperimentReminder {
  bool reject = false;
  int calls = 0;

  @override
  bool get supported => true;

  @override
  Future<void> cancel() async {
    calls++;
    if (reject) throw PlatformException(code: 'unavailable');
  }
}

class _RejectedStore extends Fake implements SharedPreferences {
  bool? cached;

  @override
  Object? get(String key) => cached;

  @override
  Future<bool> setBool(String key, bool value) async {
    cached = value;
    return false;
  }

  @override
  Future<void> reload() async => cached = null;
}

void main() {
  test('malformed opt-in stays off and writes publish in order', () async {
    SharedPreferences.setMockInitialValues({_key: 'true'});
    final store = await SharedPreferences.getInstance();
    final reminder = _Reminder();
    final preferences = ExperimentPreferences(store, reminder: reminder);
    addTearDown(preferences.dispose);
    final changes = <bool>[];
    preferences.addListener(() => changes.add(preferences.value));
    expect(preferences.value, isFalse);
    final first = preferences.save(enabled: true);
    final last = preferences.save(enabled: false);
    expect(changes, isEmpty);
    expect(await first, isTrue);
    expect(await last, isTrue);
    expect(changes, [true, false]);
    expect(reminder.calls, 1);
    expect(store.getBool(_key), isFalse);
  });

  test(
    'a failed reminder cancellation retains opt-in and allows retry',
    () async {
      SharedPreferences.setMockInitialValues({_key: true});
      final store = await SharedPreferences.getInstance();
      final reminder = _Reminder()..reject = true;
      final preferences = ExperimentPreferences(store, reminder: reminder);
      addTearDown(preferences.dispose);
      expect(await preferences.save(enabled: false), isFalse);
      expect(preferences.value, isTrue);
      expect(store.getBool(_key), isTrue);
      reminder.reject = false;
      expect(await preferences.save(enabled: false), isTrue);
      expect(reminder.calls, 2);
      expect(store.getBool(_key), isFalse);
    },
  );

  testWidgets('a rejected choice stays off and reports the error', (
    tester,
  ) async {
    final store = _RejectedStore();
    final preferences = ExperimentPreferences(store);
    addTearDown(preferences.dispose);
    await tester.pumpWidget(
      ExperimentScope(
        controller: preferences,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ExperimentSwitch()),
        ),
      ),
    );
    await tester.tap(find.byKey(_toggle));
    await tester.pumpAndSettle();
    expect(find.text('Could not save this choice. Try again.'), findsOneWidget);
    expect(preferences.value, isFalse);
    expect(store.cached, isNull);
  });

  testWidgets('opt in on first run, then disable in Settings', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const channel = MethodChannel(ExperimentReminder.channelName);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final controller = CgmAppController(
      preferences: store,
      driver: DemoCgmDriver(),
    );
    await controller.initialize();
    await tester.pumpWidget(
      OpenGlucoseApp(
        controller: controller,
        healthExport: HealthExportController(
          preferences: store,
          writesAllowed: false,
        )..initialize(),
        preferences: store,
      ),
    );
    await tester.pumpAndSettle();
    final next = find.byKey(const ValueKey('onboardingPrimaryButton'));
    for (var step = 0; step < 3; step++) {
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    final toggle = find.byKey(_toggle);
    expect(find.text('Guided experiments'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(store.containsKey(_key), isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(store.getBool(_key), isTrue);
    expect(calls, isEmpty);
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(store.getBool(_key), isFalse);
    expect(calls, ['cancel']);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Mac welcome exposes a localized opt-in at large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 340));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final preferences = ExperimentPreferences(store);
    addTearDown(preferences.dispose);
    await tester.pumpWidget(
      ExperimentScope(
        controller: preferences,
        child: MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MacosPreviewWelcome(onExploreSample: () {}, onContinue: () {}),
        ),
      ),
    );
    final label = find.text('Geführte Experimente');
    await tester.ensureVisible(label);
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(store.getBool(_key), isTrue);
    expect(tester.takeException(), isNull);
  });
}
