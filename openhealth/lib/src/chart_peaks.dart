import 'dart:collection';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';

import 'dashboard_chart_series.dart';
import 'display_preferences.dart';

/// An observed rise, in chart display units. It cannot establish a cause.
class ChartPeak {
  const ChartPeak({
    required this.before,
    required this.highest,
    required this.after,
    this.sustained = false,
    this.previous,
  });

  /// Local baseline, or the last observation before a limit crossing.
  final ChartSample before;

  /// First reading at the maximum observed during the run.
  final ChartSample highest;

  /// Reading confirming the decline, or the last sample of an unfinished run.
  final ChartSample after;

  /// The rise is significant relative to its own baseline, even in range.
  final bool sustained;

  /// The preceding notable rise. A small ring cannot consume a meal label.
  final ChartPeak? previous;
}

/// Only a sustained local rise or a clear excursion over the upper limit
/// can affect the fasting estimate.
bool isNotableRise(ChartPeak peak, DisplayPreferences preferences) {
  final unit = preferences.unit;
  final above =
      peak.highest.value - unit.convertFromMgdl(preferences.targetHighMgdl);
  return peak.sustained || above >= unit.convertFromMgdl(10) - 1e-6;
}

/// Use the original, time-ordered chart samples, independent of how the
/// chart groups them into candles or thins dots for display.
/// [includeUnfinished] adds only the open or interrupted rises that can
/// already affect fasting. Their observed maxima can change with backfill.
List<ChartPeak> chartPeaks(
  ChartSeries series,
  DisplayPreferences preferences, {
  bool includeUnfinished = false,
}) {
  final rises = chartRises(series, preferences);
  if (!includeUnfinished) return rises.peaks;
  return [
    ...rises.peaks,
    for (final peak in [...rises.broken, ?rises.open])
      if (isNotableRise(peak, preferences)) peak,
  ]..sort((a, b) => a.highest.position.compareTo(b.highest.position));
}

enum _End { complete, broken, open }

