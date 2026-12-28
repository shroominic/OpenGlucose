import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../journal/journal.dart';
import '../journal/meal_glucose.dart';
import 'experiment_analysis.dart';
import 'experiment_reminder.dart';

enum ExperimentKind {
  order,
  walk,
  breakfast,
  meditate,
  squats
  ;

  bool get afterMeal => this == walk || this == meditate;
  bool get beforeMeal => this == squats;
  bool get hasActivity => beforeMeal || afterMeal;

  Duration get plannedDuration => switch (this) {
    walk => const Duration(minutes: 10),
    meditate => const Duration(minutes: 5),
    _ => Duration.zero,
  };

  String get tag => 'experiment.activity.$name';
}

enum ExperimentStep { firstMeal, secondMeal, start, finish, review }

String mealName(HealthEvent? entry) {
  final meal = entry?.payload;
  return meal is MealPayload ? meal.description?.trim() ?? '' : '';
}

String _normalized(HealthEvent? entry) =>
    mealName(entry).toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// A trial references the editable journal. No meal, glucose value or derived
/// measurement is copied into the progress record.
class ExperimentRun {
  const ExperimentRun(
    this.kind, {
    this.first,
    this.second,
    this.started,
    this.activity,
    this.reminderRequested = false,
  });

  final ExperimentKind kind;
  final String? first;
  final String? second;
  final DateTime? started;
  final String? activity;
  final bool reminderRequested;

  ExperimentStep get step {
    if (first == null) return ExperimentStep.firstMeal;
    if (started != null) return ExperimentStep.finish;
    if (kind.beforeMeal && activity == null) return ExperimentStep.start;
    if (second == null) return ExperimentStep.secondMeal;
    if (kind.afterMeal && activity == null) return ExperimentStep.start;
    return ExperimentStep.review;
  }

  TrialMeals get pair => (first: first!, second: second!);

  Map<String, Object?> encode() => {
    'kind': kind.name,
    'a': first,
    'b': second,
    'start': started?.toUtc().toIso8601String(),
    'activity': activity,
    if (reminderRequested) 'reminder': true,
  };

  factory ExperimentRun.decode(Object? raw) {
    final map = raw! as Map<String, dynamic>;
    final kind = ExperimentKind.values.byName(map['kind'] as String);
    final a = map['a'] as String?;
    final b = map['b'] as String?;
    final activity = map['activity'] as String?;
    final reminder = map['reminder'] as bool? ?? false;
    final start = map['start'] == null
        ? null
        : DateTime.parse(map['start'] as String);
    if ([a, b, activity].any((id) => id != null && id.isEmpty) ||
        (b != null && (a == null || a == b)) ||
        (reminder &&
            (!kind.afterMeal ||
                b == null ||
                start != null ||
                activity != null)) ||
        (start != null && (!start.isUtc || activity != null)) ||
        ((start != null || activity != null) &&
            (a == null ||
                !kind.hasActivity ||
                (kind.afterMeal && b == null))) ||
        (kind.beforeMeal && b != null && activity == null)) {
      throw const FormatException('Invalid experiment');
    }
    return ExperimentRun(
      kind,
      first: a,
      second: b,
      started: start,
      activity: activity,
      reminderRequested: reminder,
    );
  }
}

enum MealIssue { time, differentDay, mismatch, activity }

class ExperimentController extends ChangeNotifier {
  ExperimentController(
    this.journal, {
    this.reminder = const ExperimentReminder(),
  }) {
    journal.beforeChange = _beforeChange;
  }
  final JournalController journal;
  final ExperimentReminder reminder;
  bool get supportsReminder => !journal.isSample && reminder.supported;

  Future<bool> _beforeChange(String id) async {
    final run = _current;
    if (run == null || (run.first != id && run.second != id)) return true;
    return cancelReminder();
  }

