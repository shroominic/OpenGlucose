import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';

import '../chart_peaks.dart';
import '../dashboard_chart_series.dart';
import '../display_preferences.dart';
import '../health_chart_reader.dart';
import '../journal/journal_event.dart';

typedef EatingWindow = ({DateTime start, DateTime end});

/// A daily eating window in local wall-clock time. Off until the user sets it.
@immutable
class FastingPlan {
  const FastingPlan({this.enabled = false, this.opens = 720, this.hours = 8});

  final bool enabled;

  /// Minutes after local midnight.
  final int opens;

  /// Length of the eating window.
  final int hours;

  static const List<int> choices = [12, 10, 8, 6];

  Duration get goal => Duration(hours: 24 - hours);

  FastingPlan copyWith({bool? enabled, int? opens, int? hours}) => FastingPlan(
    enabled: enabled ?? this.enabled,
    opens: opens ?? this.opens,
    hours: hours ?? this.hours,
  );

  factory FastingPlan.decode(Object? raw) {
    if (raw is! String) return const FastingPlan();
    try {
      final data = jsonDecode(raw);
      if (data case {
        'enabled': final bool enabled,
        'opens': final int opens,
        'hours': final int hours,
      } when opens >= 0 && opens < 1440 && choices.contains(hours)) {
        return FastingPlan(enabled: enabled, opens: opens, hours: hours);
      }
    } on FormatException {
      // An unreadable plan stays off. Never guess when someone fasts.
    }
    return const FastingPlan();
  }

  String encode() =>
      jsonEncode({'enabled': enabled, 'opens': opens, 'hours': hours});

  /// The window that opens on the local calendar day of [day]. Calendar
  /// arithmetic keeps the chosen clock time across daylight-saving changes.
  EatingWindow windowOn(DateTime day, [int offset = 0]) {
    final d = day.toLocal();
    return (
      start: DateTime(d.year, d.month, d.day + offset, 0, opens),
      end: DateTime(d.year, d.month, d.day + offset, 0, opens + hours * 60),
    );
  }

