import 'package:cgm_core/cgm_core.dart';

import '../display_preferences.dart';

/// Apply the chart adjustment before checking for conflicting observations.
/// Trends picks one sample per instant for display. That would hide conflicts
/// from the evidence and coverage checks for a provider request.
List<CgmReading> aiSummaryReadings(
  Iterable<CgmReading> history,
  DisplayPreferences preferences,
  DateTime now,
) {
  final start = now.subtract(AnalyticsTimeframe.last24h.duration);
  final adjusted = history
      .where((reading) {
        final at = reading.recordedAt;
        return at != null &&
            !at.isBefore(start) &&
            at.isBefore(now) &&
            reading.isChartReading(preferences);
      })
      .map((reading) {
        if (!preferences.adjusted) return reading;
        return reading.copyWith(
          valueMgdl: preferences.calibrate(reading.valueMgdl),
        );
      });
  return GlucoseSummary.eligibleReadings(
    adjusted,
    windowStart: start,
    windowEnd: now,
  );
}
