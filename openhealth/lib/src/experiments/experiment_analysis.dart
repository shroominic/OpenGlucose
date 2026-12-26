import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart' show DateUtils;

import '../journal/journal_event.dart';
import '../journal/meal_glucose.dart';

typedef TrialMeals = ({String first, String second});

sealed class TrialAssessment {}

enum TrialIssue implements TrialAssessment {
  missing,
  separateDays,
  waiting,
  overlap,
  sparse,
  sources,
}

class ComparableTrial extends TrialAssessment {
  ComparableTrial(this.first, this.second);

  final MealObservation first;
  final MealObservation second;

  double get difference =>
      second.response.peakDeltaMgdl! - first.response.peakDeltaMgdl!;
  CgmRecordSource get source => first.response.evidence.sources.single;
}

/// Resolve IDs against the current journal on each visit. A deleted event,
/// edited timestamp or new overlapping meal invalidates the old comparison.
TrialAssessment assessTrial(
  MealGlucoseData data,
  List<HealthEvent> journal,
  TrialMeals pair,
) {
  final a = journal.where((e) => e.id == pair.first).singleOrNull;
  final b = journal.where((e) => e.id == pair.second).singleOrNull;
  if (a == null ||
      b == null ||
      !data.isSavedMeal(a, journal) ||
      !data.isSavedMeal(b, journal)) {
    return TrialIssue.missing;
  }
  const policy = MealGlucoseData.policy;
  if (DateUtils.isSameDay(a.timestamp.toLocal(), b.timestamp.toLocal()) ||
      b.timestamp.difference(a.timestamp) <=
          policy.baselineWindow + policy.responseWindow) {
    return TrialIssue.separateDays;
  }
  final first = data.observe(a, journal);
  final second = data.observe(b, journal);
  if (first == null || second == null) return TrialIssue.waiting;
  if (first.overlap || second.overlap) return TrialIssue.overlap;
  if (!first.response.isSufficient ||
      !second.response.isSufficient ||
      !first.response.peakDeltaMgdl!.isFinite ||
      !second.response.peakDeltaMgdl!.isFinite) {
    return TrialIssue.sparse;
  }
  if (first.response.evidence.sources.single !=
      second.response.evidence.sources.single) {
    return TrialIssue.sources;
  }
  return ComparableTrial(first, second);
}

/// Repeat summaries require a named meal in each arm and matching portions
/// where nutrients were logged. A single paired observation needs no name.
List<double> comparableDifferences(
  MealGlucoseData data,
  List<HealthEvent> journal,
  List<TrialMeals> pairs,
  ComparableTrial latest,
) {
  final differences = [latest.difference];
  if (pairs.length < 2) return differences;
  final meals = {for (final event in journal) event.id: event.payload};
  ({String name, double? carbs, double? protein, double? fat, double? kcal})?
  identity(String id) {
    final meal = meals[id];
    if (meal is! MealPayload) return null;
    final name = meal.description?.trim().toLowerCase() ?? '';
    if (name.isEmpty) return null;
    return (
      name: name.replaceAll(RegExp(r'\s+'), ' '),
      carbs: meal.carbsGrams,
      protein: meal.proteinGrams,
      fat: meal.fatGrams,
      kcal: meal.caloriesKcal,
    );
  }

  final first = identity(pairs.first.first);
  final second = identity(pairs.first.second);
  if (first == null || second == null) return differences;
  final used = {pairs.first.first, pairs.first.second};
  for (final pair in pairs.skip(1)) {
    if (used.contains(pair.first) ||
        used.contains(pair.second) ||
        identity(pair.first) != first ||
        identity(pair.second) != second) {
      continue;
    }
    final result = assessTrial(data, journal, pair);
    if (result is ComparableTrial && result.source == latest.source) {
      used.addAll([pair.first, pair.second]);
      differences.add(result.difference);
    }
  }
  return differences;
}

