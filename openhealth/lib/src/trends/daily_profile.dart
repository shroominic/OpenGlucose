import 'package:cgm_core/cgm_core.dart';

import '../display_preferences.dart';

/// Apply the same presentation adjustment as Now, without changing stored
/// readings. A timestamp contributes once, even after a history replay.
List<CgmReading> trendReadings(
  List<CgmReading> readings,
  DisplayPreferences preferences,
  DateTime now,
) {
  final cutoff = now.subtract(AnalyticsTimeframe.last14d.duration);
  final samples = <int, CgmReading>{};
  for (final reading in readings) {
    final at = reading.recordedAt;
    if (at == null ||
        at.isBefore(cutoff) ||
        at.isAfter(now) ||
        !reading.isChartReading(preferences) ||
        reading.isDisplayProvisional) {
      continue;
    }
    final value = preferences.calibrate(reading.valueMgdl);
    samples.putIfAbsent(
      at.microsecondsSinceEpoch,
      () => value == reading.valueMgdl
          ? reading
          : reading.copyWith(valueMgdl: value),
    );
  }
  return samples.values.toList(growable: false);
}

/// Elapsed intervals between eligible observations in the selected window.
/// Use the profile's half-hour resolution. Neither the sampling rate nor the
/// number of missing readings can be inferred across sessions or outages.
typedef TrendGaps = ({int count, Duration longest});

const trendGapThreshold = Duration(minutes: 30);

TrendGaps? trendGaps(List<CgmReading> window) {
  if (window.length < 2) return null;
  final times = window.map((r) => r.recordedAt!.microsecondsSinceEpoch).toList()
    ..sort();
  var count = 0;
  var longest = 0;
  for (var i = 1; i < times.length; i++) {
    final elapsed = times[i] - times[i - 1];
    if (elapsed < trendGapThreshold.inMicroseconds) continue;
    count++;
    if (elapsed > longest) longest = elapsed;
  }
  if (count == 0) return null;
  return (count: count, longest: Duration(microseconds: longest));
}

/// One half-hour in the daily profile, in mg/dL. A missing bucket stays null.
typedef ProfilePoint = ({
  double p05,
  double p25,
  double median,
  double p75,
  double p95,
});

/// The caller has already checked coverage and selected a window. For a
/// multi-day profile each local date contributes one median per half hour, so
/// a day with a higher sampling rate cannot dominate the profile. For a
/// rolling 24 hours use elapsed time to preserve the order across midnight
/// and daylight saving changes. [includeRollingSpread] adds the distribution
/// of readings within each rolling half hour without changing its median.
List<ProfilePoint?> dailyProfile(
  List<CgmReading> window, {
  required AnalyticsTimeframe timeframe,
  required DateTime now,
  bool includeRollingSpread = false,
}) {
  final buckets = List.generate(48, (_) => <DateTime, List<double>>{});
  final start = now.subtract(timeframe.duration);
  final rolling = timeframe == AnalyticsTimeframe.last24h;
  for (final reading in window) {
    final at = reading.recordedAt!.toLocal();
    final index = rolling
        ? (at.difference(start).inMinutes ~/ 30).clamp(0, 47)
        : at.hour * 2 + at.minute ~/ 30;
    final day = rolling ? start : DateTime(at.year, at.month, at.day);
    (buckets[index][day] ??= []).add(reading.valueMgdl);
  }
  return buckets
      .map((bucket) {
        if (bucket.isEmpty) return null;
        final distribution = rolling && includeRollingSpread
            ? bucket.values.single
            : [
                for (final values in bucket.values)
                  _quantile(values..sort(), 0.5),
              ];
        distribution.sort();
        return (
          p05: _quantile(distribution, 0.05),
          p25: _quantile(distribution, 0.25),
          median: _quantile(distribution, 0.5),
          p75: _quantile(distribution, 0.75),
          p95: _quantile(distribution, 0.95),
        );
      })
      .toList(growable: false);
}

double _quantile(List<double> sorted, double fraction) {
  final index = fraction * (sorted.length - 1);
  final base = sorted[index.floor()];
  return base + (sorted[index.ceil()] - base) * (index - index.floor());
}
