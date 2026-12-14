package com.aidex.aidex_flutter;

import android.content.Context;
import android.content.res.Configuration;
import android.os.LocaleList;

import java.util.Locale;

/** Localize a native surface without changing the process or device locale. */
final class NativeStrings {
  private NativeStrings() {}

  static NativeLanguage preferredLanguage(Context context) {
    final String preference = context
        .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        .getString("flutter.openHealth.appLanguage", null);
    final LocaleList locales = context.getResources().getConfiguration().getLocales();
    final Locale[] devices = new Locale[locales.size()];
    for (int i = 0; i < devices.length; i++) {
      devices[i] = locales.get(i);
    }
    return NativeLanguage.resolve(preference, devices);
  }

  static Context inLanguage(Context context, NativeLanguage language) {
    final Configuration config = new Configuration(context.getResources().getConfiguration());
    config.setLocale(language.locale);
    return context.createConfigurationContext(config);
  }
}
