import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../display_preferences.dart';
import 'journal_event.dart';

/// The same single-session snapshot the user can inspect in Now. This never
/// opens the archive or requests provider data to resolve a logged meal.
class MealGlucoseData {
  const MealGlucoseData({
    required this.readings,
    required this.preferences,
    required this.now,
  });

  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final DateTime now;

  static const _policy = MealResponsePolicy(
    minimumBaselineReadings: 3,
    minimumPostMealReadings: 9,
    minimumCoverage: .75,
    maximumGap: Duration(minutes: 15),
  );

  /// Run only when a saved meal is opened, never for a scrolling list.
  Widget? detailsFor(HealthEvent meal, List<HealthEvent> journal) {
    if (meal.source != DataSource.manual ||
        JournalKind.of(meal) != JournalKind.meal ||
        meal.id.trim().isEmpty ||
        meal.timestamp.isAfter(now) ||
        !journal.contains(meal)) {
      return null;
    }
    final start = meal.timestamp.subtract(_policy.baselineWindow);
    final end = meal.timestamp.add(_policy.responseWindow);
    if (now.isBefore(end)) {
      return _MealGlucoseCard(preferences: preferences);
    }

    final samples = <IdentifiedGlucoseReading>[];
    for (final (index, reading) in readings.indexed) {
      final time = reading.recordedAt;
      if (time == null ||
          time.isBefore(start) ||
          time.isAfter(end) ||
          !reading.isChartReading(preferences)) {
        continue;
      }
      samples.add(
        IdentifiedGlucoseReading(
          // An in-memory position identifies this input, including duplicate
          // timestamps. Neither the IDs nor the calculation are persisted.
          id: 'sample-$index',
          reading: preferences.adjusted
              ? reading.copyWith(
                  valueMgdl: preferences.calibrate(reading.valueMgdl),
                )
              : reading,
        ),
      );
    }
    final response = MealResponseAnalytics.analyze(
      events: [meal],
      readings: samples,
      policy: _policy,
      now: now,
    ).responses.single;
    final overlap = journal.any(
      (other) =>
          other.id != meal.id &&
          other.source == DataSource.manual &&
          JournalKind.of(other) == JournalKind.meal &&
          !other.timestamp.isBefore(start) &&
          !other.timestamp.isAfter(end),
    );
    return _MealGlucoseCard(
      preferences: preferences,
      response: response,
      overlap: overlap,
    );
  }
}

class _MealGlucoseCard extends StatelessWidget {
  const _MealGlucoseCard({
    required this.preferences,
    this.response,
    this.overlap = false,
  });

  final DisplayPreferences preferences;
  final MealResponse? response;
  final bool overlap;

  String _value(BuildContext context, double mgdl, {bool signed = false}) {
    final unit = preferences.unit;
    final magnitude = preferences.formatDisplayValue(
      unit.convertFromMgdl(mgdl.abs()),
    );
    final prefix = !signed || double.parse(magnitude) == 0
        ? ''
        : mgdl < 0
        ? '−'
        : '+';
    return '$prefix${context.localizeDecimal(magnitude)} ${unit.label}';
  }

  String _peakTime(BuildContext context, MealResponse result) {
    final meal = result.mealAt.toLocal();
    final peak = result.mealAt.add(result.timeToPeak!).toLocal();
    final time = TimeOfDay.fromDateTime(peak).format(context);
    if (DateUtils.isSameDay(meal, peak)) return time;
    return '${MaterialLocalizations.of(context).formatShortDate(peak)} · $time';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final result = response;
    Widget metric(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Wrap(
        spacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(value, style: theme.textTheme.titleSmall),
        ],
      ),
    );

    return Container(
      key: const ValueKey('meal-glucose'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.mealGlucoseTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          if (result == null)
            Text(l.mealGlucoseWaiting)
          else if (!result.isSufficient)
            Text(l.mealGlucoseInsufficient)
          else ...[
            Text(
              [
                l.readingCount(result.evidence.readingCount),
                if (preferences.adjusted) l.trendsAdjusted,
              ].join(' · '),
              style: muted,
            ),
            const SizedBox(height: 8),
            metric(
              l.mealGlucoseBaseline,
              _value(context, result.baselineMgdl!),
            ),
            metric(l.mealGlucosePeak, _value(context, result.peakMgdl!)),
            metric(
              l.mealGlucoseChange,
              _value(context, result.peakDeltaMgdl!, signed: true),
            ),
            metric(l.mealGlucoseAtPeak, _peakTime(context, result)),
            const SizedBox(height: 8),
            if (overlap) Text(l.mealGlucoseOverlap, style: muted),
            Text(l.mealGlucoseCaveat, style: muted),
          ],
        ],
      ),
    );
  }
}