  Future<bool> cancelReminder() async {
    if (!supportsReminder || _current?.reminderRequested != true) return true;
    try {
      await reminder.cancel();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool ready = false;
  bool failed = false;
  bool _loading = false;
  bool _committing = false;
  bool _closed = false;
  ExperimentRun? _current;
  List<ExperimentRun> _history = const [];
  ExperimentRun? get current => _current;
  List<ExperimentRun> get history => _history;
  HealthEvent? entry(String? id) =>
      id == null ? null : journal.events.where((e) => e.id == id).firstOrNull;

  Future<void> load() async {
    if (_loading || !journal.ready || ready || _closed) return;
    _loading = true;
    try {
      final encoded = await journal.readExperiments();
      if (encoded != null) {
        final state = jsonDecode(encoded) as Map<String, dynamic>;
        if (state['version'] != 1) throw const FormatException();
        final past = (state['past'] as List<dynamic>)
            .map(ExperimentRun.decode)
            .toList();
        if (past.any((run) => run.step != ExperimentStep.review)) {
          throw const FormatException();
        }
        _current = state['active'] == null
            ? null
            : ExperimentRun.decode(state['active']);
        _history = List.unmodifiable(past);
      }
      ready = true;
      failed = false;
    } catch (_) {
      // Do not overwrite unreadable progress, or leak SQLite details.
      failed = true;
    } finally {
      _loading = false;
      if (!_closed) notifyListeners();
    }
  }

  Future<bool> _commit(
    ExperimentRun? next, {
    HealthEvent? event,
    List<ExperimentRun>? past,
  }) async {
    if (!ready || _closed || journal.busy || _committing) return false;
    _committing = true;
    try {
      final history = past ?? _history;
      final saved = await journal.saveExperiment(
        jsonEncode({
          'version': 1,
          'active': next?.encode(),
          'past': history.map((run) => run.encode()).toList(),
        }),
        entry: event,
      );
      if (!saved || _closed) return false;
      _current = next;
      _history = List.unmodifiable(history);
      notifyListeners();
      return true;
    } finally {
      _committing = false;
    }
  }

  List<HealthEvent> mealsBefore(DateTime now) => journal.events
      .where(
        (e) =>
            e.source == DataSource.manual &&
            JournalKind.of(e) == JournalKind.meal &&
            canFollow(e.timestamp, now),
      )
      .toList();

  bool sufficient(HealthEvent meal, MealGlucoseData data) {
    final observed = data.observe(meal, journal.events);
    return observed != null &&
        !observed.overlap &&
        observed.response.isSufficient;
  }

  HealthEvent? repeatedMeal(DateTime now, {MealGlucoseData? data}) {
    final seen = <String, HealthEvent>{};
    for (final e in mealsBefore(now)) {
      final name = _normalized(e);
      if (name.isEmpty) continue;
      final previous = seen[name];
      if (previous != null && canFollow(e.timestamp, previous.timestamp)) {
        if (data == null || sufficient(previous, data)) return previous;
        seen[name] = e;
      }
      seen.putIfAbsent(name, () => e);
    }
    return null;
  }

  static bool canFollow(DateTime first, DateTime second) =>
      !DateUtils.isSameDay(first.toLocal(), second.toLocal()) &&
      second.difference(first) >
          MealGlucoseData.policy.baselineWindow +
              MealGlucoseData.policy.responseWindow;

  Future<bool> begin(
    ExperimentKind kind,
    DateTime now, {
    HealthEvent? previous,
  }) async {
    if (_current != null ||
        (previous != null && !mealsBefore(now).contains(previous))) {
      return false;
    }
    return _commit(ExperimentRun(kind, first: previous?.id));
  }

  MealIssue? checkMeal(HealthEvent event, DateTime now) {
    final run = _current!;
    if (event.timestamp.isAfter(now)) return MealIssue.time;
    if (run.step == ExperimentStep.firstMeal) return null;
    return _checkSecond(run, event);
  }

  MealIssue? _checkSecond(ExperimentRun run, HealthEvent event) {
    final a = entry(run.first);
    if (a == null || !canFollow(a.timestamp, event.timestamp)) {
      return MealIssue.differentDay;
    }
    final x = _normalized(a);
    final y = _normalized(event);
    final original = a.payload;
    final other = event.payload;
    if (run.kind != ExperimentKind.breakfast &&
        original is MealPayload &&
        other is MealPayload) {
      bool conflict(double? a, double? b) => a != null && b != null && a != b;
      if (conflict(original.carbsGrams, other.carbsGrams) ||
          conflict(original.fatGrams, other.fatGrams) ||
          conflict(original.proteinGrams, other.proteinGrams) ||
          conflict(original.caloriesKcal, other.caloriesKcal)) {
        return MealIssue.mismatch;
      }
    }
    if (x.isNotEmpty &&
        (run.kind == ExperimentKind.breakfast ? y == x || y.isEmpty : y != x)) {
      return MealIssue.mismatch;
    }
    if (run.kind.beforeMeal) {
      final workout = entry(run.activity);
      final end = workout == null ? null : journalEventEnd(workout);
      if (end == null ||
          event.timestamp.isBefore(end) ||
          event.timestamp.difference(end) > const Duration(minutes: 30)) {
        return MealIssue.activity;
      }
    }
    return null;
  }

  Future<bool> saveMeal(
    HealthEvent event,
    DateTime now, {
    String? reminderBody,
  }) async {
    final run = _current;
    if (run == null ||
        (run.step != ExperimentStep.firstMeal &&
            run.step != ExperimentStep.secondMeal) ||
        JournalKind.of(event) != JournalKind.meal ||
        !intact(run) ||
        checkMeal(event, now) != null) {
      return false;
    }
    final requested =
        reminderBody != null &&
        supportsReminder &&
        run.kind.afterMeal &&
        run.first != null;
    final saved = await _commit(
      run.first == null
          ? ExperimentRun(run.kind, first: event.id)
          : ExperimentRun(
              run.kind,
              first: run.first,
              second: event.id,
              activity: run.activity,
              reminderRequested: requested,
            ),
      event: event,
    );
    if (saved && requested) {
      // Commit the intent first. A crash before the OS accepts the alarm
      // leaves a safe, idempotent cancellation on resume.
      final ok = await reminder.schedule(
        at: event.timestamp.add(const Duration(minutes: 20)),
        body: reminderBody,
      );
      if (!ok && !_closed && _current?.second == event.id) {
        await _commit(
          ExperimentRun(run.kind, first: run.first, second: event.id),
        );
        reminderFailed = true;
      }
    }
    return saved;
  }

  bool reminderFailed = false;

  bool activityInTime(ExperimentRun run, DateTime now) {
    if (run.started?.isAfter(now) ?? false) return false;
    if (run.kind.beforeMeal) {
      final a = entry(run.first);
      return a != null &&
          canFollow(a.timestamp, now) &&
          (run.started == null ||
              now.difference(run.started!) <= const Duration(minutes: 30));
    }
    final meal = entry(run.second);
    // Reserve time for the entire activity before showing Start. For a live
    // or saved activity, check its actual end instead.
    final end = run.step == ExperimentStep.start
        ? now.add(run.kind.plannedDuration)
        : now;
    return meal != null &&
        !(run.started ?? now).isBefore(meal.timestamp) &&
        end.difference(meal.timestamp) <= MealGlucoseData.policy.responseWindow;
  }

  Future<bool> start(DateTime now) async {
    final run = _current;
    if (run == null ||
        run.step != ExperimentStep.start ||
        !intact(run) ||
        !activityInTime(run, now)) {
      return false;
    }
    return _commit(
      ExperimentRun(
        run.kind,
        first: run.first,
        second: run.second,
        started: now.toUtc(),
      ),
    );
  }

  static const liveId = 'experiment-live';
  HealthEvent? marker(DateTime now) {
    final run = _current;
    if (run == null ||
        run.started == null ||
        !intact(run) ||
        !activityInTime(run, now)) {
      return null;
    }
    return HealthEvent(
      id: liveId,
      timestamp: run.started!,
      type: HealthEventType.exercise,
      tags: [run.kind.tag],
      payload: ExercisePayload(duration: now.difference(run.started!)),
    );
  }

  Future<bool> finish(DateTime now) async {
    final live = marker(now);
    if (live == null || now.difference(live.timestamp).inMilliseconds <= 0) {
      return false;
    }
    final run = _current!;
    final event = live.copyWith(id: newJournalEventId());
    return _commit(
      ExperimentRun(
        run.kind,
        first: run.first,
        second: run.second,
        activity: event.id,
      ),
      event: event,
    );
  }

  bool intact(ExperimentRun run) {
    for (final id in [run.first, run.second]) {
      if (id == null) continue;
      final meal = entry(id);
      if (meal == null ||
          meal.source != DataSource.manual ||
          JournalKind.of(meal) != JournalKind.meal) {
        return false;
      }
    }
    if (run.activity != null) {
      final event = entry(run.activity);
      if (event == null || !event.tags.contains(run.kind.tag)) return false;
      final end = journalEventEnd(event);
      if (end == null) return false;
      if (run.kind.afterMeal &&
          (event.timestamp.isBefore(entry(run.second)!.timestamp) ||
              !activityInTime(run, end))) {
        return false;
      }
    }
    if (run.second != null && _checkSecond(run, entry(run.second)!) != null) {
      return false;
    }
    return true;
  }

  // Always display the actual interval. Only pool timed trials which were
  // completed within a minute of the chosen duration.
  bool _onPlan(ExperimentRun run) {
    if (!run.kind.afterMeal) return true;
    final event = entry(run.activity);
    if (event == null) return false;
    final duration = journalEventEnd(event)?.difference(event.timestamp);
    return duration != null &&
        (duration - run.kind.plannedDuration).abs() <=
            const Duration(minutes: 1);
  }

  List<TrialMeals> pairsFor(ExperimentRun selected) => [
    selected.pair,
    if (_onPlan(selected))
      for (final past in _history)
        if (past != selected &&
            past.kind == selected.kind &&
            intact(past) &&
            _onPlan(past))
          past.pair,
  ];

  Future<bool> stop() => _commit(null);
  Future<bool> archive({bool repeat = false}) async {
    final run = _current;
    if (run == null || run.step != ExperimentStep.review || !intact(run)) {
      return false;
    }
    return _commit(
      repeat ? ExperimentRun(run.kind) : null,
      past: [run, ..._history],
    );
  }

  Future<bool> retrySecond() async {
    final run = _current;
    if (run == null || run.first == null || entry(run.first) == null) {
      return false;
    }
    return _commit(ExperimentRun(run.kind, first: run.first));
  }

  Future<bool> forget(ExperimentRun run) =>
      _commit(_current, past: _history.where((e) => e != run).toList());

  @override
  void dispose() {
    journal.beforeChange = null;
    _closed = true;
    super.dispose();
  }
}
