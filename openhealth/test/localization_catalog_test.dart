import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/app_language_controller.dart';

Map<String, dynamic> _catalog(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('all app languages have a generated catalog and a manual choice', () {
    expect(
      AppLocalizations.supportedLocales,
      unorderedEquals(AppLanguage.values.map((language) => language.locale)),
    );
    expect(
      AppLanguagePreference.values.map((choice) => choice.language).nonNulls,
      unorderedEquals(AppLanguage.values),
    );
  });

  final template = _catalog('en');
  for (final language in AppLanguage.values) {
    final code = language.nativePayloadCode;
    test('$code has every message and preserves its input arguments', () {
      final catalog = _catalog(code);
      expect(catalog['@@locale'], code);
      expect(catalog.keys, unorderedEquals(template.keys));
      for (final key in template.keys.where((key) => !key.startsWith('@'))) {
        final message = catalog[key] as String;
        expect(message.trim(), isNotEmpty, reason: key);
        final metadata = template['@$key'] as Map<String, dynamic>?;
        final placeholders = metadata?['placeholders'] as Map<String, dynamic>?;
        for (final name in placeholders?.keys ?? const <String>[]) {
          expect(
            message,
            anyOf(contains('{$name}'), contains('{$name,')),
            reason: '$code.$key requires $name',
          );
        }
        expect(catalog['@$key'], template['@$key'], reason: key);
      }
      final generated = lookupAppLocalizations(language.locale);
      expect(generated.localeName, code);
      expect(catalog, isNot(contains('moveGuideManufacturer')));
      expect(generated.unpairAppleCleanup, catalog['unpairAppleCleanup']);
      expect(
        generated.moveSensorToAnotherPhone,
        catalog['moveSensorToAnotherPhone'],
      );
      expect(generated.stageConnecting, catalog['stageConnecting']);
      expect(
        generated.interruptedMoveUnknown,
        catalog['interruptedMoveUnknown'],
      );
    });
  }
}
