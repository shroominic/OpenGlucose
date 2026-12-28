import 'package:cgm_core/cgm_core.dart';
import 'package:openglucose/src/chart_peaks.dart';
import 'package:openglucose/src/dashboard_chart_series.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/fasting/fasting.dart';
import 'package:openglucose/src/journal/journal_event.dart';
import 'package:openglucose/src/live_activity_payload.dart';

/// A second, retrospective screen for review. It uses neither chartRises
/// nor the user's range. A match is agreement on a shape, never proof of food.
List<DateTime> comparisonCrests(List<CgmReading> confirmed) {
  const gap = Duration(minutes: 6);
  const hour = Duration(hours: 1);
  const hold = Duration(minutes: 4);
  final crests = <DateTime>[];
  final smooth = <({DateTime at, double value})>[];
  void review() {
    var start = 0;
    for (var i = 1; i < smooth.length; i++) {
      final top = smooth[i];
      // A local maximum on a three-sample median trace. Retain the first
      // point of a plateau. Require support on either side of the top.
      if (top.value <= smooth[i - 1].value ||
          i + 1 == smooth.length ||
          top.value < smooth[i + 1].value) {
        continue;
      }
      while (start < i && top.at.difference(smooth[start].at) > hour) {
        start++;
      }
      var low = top.value;
      for (var j = start; j < i; j++) {
        if (smooth[j].value < low) low = smooth[j].value;
      }
      if (top.value - low < 15) continue;
      var left = i;
      var right = i;
      while (left > start && smooth[left - 1].value >= low + 10) {
        left--;
      }
      while (right + 1 < smooth.length && smooth[right + 1].value >= low + 10) {
        right++;
      }
      if (smooth[right].at.difference(smooth[left].at) < hold) continue;
      // Count one crest until the trace falls by eight from its running
      // maximum. The falling sample can start the next climb.
      var highest = i;
      while (i + 1 < smooth.length &&
          smooth[highest].value - smooth[i + 1].value < 8) {
        i++;
        if (smooth[i].value > smooth[highest].value) highest = i;
      }
      crests.add(smooth[highest].at);
      start = i + 1;
    }
    smooth.clear();
  }

  for (var i = 1; i + 1 < confirmed.length; i++) {
    final previous = confirmed[i - 1];
    final current = confirmed[i];
    final next = confirmed[i + 1];
    final at = current.recordedAt!;
    final before = at.difference(previous.recordedAt!);
    final after = next.recordedAt!.difference(at);
    if (before <= Duration.zero ||
        after <= Duration.zero ||
        before > gap ||
        after > gap) {
      review();
      continue;
    }
    final values = [previous.valueMgdl, current.valueMgdl, next.valueMgdl]
      ..sort();
    smooth.add((at: at, value: values[1]));
  }
  review();
  return crests;
}

/// Count each maximum once on the full trace, even if it kept moving across
/// a day boundary. Separately check what the live 48-hour estimator saw.
Map<String, int> auditRises(List<CgmReading> readings) {
  const prefs = DisplayPreferences();
  const day = Duration(days: 1);
  final confirmed = readings.where(isConfirmedGlucose).toList();
  final references = comparisonCrests(confirmed);
  final trace = ChartSeries(
    readings: readings,
    preferences: prefs,
    minutes: 0,
    forDisplay: false,
  );
  final notable = chartPeaks(
    trace,
    prefs,
    includeUnfinished: true,
  ).where((p) => isNotableRise(p, prefs)).toList();
  final detections = {for (final p in notable) p.highest.reading.recordedAt!};
  final overlapping = notable
      .where(
        (p) =>
            p.previous != null &&
            p.before.position < p.previous!.highest.position,
      )
      .length;
  var windows = 0;
  var discrepancies = 0;
  var corrections = 0;
  var correctionErrors = 0;
  for (
    var now = readings.last.recordedAt!;
    !now.isBefore(readings.first.recordedAt!);
    now = now.subtract(day)
  ) {
    final history = ChartSeries(
      readings: readings,
      preferences: prefs,
      now: now,
      minutes: FastingStatus.lookback.inMinutes,
      forDisplay: false,
    );
    final questions = chartPeaks(
      history,
      prefs,
      includeUnfinished: true,
    ).where((p) => isNotableRise(p, prefs));
    DateTime? latest;
    for (final peak in questions) {
      final onset = peak.before.reading.recordedAt!;
      if (latest == null || onset.isAfter(latest)) latest = onset;
    }
    FastingStatus status(List<HealthEvent> events) => FastingStatus.from(
      plan: const FastingPlan(enabled: true),
      readings: readings,
      events: events,
      preferences: prefs,
      now: now,
    );
    final estimate = status(const []);
    windows++;
    if (latest != estimate.foodAt) discrepancies++;
    // Simulate the one-tap correction without creating a persistent entry.
    // The next estimate must come from the latest other unanswered rise.
    if (estimate.rise case final rise?) {
      final top = rise.highest.reading.recordedAt!;
      final answer = JournalKind.note.create(start: top, text: 'No meal');
      DateTime? previous;
      for (final peak in questions) {
        if (peak.highest.reading.recordedAt == top) continue;
        final start = peak.before.reading.recordedAt!;
        if (previous == null || start.isAfter(previous)) previous = start;
      }
      corrections++;
      if (status([answer]).foodAt != previous) correctionErrors++;
    }
  }
  final remaining = detections.toList()..sort();
  // Sorted one-to-one pairing avoids crediting two resets for one crest.
  final matched = <DateTime>{};
  final missed = <DateTime>[];
  var cursor = 0;
  const tolerance = Duration(minutes: 15);
  for (final at in references) {
    while (cursor < remaining.length &&
        remaining[cursor].isBefore(at.subtract(tolerance))) {
      cursor++;
    }
    if (cursor < remaining.length &&
        !remaining[cursor].isAfter(at.add(tolerance))) {
      matched.add(remaining[cursor]);
      cursor++;
    } else {
      missed.add(at);
    }
  }
  final extra = notable.where(
    (p) => !matched.contains(p.highest.reading.recordedAt),
  );
  final minor = extra.where(
    (p) => p.sustained && p.highest.value - p.before.value < 15,
  );
  final near = missed.where(
    (at) => detections.any(
      (top) => top.difference(at).abs() <= const Duration(minutes: 30),
    ),
  );
  var isolatedShort = 0;
  var isolatedSparse = 0;
  for (var i = 1; i + 1 < confirmed.length; i++) {
    final top = confirmed[i];
    if (!detections.contains(top.recordedAt)) continue;
    final before = confirmed[i - 1];
    final after = confirmed[i + 1];
    final left = top.recordedAt!.difference(before.recordedAt!);
    final right = after.recordedAt!.difference(top.recordedAt!);
    const step = Duration(minutes: 5);
    if (left > Duration.zero &&
        left <= step &&
        right > Duration.zero &&
        right <= step &&
        top.valueMgdl - before.valueMgdl >= 10 &&
        top.valueMgdl - after.valueMgdl >= 10) {
      if (left + right <= const Duration(minutes: 4)) {
        isolatedShort++;
      } else {
        isolatedSparse++;
      }
    }
  }
  return {
    'windows': windows,
    'timerDisagreements': discrepancies,
    'corrections': corrections,
    'correctionErrors': correctionErrors,
    'reference': references.length,
    'matched': matched.length,
    'referenceOnly': missed.length,
    'nearAnotherTop': near.length,
    'appOnly': extra.length,
    'smallerClimbs': minor.length,
    'isolatedShort': isolatedShort,
    'isolatedSparse': isolatedSparse,
    'overlaps': overlapping,
  };
}
