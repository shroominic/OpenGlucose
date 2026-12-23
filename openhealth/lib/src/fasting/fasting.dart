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
      minutes: lookback.inMinutes,
      now: now,
    );
    ChartPeak? rise;
    var estimated = false;
    if (series.usesClock) {
      final open = openRise(series, preferences);
      for (final peak in [...chartPeaks(series, preferences), ?open]) {
        final start = peak.before.reading.recordedAt!;
        if (!needsAnswer(peak, events, preferences)) continue;
        if (food == null || start.isAfter(food)) {
          food = start;
          estimated = true;
          rise = identical(peak, open) ? null : peak;
        }
      }
      // The start of a broken run is unknown. Its maximum is the latest time
      // that food can have caused it, so the fast is never overstated.
      for (final run in brokenRises(series, preferences)) {
        final at = run.highest.reading.recordedAt!;
        if (needsAnswer(run, events, preferences) &&
            (food == null || at.isAfter(food))) {
          food = at;
          estimated = true;
          rise = null;
        }
      }
    }
    return FastingStatus(
      now: now,
      plan: plan,
      foodAt: food,
      rise: rise,
      estimated: estimated,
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

  /// The completed rise behind an estimate, which the user can answer.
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

  /// Now shows the timer only while it helps: during a fast, near the end of
  /// the window, or when a fast has no known start. A low reading always wins.
  bool get relevant {
    if (belowRange) return false;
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

/// A brief step over the limit is not worth a question or a new fast.
const double _notableRiseMgdl = 10;

/// Whether the log still lacks a plausible answer for a clear rise.
bool needsAnswer(
  ChartPeak peak,
  Iterable<HealthEvent> events,
  DisplayPreferences preferences,
) {
  final unit = preferences.unit;
  final above =
      peak.highest.value - unit.convertFromMgdl(preferences.targetHighMgdl);
  return above >= unit.convertFromMgdl(_notableRiseMgdl) - 1e-6 &&
      answersFor(peak, events).isEmpty;
}

/// The earliest time an entry can have and still answer a rise: two hours
/// before the peak, or one hour before the start of a slow rise.
DateTime answersFrom(ChartPeak peak) {
  final usual = peak.highest.reading.recordedAt!.subtract(
    const Duration(hours: 2),
  );
  final slow = peak.before.reading.recordedAt!.subtract(
    const Duration(hours: 1),
  );
  return slow.isBefore(usual) ? slow : usual;
}

/// Entries that answer a rise: any manual entry or recorded food between
/// [answersFrom] and the peak, or sleep that covers the start of the rise.
/// This is bookkeeping. It never claims that an entry caused the rise.
List<HealthEvent> answersFor(ChartPeak peak, Iterable<HealthEvent> events) {
  final at = peak.highest.reading.recordedAt;
  final start = peak.before.reading.recordedAt;
  if (at == null || start == null) return const [];
  final usual = at.subtract(const Duration(minutes: 30));
  final onset = start.isBefore(usual) ? start : usual;
  final earliest = answersFrom(peak);
  bool answers(HealthEvent event) {
    if (event.timestamp.isAfter(at)) return false;
    final end = journalEventEnd(event) ?? event.timestamp;
    final asleep = event is HealthChartEvent
        ? event.kind == HealthChartKind.sleep
        : JournalKind.of(event) == JournalKind.sleep;
    // Waking up shortly before breakfast must not explain breakfast.
    if (asleep) {
      return !event.timestamp.isAfter(start) && !end.isBefore(onset);
    }
    if (event is HealthChartEvent && !FastingStatus.isFood(event)) return false;
    if (end.isBefore(earliest)) return false;
    if (FastingStatus.isFood(event)) return true;
    // "I didn't eat" is saved at a peak. It answers that peak only.
    for (var p = peak.previous; p != null; p = p.previous) {
      final other = p.highest.reading.recordedAt!;
      if (other.isBefore(earliest)) break;
      if (other.isAtSameMomentAs(event.timestamp)) return false;
    }
    return true;
  }

  return events.where(answers).toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
}
