import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/onboarding/onboarding_flow.dart';
import 'package:openglucose/src/onboarding/onboarding_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<OnboardingStore> _store([Map<String, Object> seed = const {}]) async {
  SharedPreferences.setMockInitialValues(seed);
  return OnboardingStore(await SharedPreferences.getInstance());
}

class _RetryStore extends Fake implements SharedPreferences {
  bool reject = true;
  final values = <String, Object>{
    'openHealth.onboarding.targetLowMgdl': 80.0,
    'openHealth.onboarding.targetHighMgdl': 155.0,
  };

  @override
  Object? get(String key) => values[key];

  @override
  bool? getBool(String key) => values[key] as bool?;

  @override
  Future<bool> setString(String key, String value) async {
    values[key] = value;
    return !reject;
  }

  @override
  Future<void> reload() async {
    if (reject) values.remove('openHealth.displayPreferences');
  }

  @override
  Future<bool> setBool(String key, bool value) async {
    values[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;
}

void main() {
  group('OnboardingStore', () {
    test('defaults to not completed with the default 70-120 range', () async {
      final store = await _store();
      expect(store.isCompleted, isFalse);
      expect(store.targetLowMgdl, 70);
      expect(store.targetHighMgdl, 120);
    });

    test('persists completion and chosen range', () async {
      final store = await _store();
      await store.complete(targetLowMgdl: 80, targetHighMgdl: 160);
      expect(store.isCompleted, isTrue);
      expect(store.targetLowMgdl, 80);
      expect(store.targetHighMgdl, 160);

      // A fresh store over the same backing prefs sees the persisted state.
      final reloaded = OnboardingStore(await SharedPreferences.getInstance());
      expect(reloaded.isCompleted, isTrue);
      expect(reloaded.targetLowMgdl, 80);
    });

    test('reads back true when already completed', () async {
      final store = await _store(<String, Object>{
        'openHealth.onboarding.completed': true,
      });
      expect(store.isCompleted, isTrue);
    });
  });

  group('OnboardingFlow', () {
    testWidgets('flows through all screens, picks a range, and finishes', (
      tester,
    ) async {
      final store = await _store();
      var finished = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OnboardingFlow(
            store: store,
            unit: GlucoseUnit.mgdl,
            onFinished: () => finished = true,
          ),
        ),
      );

      // Welcome -> How it works -> Target range -> Connect.
      expect(find.text('Welcome to OpenGlucose'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboardingPrimaryButton')));
      await tester.pumpAndSettle();
      expect(find.text('How it works'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboardingPrimaryButton')));
      await tester.pumpAndSettle();
      expect(find.text('Set your reference range'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('onboardingRangeSlider')),
        findsOneWidget,
      );
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      expect(slider.values, const RangeValues(70, 120));
      slider.onChanged!(const RangeValues(75, 140));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('onboardingPrimaryButton')));
      await tester.pumpAndSettle();
      expect(find.text("You're all set"), findsOneWidget);

      // Final step persists completion and hands off. The button shows an
      // (infinite) spinner while finishing, so pump a fixed amount rather than
      // pumpAndSettle.
      await tester.tap(find.byKey(const ValueKey('onboardingPrimaryButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(finished, isTrue);
      expect(store.isCompleted, isTrue);
      expect(store.targetLowMgdl, 75);
      expect(store.targetHighMgdl, 140);
    });

    testWidgets(
      'an untouched picker retains a saved range outside its usual bounds',
      (tester) async {
        const key = 'openHealth.displayPreferences';
        const previous = '{"targetLowMgdl":45,"targetHighMgdl":260}';
        final store = await _store({key: previous});
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OnboardingFlow(store: store, onFinished: () {}),
          ),
        );
        final next = find.byKey(const ValueKey('onboardingPrimaryButton'));
        for (var i = 0; i < 2; i++) {
          await tester.tap(next);
          await tester.pumpAndSettle();
        }
        final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
        expect(slider.values, const RangeValues(45, 260));
        await tester.tap(next);
        await tester.pumpAndSettle();
        await tester.tap(next);
        await tester.pump();
        expect(store.isCompleted, isTrue);
        expect(
          (await SharedPreferences.getInstance()).getString(key),
          previous,
        );
      },
    );

    testWidgets('editing one thumb preserves a custom off-grid limit', (
      tester,
    ) async {
      final store = await _store({
        'openHealth.displayPreferences':
            '{"targetLowMgdl":72.5,"targetHighMgdl":156.5}',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OnboardingFlow(store: store, onFinished: () {}),
        ),
      );
      final next = find.byKey(const ValueKey('onboardingPrimaryButton'));
      for (var i = 0; i < 2; i++) {
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.byType(RangeSlider));
      await tester.pumpAndSettle();
      final thumbs = find.semantics.byPredicate(
        (node) => node.flagsCollection.isSlider,
      );
      expect(find.text('72.5'), findsOneWidget);
      expect(find.text('156.5'), findsOneWidget);
      expect(thumbs.evaluate().map((node) => node.value), [
        '72.5 mg/dL',
        '156.5 mg/dL',
      ]);
      tester.semantics.increase(thumbs.first);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pump();
      expect(store.isCompleted, isTrue);
      expect(store.targetLowMgdl, greaterThan(72.5));
      expect(store.targetHighMgdl, 156.5);
    });

    testWidgets('Skip persists completion without forcing the range', (
      tester,
    ) async {
      final store = await _store();
      var finished = false;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OnboardingFlow(store: store, onFinished: () => finished = true),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('onboardingSkipButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(finished, isTrue);
      expect(store.isCompleted, isTrue);
      // Skipped without touching the slider -> default range retained.
      expect(store.targetLowMgdl, 70);
      expect(store.targetHighMgdl, 120);
    });

    testWidgets('a failed range save retains legacy values and allows retry', (
      tester,
    ) async {
      final preferences = _RetryStore();
      final store = OnboardingStore(preferences);
      var finished = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OnboardingFlow(store: store, onFinished: () => finished = true),
        ),
      );
      final next = find.byKey(const ValueKey('onboardingPrimaryButton'));
      for (var i = 0; i < 2; i++) {
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      slider.onChanged!(const RangeValues(75, 140));
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save display settings. Try again.'),
        findsOneWidget,
      );
      expect(finished, isFalse);
      expect(store.isCompleted, isFalse);
      expect(store.targetLowMgdl, 80);
      expect(store.targetHighMgdl, 155);

      preferences.reject = false;
      await tester.tap(next);
      await tester.pump();
      expect(finished, isTrue);
      expect(store.isCompleted, isTrue);
      expect(store.targetLowMgdl, 75);
      expect(store.targetHighMgdl, 140);
    });
  });
}
