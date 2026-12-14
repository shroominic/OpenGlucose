import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stable preference identifiers. Device language order is never persisted.
enum AppLanguagePreference {
  system('system', null),
  english('en', AppLanguage.english),
  simplifiedChinese('zh-Hans', AppLanguage.simplifiedChinese),
  spanish('es', AppLanguage.spanish),
  german('de', AppLanguage.german),
  french('fr', AppLanguage.french)
  ;

  const AppLanguagePreference(this.storageValue, this.language);

  final String storageValue;
  final AppLanguage? language;

  static AppLanguagePreference fromStorageValue(String? value) =>
      values.firstWhere(
        (preference) => preference.storageValue == value,
        orElse: () => system,
      );
}

/// A supported rendered language, distinct from the user's preference.
enum AppLanguage {
  english(Locale('en')),
  simplifiedChinese(Locale('zh')),
  spanish(Locale('es')),
  german(Locale('de')),
  french(Locale('fr'))
  ;

  const AppLanguage(this.locale);

  final Locale locale;
  String get nativePayloadCode => locale.languageCode;

  static AppLanguage? _match(Locale locale) {
    final code = locale.languageCode.toLowerCase();
    for (final language in values) {
      if (language.locale.languageCode == code) return language;
    }
    return null;
  }

  static AppLanguage fromLocale(Locale locale) => _match(locale) ?? english;
}

/// Resolves and persists the app language without storing a device locale.
///
/// Device locales stay platform-owned. We save only the user's optional
/// override, so a system-language change takes effect on the next locale
/// callback without migrating any health or sensor data.
class AppLanguageController extends ChangeNotifier with WidgetsBindingObserver {
  AppLanguageController({
    required SharedPreferences preferences,
    List<Locale>? initialDeviceLocales,
  }) : _preferences = preferences,
       _deviceLocales =
           initialDeviceLocales ??
           WidgetsBinding.instance.platformDispatcher.locales,
       _preference = AppLanguagePreference.fromStorageValue(
         preferences.getString(_preferenceKey),
       ) {
    WidgetsBinding.instance.addObserver(this);
  }

  static const _preferenceKey = 'openHealth.appLanguage';

  final SharedPreferences _preferences;
  List<Locale> _deviceLocales;
  AppLanguagePreference _preference;

  AppLanguagePreference get preference => _preference;

  AppLanguage get resolvedLanguage =>
      _preference.language ?? resolveDeviceLocales(_deviceLocales);

  Locale get resolvedLocale => resolvedLanguage.locale;

  /// Selects the first supported language in the device's preference order.
  ///
  /// Every Chinese locale maps to the available Simplified Chinese catalog.
  /// Unsupported locales are skipped, and English is the final fallback.
  static AppLanguage resolveDeviceLocales(Iterable<Locale> locales) {
    for (final locale in locales) {
      final language = AppLanguage._match(locale);
      if (language != null) return language;
    }
    return AppLanguage.english;
  }

  Future<void> setPreference(AppLanguagePreference preference) async {
    if (_preference == preference) {
      return;
    }
    final persisted = await _preferences.setString(
      _preferenceKey,
      preference.storageValue,
    );
    if (!persisted) {
      return;
    }
    _preference = preference;
    notifyListeners();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _deviceLocales =
        locales ?? WidgetsBinding.instance.platformDispatcher.locales;
    if (_preference == AppLanguagePreference.system) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Makes the persisted language preference available to settings descendants.
class AppLanguageScope extends InheritedNotifier<AppLanguageController> {
  const AppLanguageScope({
    super.key,
    required AppLanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppLanguageController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    assert(scope != null, 'No AppLanguageScope found in context');
    return scope!.notifier!;
  }
}
