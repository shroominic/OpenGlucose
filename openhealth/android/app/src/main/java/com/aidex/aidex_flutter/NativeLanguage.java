package com.aidex.aidex_flutter;

import java.text.DecimalFormatSymbols;
import java.util.Locale;
import java.util.Map;

/** Mirrors the stored Flutter preference and the resolved language sent to native surfaces. */
enum NativeLanguage {
  ENGLISH("en", Locale.ENGLISH),
  SIMPLIFIED_CHINESE("zh-Hans", Locale.SIMPLIFIED_CHINESE),
  SPANISH("es", Locale.forLanguageTag("es")),
  GERMAN("de", Locale.GERMAN),
  FRENCH("fr", Locale.FRENCH);

  private final String preference;
  final Locale locale;

  NativeLanguage(String preference, Locale locale) {
    this.preference = preference;
    this.locale = locale;
  }

  // Preserve the precision of the validated payload and localize only its display.
  String displayNumber(String value) {
    return value.replace('.', DecimalFormatSymbols.getInstance(locale).getDecimalSeparator());
  }

  private static NativeLanguage matching(String code) {
    for (NativeLanguage language : values()) {
      if (language.locale.getLanguage().equalsIgnoreCase(code)) {
        return language;
      }
    }
    return null;
  }

  static NativeLanguage fromPayload(Map<String, Object> payload) {
    final Object raw = payload.get("languageCode");
    final NativeLanguage match = raw instanceof String ? matching(((String) raw).trim()) : null;
    return match != null ? match : ENGLISH;
  }

  static NativeLanguage resolve(String preference, Locale... deviceLocales) {
    for (NativeLanguage language : values()) {
      if (language.preference.equals(preference)) {
        return language;
      }
    }
    for (Locale locale : deviceLocales) {
      final NativeLanguage match = matching(locale.getLanguage());
      if (match != null) return match;
    }
    return ENGLISH;
  }
}
