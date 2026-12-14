package com.aidex.aidex_flutter;

import java.time.Instant;
import java.util.HashMap;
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

  public static void main(String[] args) {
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

    final Map<String, Object> restart = LiveReadingPolicy.restartPayload(data);
    check(restart.equals(Map.of("languageCode", "zh")), "no stored reading, trend or detail");
    check(LiveReadingPolicy.remainingMillis(restart, NOW) == 0, "no replay on restart");
    data.put("languageCode", "unexpected");
    check(LiveReadingPolicy.restartPayload(data).equals(Map.of("languageCode", "en")), "fallback");
    System.out.println("Android live notification freshness checks passed.");
  }
}
