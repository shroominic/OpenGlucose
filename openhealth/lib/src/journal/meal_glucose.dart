import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../display_preferences.dart';
import 'journal_event.dart';

/// Only the samples accepted by the same calculation as the journal card.
typedef MealObservation = ({
  MealResponse response,
  List<CgmReading> postMeal,
  bool overlap,
});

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

  static const policy = MealResponsePolicy(
    minimumBaselineReadings: 3,
    minimumPostMealReadings: 9,
    minimumCoverage: .75,
    maximumGap: Duration(minutes: 15),
  );

  /// Keep provisional samples flagged so that coverage policies can exclude
  /// them and record the exclusion. Never change the underlying readings.
  Iterable<CgmReading> samplesBetween(DateTime start, DateTime end) sync* {
    for (final reading in readings) {
      final time = reading.recordedAt;
      if (time == null ||
          time.isBefore(start) ||
          time.isAfter(end) ||
          time.isAfter(now) ||
          !reading.isChartReading(preferences)) {
        continue;
      }
      yield preferences.adjusted
          ? reading.copyWith(
              valueMgdl: preferences.calibrate(reading.valueMgdl),
            )
          : reading;
    }
  }

  bool isSavedMeal(HealthEvent meal, List<HealthEvent> journal) =>
      meal.source == DataSource.manual &&
      JournalKind.of(meal) == JournalKind.meal &&
      meal.id.trim().isNotEmpty &&
      !meal.timestamp.isAfter(now) &&
      journal.contains(meal);

  /// Run only on demand, never for a scrolling list.
  MealObservation? observe(HealthEvent meal, List<HealthEvent> journal) {
    if (!isSavedMeal(meal, journal)) return null;
    final start = meal.timestamp.subtract(policy.baselineWindow);
    final end = meal.timestamp.add(policy.responseWindow);
    if (now.isBefore(end)) return null;
    final samples = [
      for (final (index, reading) in samplesBetween(start, end).indexed)
        IdentifiedGlucoseReading(
          // An in-memory position identifies this input, including duplicate
          // timestamps. Neither the IDs nor the calculation are persisted.
          id: 'sample-$index',
          reading: reading,
        ),
    ];
    final response = MealResponseAnalytics.analyze(
      events: [meal],
      readings: samples,
      policy: policy,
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
    final byId = {for (final sample in samples) sample.id: sample.reading};
    return (
      response: response,
      postMeal: [
        for (final id in response.evidence.postMealSampleIds) byId[id]!,
      ],
      overlap: overlap,
    );
  }

  Widget? detailsFor(HealthEvent meal, List<HealthEvent> journal) {
    final result = observe(meal, journal);
    if (result == null && !isSavedMeal(meal, journal)) return null;
    return _MealGlucoseCard(
      preferences: preferences,
      response: result?.response,
      overlap: result?.overlap ?? false,
    );
  }
}

extension MealDisplay on DisplayPreferences {
  String mealValue(
    BuildContext context,
    double mgdl, {
    bool signed = false,
    bool showUnit = true,
  }) {
    final magnitude = formatDisplayValue(unit.convertFromMgdl(mgdl.abs()));
    final prefix = double.parse(magnitude) == 0
        ? ''
        : mgdl < 0
        ? '−'
        : signed
        ? '+'
        : '';
    return '$prefix${context.localizeDecimal(magnitude)}${showUnit ? ' ${unit.label}' : ''}';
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
              preferences.mealValue(context, result.baselineMgdl!),
            ),
            metric(
              l.mealGlucosePeak,
              preferences.mealValue(context, result.peakMgdl!),
            ),
            metric(
              l.mealGlucoseChange,
              preferences.mealValue(
                context,
                result.peakDeltaMgdl!,
                signed: true,
              ),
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
