import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _preferences([
  Map<String, Object> initialValues = const <String, Object>{},
]) async {
  SharedPreferences.setMockInitialValues(initialValues);
  return SharedPreferences.getInstance();
}

void main() {
  group('AppLanguageController', () {
    test('uses Simplified Chinese for every Chinese device locale', () {
      final chineseDeviceLocales = <List<Locale>>[
        const <Locale>[Locale('zh')],
        const <Locale>[Locale('zh', 'CN')],
        const <Locale>[
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
        ],
        const <Locale>[
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
            countryCode: 'TW',
          ),
        ],
      ];

      for (final locales in chineseDeviceLocales) {
        expect(
          AppLanguageController.resolveDeviceLocales(locales),
          AppLanguage.simplifiedChinese,
          reason: 'Expected Chinese fallback for $locales.',
        );
      }
    });

    test('uses the first supported device language in preference order', () {
      expect(
        AppLanguageController.resolveDeviceLocales(const <Locale>[
          Locale('en', 'US'),
          Locale('zh', 'HK'),
        ]),
        AppLanguage.english,
      );
      expect(
        AppLanguageController.resolveDeviceLocales(const <Locale>[
          Locale('zh', 'HK'),
          Locale('en', 'US'),
        ]),
        AppLanguage.simplifiedChinese,
      );
      expect(
        AppLanguageController.resolveDeviceLocales(const <Locale>[
          Locale('it', 'IT'),
          Locale('zh', 'CN'),
        ]),
        AppLanguage.simplifiedChinese,
      );
    });

    for (final (locale, preference) in const [
      (Locale('es', 'MX'), AppLanguagePreference.spanish),
      (Locale('de', 'AT'), AppLanguagePreference.german),
      (Locale('fr', 'CA'), AppLanguagePreference.french),
    ]) {
      test('$locale respects device order, saved choices and reset', () async {
        final prefs = await _preferences({'openHealth.appLanguage': 'unknown'});
        final controller = AppLanguageController(
          preferences: prefs,
          initialDeviceLocales: [
            const Locale('it'),
            locale,
            const Locale('zh'),
          ],
        );
        addTearDown(controller.dispose);
        expect(controller.preference, AppLanguagePreference.system);
        expect(controller.resolvedLanguage, preference.language);
        expect(
          controller.resolvedLanguage.nativePayloadCode,
          locale.languageCode,
        );
        expect(AppLanguage.fromLocale(locale), preference.language);

        await controller.setPreference(preference);
        expect(prefs.getString('openHealth.appLanguage'), locale.languageCode);
        final restored = AppLanguageController(
          preferences: prefs,
          initialDeviceLocales: const [Locale('en')],
        );
        addTearDown(restored.dispose);
        restored.didChangeLocales(const [Locale('zh', 'HK')]);
        expect(restored.resolvedLanguage, preference.language);
        await restored.setPreference(AppLanguagePreference.system);
        expect(restored.resolvedLanguage, AppLanguage.simplifiedChinese);
        expect(prefs.getString('openHealth.appLanguage'), 'system');
        restored.didChangeLocales([locale]);
        expect(restored.resolvedLanguage, preference.language);
      });
    }

    test('empty and unsupported device languages fall back to English', () {
      expect(
        AppLanguageController.resolveDeviceLocales(const []),
        AppLanguage.english,
      );
      expect(
        AppLanguageController.resolveDeviceLocales(const [
          Locale('it'),
          Locale('sv'),
        ]),
        AppLanguage.english,
      );
    });

    test('resolves regional English to English', () async {
      final controller = AppLanguageController(
        preferences: await _preferences(),
        initialDeviceLocales: const <Locale>[Locale('en', 'GB')],
      );
      addTearDown(controller.dispose);

      expect(controller.preference, AppLanguagePreference.system);
      expect(controller.resolvedLanguage, AppLanguage.english);
      expect(controller.resolvedLocale, const Locale('en'));
    });

    test('persists manual English and Chinese choices', () async {
      final preferences = await _preferences();
      final controller = AppLanguageController(
        preferences: preferences,
        initialDeviceLocales: const <Locale>[Locale('en')],
      );
      addTearDown(controller.dispose);

      await controller.setPreference(AppLanguagePreference.simplifiedChinese);
      expect(controller.preference, AppLanguagePreference.simplifiedChinese);
      expect(controller.resolvedLanguage, AppLanguage.simplifiedChinese);

      final reloadedChinese = AppLanguageController(
        preferences: await SharedPreferences.getInstance(),
        initialDeviceLocales: const <Locale>[Locale('en')],
      );
      addTearDown(reloadedChinese.dispose);
      expect(
        reloadedChinese.preference,
        AppLanguagePreference.simplifiedChinese,
      );
      expect(reloadedChinese.resolvedLanguage, AppLanguage.simplifiedChinese);

      await controller.setPreference(AppLanguagePreference.english);
      expect(controller.preference, AppLanguagePreference.english);
      expect(controller.resolvedLanguage, AppLanguage.english);

      final reloadedEnglish = AppLanguageController(
        preferences: await SharedPreferences.getInstance(),
        initialDeviceLocales: const <Locale>[Locale('zh', 'CN')],
      );
      addTearDown(reloadedEnglish.dispose);
      expect(reloadedEnglish.preference, AppLanguagePreference.english);
      expect(reloadedEnglish.resolvedLanguage, AppLanguage.english);
    });

    test('a manual choice wins when the device language changes', () async {
      final controller = AppLanguageController(
        preferences: await _preferences(),
        initialDeviceLocales: const <Locale>[Locale('zh', 'CN')],
      );
      addTearDown(controller.dispose);

      expect(controller.resolvedLanguage, AppLanguage.simplifiedChinese);

      await controller.setPreference(AppLanguagePreference.english);
      controller.didChangeLocales(const <Locale>[Locale('zh', 'CN')]);
      expect(controller.resolvedLanguage, AppLanguage.english);

      await controller.setPreference(AppLanguagePreference.simplifiedChinese);
      controller.didChangeLocales(const <Locale>[Locale('en', 'US')]);
      expect(controller.resolvedLanguage, AppLanguage.simplifiedChinese);

      await controller.setPreference(AppLanguagePreference.system);
      controller.didChangeLocales(const <Locale>[Locale('en', 'US')]);
      expect(controller.resolvedLanguage, AppLanguage.english);
    });
  });
}