/// Use one scan for the chart and the fasting estimate.
({List<ChartPeak> peaks, List<ChartPeak> broken, ChartPeak? open}) chartRises(
  ChartSeries series,
  DisplayPreferences preferences,
) {
  final samples = series.samples;
  if (!series.usesClock || samples.length < 2) {
    return (peaks: const [], broken: const [], open: null);
  }

  final high = preferences.unit.convertFromMgdl(preferences.targetHighMgdl);
  final maxStep = math.min(series.maxStep, 15 * Duration.microsecondsPerMinute);
  final runs = <int, (ChartPeak, _End)>{};
  final local = _LocalRise(preferences);
  ChartSample? before;
  ChartSample? highest;
  ChartSample? priorOnset;
  ChartSample? firstDecline;

  bool nearLimit(ChartSample top) => top.value - high + 1e-6 < local.margin;

  void finish(ChartSample after, _End end) {
    final top = highest;
    final onset = priorOnset;
    priorOnset = null;
    final pending = end == _End.complete ? null : local.pending(after);
    // Several sustained climbs can share one uninterrupted limit crossing.
    // Preserve each local start, even if the last climb is still below the
    // first maximum. Only the unfinished climb can be open or interrupted.
    final decline = firstDecline;
    firstDecline = null;
    if (pending != null &&
        (decline != null || before == null || top == null || nearLimit(top))) {
      runs[pending.highest.position] = (pending, end);
    }
    // An initially high plateau, or the first point after an outage, has
    // no observed onset. It cannot by itself restart a fast.
    if (top == null || before == null) return;
    // Keep the original crossing bounds for inspection. A sustained rise
    // just over the line still needs its local baseline for the timer.
    final existing = runs[top.position];
    if (existing != null && nearLimit(top)) return;
    // The first sustained decline also closes any earlier crossing maximum.
    // Only a later independent climb can still be in progress.
    final peak = ChartPeak(
      before: onset ?? before,
      highest: top,
      after: end == _End.complete ? after : decline ?? after,
      sustained: onset != null,
    );
    runs[top.position] = (peak, decline != null ? _End.complete : end);
  }

  // Some sensors send confirmed broadcasts and a provisional copy during
  // backfill. A backfill row is neither evidence of a rise nor a reason to
  // throw away its confirmed counterpart.
  final evidence = <ChartSample>[];
  final backfill = <int, int>{};
  final seen = <int>{};
  final ambiguous = <int>{};
  for (final sample in samples) {
    final r = sample.reading;
    final minute = r.sensorMinute;
    if (r.isDisplayProvisional &&
        r.source == CgmRecordSource.vendor &&
        minute != null) {
      backfill[minute] = sample.position;
    } else {
      if (!r.isDisplayProvisional && minute != null && !seen.add(minute)) {
        ambiguous.add(minute);
      }
      evidence.add(sample);
    }
  }
  if (evidence.isEmpty) return (peaks: const [], broken: const [], open: null);
  for (var i = 0; i < evidence.length; i++) {
    final sample = evidence[i];
    final previous = i == 0 ? null : evidence[i - 1];
    // Look ahead as well as back. The first copy of a repeated instant
    // must not close a run before we discover that the instant is ambiguous.
    final skip =
        sample.reading.isDisplayProvisional ||
        ambiguous.contains(sample.reading.sensorMinute) ||
        previous?.position == sample.position ||
        (i + 1 < evidence.length &&
            sample.position == evidence[i + 1].position);
    if (skip ||
        (previous != null &&
            (_clockReset(previous, sample) ||
                (sample.position - previous.position > maxStep &&
                    !_nearbyBroadcasts(previous, sample, backfill) &&
                    !_fiveMinuteHistory(evidence, i))))) {
      if (previous != null) finish(previous, _End.broken);
      local.reset();
      before = null;
      highest = null;
      if (skip) continue;
    }
    // If the local climb was already reviewable when the crossing
    // qualified, retain its onset and answer window as the top moves.
    if (before != null &&
        firstDecline == null &&
        !nearLimit(sample) &&
        (highest == null || nearLimit(highest))) {
      priorOnset = local.pending(sample)?.before;
    }
    final relative = local.add(sample);
    if (relative != null) {
      if (highest != null && relative.highest.value > high) {
        firstDecline ??= sample;
      }
      runs.putIfAbsent(
        relative.highest.position,
        () => (relative, _End.complete),
      );
      final existing = runs[relative.highest.position]!;
      if (nearLimit(relative.highest)) {
        runs[relative.highest.position] = (relative, existing.$2);
      }
    }
    if (sample.value <= high) {
      finish(sample, _End.complete);
      before = sample;
      highest = null;
    } else if (firstDecline == null &&
        (highest == null || sample.value > highest.value)) {
      // Once a sustained rise turns down, keep the first crossing maximum
      // and its original answer window. A rebound must now qualify on its
      // own through the local detector, even if it exceeds that maximum.
      highest = sample;
    }
  }
  finish(evidence.last, _End.open);
  final peaks = <ChartPeak>[];
  final broken = <ChartPeak>[];
  ChartPeak? last;
  ChartPeak? open;
  for (final time in runs.keys.toList()..sort()) {
    final (run, end) = runs[time]!;
    final current = ChartPeak(
      before: run.before,
      highest: run.highest,
      after: run.after,
      sustained: run.sustained,
      previous: last,
    );
    if (isNotableRise(current, preferences)) last = current;
    switch (end) {
      case _End.complete:
        peaks.add(current);
      case _End.broken:
        broken.add(current);
      case _End.open:
        // A small dip can cross back over the limit without closing
        // the sustained climb. Its smaller maximum must not replace it.
        if (open == null || isNotableRise(current, preferences)) {
          open = current;
        }
    }
  }
  return (peaks: peaks, broken: broken, open: open);
}

bool _clockReset(ChartSample a, ChartSample b) {
  final start = a.reading.sensorMinute;
  final end = b.reading.sensorMinute;
  return start != null && end != null && end < start;
}