typedef SleepWindow = ({DateTime start, DateTime end});
typedef ReviewedNight = ({
  SleepWindow window,
  List<CgmReading> readings,
  bool dip,
});

/// Inspect completed manual sleep only. Count a wake date once and never
/// count the same samples on two nights if the user logged overlapping sleep.
List<ReviewedNight> reviewSleep(
  MealGlucoseData data,
  List<HealthEvent> journal,
) {
  final cutoff = data.now.subtract(const Duration(days: 14));
  final windows = <SleepWindow>[];
  for (final event in journal) {
    if (event.source != DataSource.manual ||
        JournalKind.of(event) != JournalKind.sleep ||
        event.timestamp.isBefore(cutoff)) {
      continue;
    }
    final end = journalEventEnd(event);
    if (end == null || end.isAfter(data.now)) continue;
    final duration = end.difference(event.timestamp);
    if (duration < const Duration(hours: 3) ||
        duration >= const Duration(days: 1)) {
      continue;
    }
    windows.add((start: event.timestamp, end: end));
  }
  windows.sort((a, b) {
    final longer = b.end
        .difference(b.start)
        .compareTo(a.end.difference(a.start));
    return longer == 0 ? b.end.compareTo(a.end) : longer;
  });
  final nights = <ReviewedNight>[];
  for (final window in windows) {
    if (nights.any(
      (night) =>
          DateUtils.isSameDay(
            night.window.end.toLocal(),
            window.end.toLocal(),
          ) ||
          (!window.start.isAfter(night.window.end) &&
              !window.end.isBefore(night.window.start)),
    )) {
      continue;
    }
    final night = _qualifiedNight(data, window);
    if (night != null) nights.add(night);
  }
  nights.sort((a, b) => b.window.end.compareTo(a.window.end));
  if (nights.isEmpty) return nights;
  final source = nights.first.readings.first.source;
  return nights
      .where((night) => night.readings.first.source == source)
      .toList();
}

ReviewedNight? _qualifiedNight(MealGlucoseData data, SleepWindow window) {
  final samples = data.samplesBetween(window.start, window.end).toList()
    ..sort((a, b) {
      final order = a.recordedAt!.compareTo(b.recordedAt!);
      if (order != 0 || a.isDisplayProvisional == b.isDisplayProvisional) {
        return order;
      }
      // A provisional record interrupts the previous run before a confirmed
      // record at the same instant can start a new one.
      return a.isDisplayProvisional ? -1 : 1;
    });
  final readings = <CgmReading>[];
  final maxGap = MealGlucoseData.policy.maximumGap;
  const maxDipGap = Duration(minutes: 5);
  const minimumRun = Duration(minutes: 10);
  DateTime? previous;
  DateTime? runStart;
  DateTime? belowSince;
  var hasCoverage = false;
  var dip = false;
  for (final reading in samples) {
    if (reading.isDisplayProvisional) {
      runStart = null;
      belowSince = null;
      continue;
    }
    final time = reading.recordedAt!;
    if ((readings.isNotEmpty && reading.source != readings.first.source) ||
        (previous != null && time.isAtSameMomentAs(previous)) ||
        time.difference(previous ?? window.start) > maxGap) {
      return null;
    }
    readings.add(reading);
    // Count a night only if at least one interval could reveal a dip.
    if (previous != null && time.difference(previous) > maxDipGap) {
      runStart = null;
      belowSince = null;
    }
    runStart ??= time;
    if (time.difference(runStart) >= minimumRun) hasCoverage = true;
    if (reading.valueMgdl < data.preferences.targetLowMgdl) {
      belowSince ??= time;
      if (time.difference(belowSince) >= minimumRun) dip = true;
    } else {
      belowSince = null;
    }
    previous = time;
  }
  if (!hasCoverage ||
      previous == null ||
      window.end.difference(previous) > maxGap) {
    return null;
  }
  return (window: window, readings: readings, dip: dip);
}
