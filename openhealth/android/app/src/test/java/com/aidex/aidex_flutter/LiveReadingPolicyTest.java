package com.aidex.aidex_flutter;

import java.time.Instant;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/** Dependency-free Java 17 checks run by make build-android. */
public final class LiveReadingPolicyTest {
  private static final long NOW = Instant.parse("2026-01-01T00:10:00Z").toEpochMilli();

  private static Map<String, Object> sample() {
    final Map<String, Object> payload = new HashMap<>();
    payload.put("languageCode", "zh");
    payload.put("stageCode", "live");
    payload.put("valueText", "100");
    payload.put("unitText", "mg/dL");
    payload.put("recordedAtIso8601", "2026-01-01T00:05:00.000Z");
    payload.put("isStale", false);
    payload.put("isWarmup", false);
    payload.put("trendSymbol", "↑");
    payload.put("detailText", "fixture");
    return payload;
  }

  private static void check(boolean condition, String label) {
    if (!condition) throw new AssertionError(label);
  }

  private static void expectRedacted(String key, Object replacement) {
    final Map<String, Object> data = sample();
    data.put(key, replacement);
    check(LiveReadingPolicy.remainingMillis(data, NOW) == 0, "expected redaction of " + key);
  }

  private static void checkLanguages() {
    final Locale unsupported = Locale.forLanguageTag("ja-JP");
    final Locale spanish = Locale.forLanguageTag("es-MX");
    check(NativeLanguage.resolve(null) == NativeLanguage.ENGLISH, "empty locale list");
    check(NativeLanguage.resolve("system", unsupported) == NativeLanguage.ENGLISH, "fallback");
    check(
        NativeLanguage.resolve("system", unsupported, spanish, Locale.CANADA_FRENCH)
            == NativeLanguage.SPANISH,
        "first supported device language");
    check(
        NativeLanguage.resolve("unknown", Locale.TAIWAN) == NativeLanguage.SIMPLIFIED_CHINESE,
        "unknown preference follows the device, including all Chinese locales");
    check(
        NativeLanguage.resolve(null, Locale.CANADA_FRENCH, Locale.GERMANY) == NativeLanguage.FRENCH,
        "regional French");
    check(
        NativeLanguage.resolve(null, Locale.forLanguageTag("de-AT")) == NativeLanguage.GERMAN,
        "regional German");
    for (String code : new String[] {"en", "zh", "es", "de", "fr"}) {
      final String preference = code.equals("zh") ? "zh-Hans" : code;
      final Locale device = code.equals("en") ? Locale.FRANCE : Locale.ENGLISH;
      check(
          NativeLanguage.resolve(preference, device).locale.getLanguage().equals(code),
          "manual preference " + preference);
      final Map<String, Object> data = sample();
      data.put("languageCode", code);
      final String decimal = code.equals("en") || code.equals("zh") ? "+0.7" : "+0,7";
      check(NativeLanguage.fromPayload(data).displayNumber("+0.7").equals(decimal),
          "localized delta " + code);
      final Map<String, Object> restart = LiveReadingPolicy.restartPayload(data);
      check(restart.equals(Map.of("languageCode", code)), "store only language " + code);
      check(LiveReadingPolicy.remainingMillis(restart, NOW) == 0, "no replay on restart " + code);
    }
    for (Object invalid : new Object[] {null, false, 42, "", "unexpected", "fr-payload"}) {
      final Map<String, Object> data = sample();
      data.put("languageCode", invalid);
      check(
          LiveReadingPolicy.restartPayload(data).equals(Map.of("languageCode", "en")),
          "unrecognized payload language must not be persisted");
    }
  }

  private static void checkPublicCountdown() {
    final Map<String, Object> warmup = new HashMap<>();
    warmup.put("isWarmup", true);
    warmup.put("stageCode", "progress");
    warmup.put("valueText", "42");
    warmup.put("unitText", "Min.");
    warmup.put("lastReadingText", "--");
    check(Integer.valueOf(42).equals(LiveReadingPolicy.validatedWarmupMinutes(warmup)),
        "localized minutes");
    for (String value : new String[] {"0", "+42", "042", "181", "4.2"}) {
      final Map<String, Object> malformed = new HashMap<>(warmup);
      malformed.put("valueText", value);
      check(LiveReadingPolicy.validatedWarmupMinutes(malformed) == null, "invalid minute value");
    }
    for (Map.Entry<String, ?> change : Map.of(
        "isWarmup", false, "stageCode", "live", "unitText", "mg/dL",
        "recordedAtIso8601", "2026-01-01T00:05:00Z", "lastReadingText", "12:00").entrySet()) {
      final Map<String, Object> invalid = new HashMap<>(warmup);
      invalid.put(change.getKey(), change.getValue());
      check(LiveReadingPolicy.validatedWarmupMinutes(invalid) == null,
          "redact contradictory countdown " + change.getKey());
    }
  }

  public static void main(String[] args) {
    checkPublicCountdown();
    final Map<String, Object> data = sample();
    check(LiveReadingPolicy.remainingMillis(data, NOW) == 300_000, "age at delayed delivery");
    check(LiveReadingPolicy.remainingMillis(data, NOW + 299_999) == 1, "before expiry");
    check(LiveReadingPolicy.remainingMillis(data, NOW + 300_000) == 0, "at expiry");
    check(LiveReadingPolicy.remainingMillis(data, NOW + 300_001) == 0, "after expiry");
    data.put("recordedAtIso8601", "2026-01-01T00:09:59.999999Z");
    data.put("valueText", "5.6");
    data.put("unitText", "mmol/L");
    check(LiveReadingPolicy.remainingMillis(data, NOW) == 599_999, "Dart microseconds");
    data.put("recordedAtIso8601", "2026-01-01T00:10:00Z");
    check(LiveReadingPolicy.remainingMillis(data, NOW) == 600_000, "whole-second timestamp");

    expectRedacted("recordedAtIso8601", null);
    expectRedacted("recordedAtIso8601", "bad timestamp");
    expectRedacted("recordedAtIso8601", "2026-01-01T00:10:00.000001Z");
    expectRedacted("isStale", true);
    expectRedacted("isStale", null);
    expectRedacted("isWarmup", true);
    expectRedacted("stageCode", "progress");
    expectRedacted("unitText", "min");
    expectRedacted("valueText", "--");
    expectRedacted("valueText", "NaN");
    expectRedacted("valueText", "Infinity");
    expectRedacted("valueText", "0");

    checkLanguages();
    System.out.println("Android live notification freshness and language checks passed.");
  }
}
