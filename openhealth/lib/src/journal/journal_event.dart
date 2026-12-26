import 'dart:math';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../health_chart_reader.dart';
import '../glance_theme.dart';
import '../health_chart_presentation.dart';

enum JournalKind {
  meal(HealthEventType.meal, Icons.restaurant_rounded),
  exercise(HealthEventType.exercise, Icons.directions_run_rounded),
  sleep(HealthEventType.custom, Icons.bedtime_outlined),
  coffee(HealthEventType.meal, Icons.coffee_outlined),
  mood(HealthEventType.note, Icons.favorite_border_rounded),
  note(HealthEventType.note, Icons.edit_outlined)
  ;

  const JournalKind(this.type, this.icon);

  final HealthEventType type;
  final IconData icon;

  bool get hasInterval => this == exercise || this == sleep;
  bool get hasText => this == note || this == mood;

  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      meal => l10n.journalMeal,
      exercise => l10n.journalExercise,
      sleep => l10n.journalSleep,
      coffee => l10n.journalCoffee,
      mood => l10n.journalMood,
      note => l10n.journalNote,
    };
  }

  Color? color(BuildContext context) => switch (this) {
    meal || coffee => GlanceColors.food(context),
    exercise => GlanceColors.exercise(context),
    sleep => GlanceColors.sleep(context),
    _ => null,
  };

  static JournalKind? of(HealthEvent event) {
    if (event.tags.contains(_sleepTag)) return sleep;
    if (event.tags.contains(_coffeeTag)) return coffee;
    if (event.tags.contains(_moodTag)) return mood;
    return switch (event.type) {
      HealthEventType.exercise => exercise,
      HealthEventType.meal => meal,
      HealthEventType.note => note,
      _ => null,
    };
  }

  /// A new id is independent of the event time, sensor, and device.
  HealthEvent create({
    required DateTime start,
    DateTime? end,
    String? text,
    String? id,
  }) {
    if (hasInterval && (end == null || !end.isAfter(start))) {
      throw ArgumentError('An interval requires a later end.');
    }
    if (hasText && (text == null || text.trim().isEmpty)) {
      throw ArgumentError('A note must contain text.');
    }
    return HealthEvent(
      id: id ?? newJournalEventId(),
      timestamp: start.toUtc(),
      type: type,
      payload: switch (this) {
        exercise => ExercisePayload(duration: end!.difference(start)),
        note || mood => NotePayload(text: text!.trim()),
        _ => null,
      },
      tags: switch (this) {
        coffee => const [_coffeeTag],
        mood => const [_moodTag],
        sleep => [_sleepTag, '$_endPrefix${end!.toUtc().toIso8601String()}'],
        _ => const [],
      },
    );
  }
}

// Manual sleep uses one id-addressable event. The imported SleepSample store
// is append-only and has no per-record identifier for editing or deletion.
const _sleepTag = 'journal.sleep';
const _coffeeTag = 'journal.coffee';
const _moodTag = 'journal.mood';
const _endPrefix = 'journal.end:';
const favoriteMealTag = 'journal.meal.favorite';

String newJournalEventId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

DateTime? journalEventEnd(HealthEvent event) {
  if (event is HealthChartEvent) {
    return event.end.isAfter(event.timestamp) ? event.end : null;
  }
  final payload = event.payload;
  if (payload is ExercisePayload && payload.duration != null) {
    final duration = payload.duration!;
    return duration > Duration.zero ? event.timestamp.add(duration) : null;
  }
  if (JournalKind.of(event) != JournalKind.sleep) return null;
  for (final tag in event.tags) {
    if (tag.startsWith(_endPrefix)) {
      final end = DateTime.tryParse(tag.substring(_endPrefix.length));
      if (end != null && end.isUtc && end.isAfter(event.timestamp)) return end;
    }
  }
  return null;
}

IconData journalEventIcon(HealthEvent event) {
  if (event is HealthChartEvent) return event.kind.icon;
  if (event.tags.contains('experiment.activity.walk')) {
    return Icons.directions_walk_rounded;
  }
  if (event.tags.contains('experiment.activity.meditate')) {
    return Icons.self_improvement_rounded;
  }
  if (event.tags.contains('experiment.activity.squats')) {
    return Icons.fitness_center_rounded;
  }
  return JournalKind.of(event)?.icon ?? Icons.event_outlined;
}

String journalEventLabel(BuildContext context, HealthEvent event) {
  if (event is HealthChartEvent) return event.label(context);
  final l = context.l10n;
  if (event.tags.contains('experiment.activity.walk')) return l.expWalking;
  if (event.tags.contains('experiment.activity.meditate')) {
    return l.expMindfulness;
  }
  if (event.tags.contains('experiment.activity.squats')) return l.expSquatting;
  return JournalKind.of(event)?.label(context) ?? l.journalEvent;
}

Color? journalEventColor(BuildContext context, HealthEvent event) =>
    event is HealthChartEvent
    ? event.kind.color(context)
    : JournalKind.of(event)?.color(context);