// A minute-by-minute provisional stream masks the cadence of the live
// stream. Bound both clocks. Never interpolate a value between broadcasts.
bool _nearbyBroadcasts(ChartSample a, ChartSample b, Map<int, int> backfill) {
  final start = a.reading.sensorMinute;
  final end = b.reading.sensorMinute;
  if (start == null ||
      end == null ||
      end - start < 2 ||
      end - start > 5 ||
      b.position - a.position > 5 * Duration.microsecondsPerMinute ||
      a.reading.source != CgmRecordSource.broadcast ||
      b.reading.source != CgmRecordSource.broadcast) {
    return false;
  }
  for (var minute = start + 1; minute < end; minute++) {
    final at = backfill[minute];
    if (at == null || at <= a.position || at >= b.position) return false;
  }
  return true;
}

/// Minute-by-minute live data and five-minute backfill can share a chart.
/// Require a repeated five-minute cadence, never bridge an isolated gap.
bool _fiveMinuteHistory(List<ChartSample> samples, int i) {
  bool step(int n) =>
      n > 0 &&
      n < samples.length &&
      samples[n].position - samples[n - 1].position ==
          5 * Duration.microsecondsPerMinute;
  return step(i) && (step(i - 1) || step(i + 1));
}

/// Product heuristics for a review prompt, not a meal classification.
/// A single high dot or a brief dip followed by an immediate return to a
/// plateau must not create a new local peak.
final class _LocalRise {
  _LocalRise(DisplayPreferences preferences)
    : margin = preferences.unit.convertFromMgdl(10),
      _gain = preferences.unit.convertFromMgdl(12),
      _fall = preferences.unit.convertFromMgdl(8);

  final double margin;
  final double _gain;
  final double _fall;
  static const int _minute = Duration.microsecondsPerMinute;
  final _lows = ListQueue<ChartSample>();
  ChartSample? _previous;
  ChartSample? _base;
  ChartSample? _top;
  int? _elevatedSince;
  bool _confirmed = false;

  void reset({bool keepBaseline = false}) {
    if (!keepBaseline) _lows.clear();
    _previous = null;
    _base = _top = null;
    _elevatedSince = null;
    _confirmed = false;
  }

  ChartPeak? pending(ChartSample after) => _confirmed
      ? ChartPeak(before: _base!, highest: _top!, after: after, sustained: true)
      : null;

  ChartPeak? add(ChartSample point) {
    final time = point.position;
    final previous = _previous;
    _previous = point;
    if (previous == null) return null;
    // Use the higher of two adjacent readings. A single low outlier
    // followed by a return to baseline is not an observed climb.
    final low = previous.value > point.value ? previous : point;
    // Sliding minimum in the preceding hour. Prefer the most recent
    // observation on a flat baseline so the timer starts at the climb.
    while (_lows.isNotEmpty && time - _lows.first.position > 60 * _minute) {
      _lows.removeFirst();
    }
    while (_lows.isNotEmpty && _lows.last.value >= low.value) {
      _lows.removeLast();
    }
    _lows.addLast(low);
    final base = _base ?? _lows.first;
    final gain = point.value - base.value;
    final elevated = gain + 1e-6 >= margin;
    if (_base == null && !elevated) return null;
    _base = base;
    _elevatedSince ??= time;
    if (_top == null || point.value > _top!.value) _top = point;
    final top = _top!;
    if (!_confirmed &&
        elevated &&
        top.value - base.value + 1e-6 >= _gain &&
        top.position - base.position <= 60 * _minute &&
        time - _elevatedSince! >= 4 * _minute) {
      _confirmed = true;
    }
    final fell = top.value - point.value + 1e-6 >= _fall;
    if (!fell &&
        (_confirmed || (elevated && time - base.position <= 60 * _minute))) {
      return null;
    }
    final peak = _confirmed && fell
        ? ChartPeak(before: base, highest: top, after: point, sustained: true)
        : null;
    // A dip before confirmation restarts the four-minute clock, but
    // the observed low still belongs to the same rolling hour. Only a
    // completed rise or a discontinuity consumes the baseline.
    reset(keepBaseline: !_confirmed);
    _previous = point;
    return peak;
  }
}
