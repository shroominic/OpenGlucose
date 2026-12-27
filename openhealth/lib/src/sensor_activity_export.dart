import 'package:cgm_core/cgm_core.dart';

import 'health_chart_reader.dart';
import 'journal/journal_event.dart';
import 'sensor_archive_export.dart';

/// Only use the existing foreground chart and live journal. No permission
/// request, provider query, estimated activity or free text belongs here.
Iterable<SensorActivity> sensorActivities({
  required Iterable<HealthEvent> journal,
  required Iterable<HealthChartEvent> chart,
}) sync* {
  for (final event in journal) {
    if (event.source != DataSource.manual || event is HealthChartEvent) {
      continue;
    }
    final category = JournalKind.of(event);
    if (category == null || category.type != event.type) continue;
    final kind = switch (category) {
      JournalKind.meal => SensorActivityKind.meal,
      JournalKind.exercise => _exerciseKind(event),
      JournalKind.sleep => SensorActivityKind.sleep,
      JournalKind.coffee => SensorActivityKind.coffee,
      JournalKind.mood => SensorActivityKind.mood,
      JournalKind.note => SensorActivityKind.note,
    };
    final payload = event.payload;
    final meal = category == JournalKind.meal && payload is MealPayload
        ? payload
        : null;
    yield (
      kind: kind,
      source: event.source,
      start: event.timestamp,
      end: category.hasInterval ? journalEventEnd(event) : null,
      kcal: meal?.caloriesKcal,
      carbs: meal?.carbsGrams,
      protein: meal?.proteinGrams,
      fat: meal?.fatGrams,
    );
  }
  for (final event in chart) {
    if (event.source == DataSource.manual ||
        event.end.isBefore(event.timestamp)) {
      continue;
    }
    final kind = switch (event.kind) {
      HealthChartKind.sleep => SensorActivityKind.sleep,
      HealthChartKind.workout => SensorActivityKind.exercise,
      HealthChartKind.nutrition => SensorActivityKind.meal,
      HealthChartKind.mindful => SensorActivityKind.mindfulness,
      HealthChartKind.water => SensorActivityKind.water,
      HealthChartKind.caffeine => SensorActivityKind.caffeine,
      _ => null,
    };
    if (kind == null) continue;
    if (kind == SensorActivityKind.sleep) {
      // The chart joins brief awakenings for display. Export the underlying
      // asleep intervals instead, so a gap never turns into sleep.
      for (final sample in event.sleepIntervals) {
        if (sample.start.isBefore(event.timestamp) ||
            sample.end.isAfter(event.end) ||
            !sample.end.isAfter(sample.start)) {
          continue;
        }
        yield (
          kind: kind,
          source: event.source,
          start: sample.start,
          end: sample.end,
          kcal: null,
          carbs: null,
          protein: null,
          fat: null,
        );
      }
      continue;
    }
    // The chart groups quantities without summing them. Omit ambiguous
    // duplicates instead of guessing a meal total or picking one sample.
    double? nutrient(String metric) => kind == SensorActivityKind.meal
        ? event.samples
              .where(
                (s) =>
                    s.metric == metric &&
                    s.start.isAtSameMomentAs(event.timestamp) &&
                    s.end.isAtSameMomentAs(event.end),
              )
              .singleOrNull
              ?.value
        : null;

    yield (
      kind: kind,
      source: event.source,
      start: event.timestamp,
      end: event.end.isAfter(event.timestamp) ? event.end : null,
      kcal: nutrient('calories'),
      carbs: nutrient('carbs'),
      protein: nutrient('protein'),
      fat: nutrient('fat'),
    );
  }
}

SensorActivityKind _exerciseKind(HealthEvent event) {
  if (event.tags.contains('experiment.activity.walk')) {
    return SensorActivityKind.walk;
  }
  if (event.tags.contains('experiment.activity.squats')) {
    return SensorActivityKind.squats;
  }
  if (event.tags.contains('experiment.activity.meditate')) {
    return SensorActivityKind.mindfulness;
  }
  return SensorActivityKind.exercise;
}
