package com.aidex.aidex_flutter;

import java.time.DateTimeException;
import java.time.Duration;
import java.time.Instant;
import java.util.Collections;
import java.util.Map;

/** Validate the current Flutter payload again on delivery to the foreground service. */
final class LiveReadingPolicy {
  private LiveReadingPolicy() {}

  private static final Duration MAX_AGE = Duration.ofMinutes(10);

  // A restarted service has no evidence of a current sensor connection.
  // The language is sufficient to recreate the generic foreground notification.
  static Map<String, Object> restartPayload(Map<String, Object> payload) {
    return Collections.singletonMap(
        "languageCode", NativeLanguage.fromPayload(payload).locale.getLanguage());
  }

  /** Never treat a glucose reading as a public countdown, regardless of language. */
  static Integer validatedWarmupMinutes(Map<String, Object> payload) {
    if (!Boolean.TRUE.equals(payload.get("isWarmup"))
        || !"progress".equals(payload.get("stageCode"))
        || payload.get("recordedAtIso8601") != null
        || !"--".equals(payload.get("lastReadingText"))
        || !("min".equals(payload.get("unitText"))
            || "Min.".equals(payload.get("unitText"))
            || "分钟".equals(payload.get("unitText")))) {
      return null;
    }
    final Object value = payload.get("valueText");
    if (!(value instanceof String)) return null;
    try {
      final int remainingMinutes = Integer.parseInt((String) value);
      return remainingMinutes >= 1 && remainingMinutes <= 180
              && Integer.toString(remainingMinutes).equals(value)
          ? remainingMinutes : null;
    } catch (NumberFormatException ignored) {
      return null;
    }
  }

  /** A zero result means that all glucose, details and trend text must be redacted. */
  static long remainingMillis(Map<String, Object> payload, long nowMillis) {
    if (!"live".equals(payload.get("stageCode"))
        || !Boolean.FALSE.equals(payload.get("isStale"))
        || !Boolean.FALSE.equals(payload.get("isWarmup"))
        || !("mg/dL".equals(payload.get("unitText")) || "mmol/L".equals(payload.get("unitText")))) {
      return 0;
    }
    final Object timestamp = payload.get("recordedAtIso8601");
    final Object value = payload.get("valueText");
    if (!(timestamp instanceof String) || !(value instanceof String)) return 0;
    try {
      final double glucose = Double.parseDouble((String) value);
      if (!Double.isFinite(glucose) || glucose <= 0) return 0;
      final Instant recorded = Instant.parse((String) timestamp);
      final Duration age = Duration.between(recorded, Instant.ofEpochMilli(nowMillis));
      if (age.isNegative() || age.compareTo(MAX_AGE) >= 0) return 0;
      return MAX_AGE.minus(age).toMillis();
    } catch (DateTimeException | NumberFormatException invalid) {
      return 0;
    }
  }
}