  /// Windows that overlap a time range, oldest first.
  List<EatingWindow> windowsBetween(DateTime from, DateTime to) {
    final result = <EatingWindow>[];
    for (var offset = -1; ; offset++) {
      final window = windowOn(from, offset);
      if (!window.start.isBefore(to)) return result;
      if (window.end.isAfter(from)) result.add(window);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FastingPlan &&
      other.enabled == enabled &&
      other.opens == opens &&
      other.hours == hours;

  @override
  int get hashCode => Object.hash(enabled, opens, hours);
}

/// How much of the body's energy typically comes from fat after this long
/// without food. Time decides the level. Glucose cannot measure it.
enum FatBurning {
  low,
  rising,
  higher
  ;

  static FatBurning after(Duration elapsed) => elapsed.inHours < 4
      ? low
      : elapsed.inHours < 12
      ? rising
      : higher;
}

/// What the journal and the current sensor say about the last food.
@immutable
class FastingStatus {
  const FastingStatus({
    required this.now,
    required this.plan,
    this.foodAt,
    this.rise,
    this.estimated = false,
    this.missingReadings = false,
    this.belowRange = false,
  });

  /// [readings] belong to the selected sensor. [events] can include coffee,
  /// which does not end a fast, and imported records.
  factory FastingStatus.from({
    required FastingPlan plan,
    required List<CgmReading> readings,
    required List<HealthEvent> events,
    required DisplayPreferences preferences,
    required DateTime now,
    bool belowRange = false,
  }) {
    DateTime? food;
    for (final event in events) {
      if (!isFood(event) || event.timestamp.isAfter(now)) continue;
      if (food == null || event.timestamp.isAfter(food)) food = event.timestamp;
    }
    final series = ChartSeries(
      readings: readings,
      preferences: preferences,
      forDisplay: false,
      minutes: lookback.inMinutes,
      now: now,
    );
    ChartPeak? rise;
    if (series.usesClock) {
      final rises = chartRises(series, preferences);
      // Keep the observed start and the review action as a rise develops,
      // closes or gets interrupted. A gap never moves the estimate to the
      // maximum or restores the previous fast.
      for (final peak in [...rises.peaks, ...rises.broken, ?rises.open]) {
        final start = peak.before.reading.recordedAt!;
        if ((food == null || start.isAfter(food)) &&
            needsAnswer(peak, events, preferences)) {
          food = start;
          rise = peak;
        }
      }
    }
    return FastingStatus(
      now: now,
      plan: plan,
      foodAt: food,
      rise: rise,
      estimated: rise != null,
      missingReadings: food != null && _hasGap(series, food, now),
      belowRange: belowRange,
    );
  }

  static const lookback = Duration(hours: 48);
  static const _gap = Duration(hours: 1);

  final DateTime now;
  final FastingPlan plan;

  /// The last logged food, or the start of a later unexplained rise.
  final DateTime? foodAt;

  /// The latest unexplained rise, including a climb still in progress.
  final ChartPeak? rise;
  final bool estimated;

  /// More than an hour without a reading. Food could have gone unnoticed.
  final bool missingReadings;

  /// The newest reading is below the user's range. Show no goal or timer.
  final bool belowRange;

  Duration? get elapsed => foodAt == null ? null : now.difference(foodAt!);

  EatingWindow? get openWindow {
    for (final offset in [-1, 0]) {
      final window = plan.windowOn(now, offset);
      if (!now.isBefore(window.start) && now.isBefore(window.end)) {
        return window;
      }
    }
    return null;
  }

  EatingWindow get nextWindow {
    final today = plan.windowOn(now);
    return now.isBefore(today.start) ? today : plan.windowOn(now, 1);
  }

  /// The window is open and the fast has already ended in it.
  bool get eating {
    final window = openWindow;
    return window != null && foodAt != null && !foodAt!.isBefore(window.start);
  }

  /// An inferred break remains reviewable even inside the eating window.
  /// A low reading always wins.
  bool get relevant {
    if (belowRange) return false;
    if (estimated) return true;
    final window = openWindow;
    if (eating) {
      return window!.end.difference(now) <= const Duration(hours: 1);
    }
    return foodAt != null || window == null;
  }

  double get progress {
    final time = elapsed;
    if (time == null) return 0;
    return (time.inSeconds / plan.goal.inSeconds).clamp(0.0, 1.0);
  }

  bool get reachedGoal => progress >= 1 && !missingReadings;

  FatBurning? get fatBurning {
    final time = elapsed;
    return time == null || missingReadings || belowRange
        ? null
        : FatBurning.after(time);
  }

  static bool isFood(HealthEvent event) => event is HealthChartEvent
      ? event.kind == HealthChartKind.nutrition
      : JournalKind.of(event) == JournalKind.meal;

  static bool _hasGap(ChartSeries series, DateTime from, DateTime to) {
    if (!series.usesClock) return true;
    var last = from;
    for (final sample in series.samples) {
      final at = sample.reading.recordedAt!;
      if (at.isBefore(from) || sample.reading.isDisplayProvisional) continue;
      if (at.difference(last) > _gap) return true;
      last = at;
    }
    return to.difference(last) > _gap;
  }
}

/// Whether the log still lacks a plausible answer for a clear rise.
bool needsAnswer(
  ChartPeak peak,
  Iterable<HealthEvent> events,
  DisplayPreferences preferences,
) => isNotableRise(peak, preferences) && _answers(peak, events).isEmpty;

/// The earliest time an entry can have and still answer a rise: two hours
/// before the peak, or one hour before the start of a slow rise. Never
/// reuse an entry that belongs to the preceding peak.
DateTime answersFrom(ChartPeak peak) {
  final at = peak.highest.reading.recordedAt!;
  final usual = at.subtract(
    const Duration(hours: 2),
  );
  final slow = peak.before.reading.recordedAt!.subtract(
    const Duration(hours: 1),
  );
  final earliest = slow.isBefore(usual) ? slow : usual;
  final previous = peak.previous?.highest.reading.recordedAt;
  return previous != null && !previous.isBefore(earliest)
      ? previous.add(const Duration(microseconds: 1))
      : earliest;
}

/// Keep the inspector's default 30-minute marker valid, including when the
/// maximum moves. An unrelated entry from the longer meal window must not
/// silently explain a new climb.
DateTime nonFoodAnswersFrom(ChartPeak peak) {
  final earliest = answersFrom(peak);
  final from = peak.before.reading.recordedAt!.subtract(
    const Duration(minutes: 30),
  );
  return from.isAfter(earliest) ? from : earliest;
}

/// Entries that answer a rise, most recent first.
/// This is bookkeeping. It never claims that an entry caused the rise.
List<HealthEvent> answersFor(ChartPeak peak, Iterable<HealthEvent> events) =>
    _answers(peak, events).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

Iterable<HealthEvent> _answers(ChartPeak peak, Iterable<HealthEvent> events) {
  final at = peak.highest.reading.recordedAt;
  final start = peak.before.reading.recordedAt;
  if (at == null || start == null) return const [];
  final usual = at.subtract(const Duration(minutes: 30));
  final onset = start.isBefore(usual) ? start : usual;
  final earliest = answersFrom(peak);
  final nonFood = nonFoodAnswersFrom(peak);
  final previous = peak.previous?.highest.reading.recordedAt;
  bool answers(HealthEvent event) {
    if (event.timestamp.isAfter(at)) return false;
    // Compare the start, including for a long activity that spans two peaks.
    if (previous != null && !event.timestamp.isAfter(previous)) return false;
    if (FastingStatus.isFood(event)) return !event.timestamp.isBefore(earliest);
    // Imported sleep and workouts provide context, never a meal answer.
    if (event.source != DataSource.manual || event is HealthChartEvent) {
      return false;
    }
    final end = journalEventEnd(event) ?? event.timestamp;
    if (end.isBefore(nonFood)) return false;
    final asleep = JournalKind.of(event) == JournalKind.sleep;
    // Waking up shortly before breakfast must not explain breakfast.
    if (asleep) {
      return !event.timestamp.isAfter(start) && !end.isBefore(onset);
    }
    return true;
  }

  return events.where(answers);
}
