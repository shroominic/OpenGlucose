import 'package:flutter/widgets.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_language_controller.dart';

extension AppLocalizationsBuildContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  AppLanguage get appLanguage => AppLanguage.fromLocale(
    Localizations.localeOf(this),
  );

  String localizeDecimal(String formattedNumber) =>
      appLanguage.localizeDecimal(formattedNumber);
}

extension AppLanguageDecimals on AppLanguage {
  /// Localizes a preformatted number or numeric range for display only.
  /// Keep domain rounding, trailing zeros and the stored representation intact.
  String localizeDecimal(String formattedNumber) => switch (this) {
    AppLanguage.french ||
    AppLanguage.german ||
    AppLanguage.spanish => formattedNumber.replaceAll('.', ','),
    AppLanguage.english || AppLanguage.simplifiedChinese => formattedNumber,
  };
}
