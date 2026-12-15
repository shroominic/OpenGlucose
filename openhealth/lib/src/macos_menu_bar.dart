import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';

import 'app_language_controller.dart';
import 'app_localizations_extension.dart';
import 'display_preferences.dart';
import 'live_activity_payload.dart';
import 'session_presentation.dart';

typedef _TracePoint = ({double x, double y, bool connect});
const _traceWindow = Duration(hours: 1);
const _maxTracePoints = 61;

/// Display-only data for the current connection. Historical samples never
/// cross the channel as glucose values, timestamps or sensor identifiers.
class MacosMenuBarReading {
  const MacosMenuBarReading._({
    required this.text,
    required this.recordedAtMs,
    required this.expiresAtMs,
    required this.change,
    required List<_TracePoint> trace,
  }) : _trace = trace;

  final String text;
  final int recordedAtMs;
  final int expiresAtMs;
  final ({String symbol, String delta, int expiresAtMs})? change;
  final List<_TracePoint> _trace;

  bool _matches(MacosMenuBarReading? other) =>
      other != null &&
      text == other.text &&
      recordedAtMs == other.recordedAtMs &&
      expiresAtMs == other.expiresAtMs &&
      change == other.change &&
      listEquals(_trace, other._trace);

  Map<String, Object> toMap() => {
    'text': text,
    'recordedAtMs': recordedAtMs,
    'expiresAtMs': expiresAtMs,
    if (change case final trend?) ...{
      'trend': trend.symbol,
      'delta': trend.delta,
      'trendExpiresAtMs': trend.expiresAtMs,
    },
    if (_trace.isNotEmpty)
      'trace': [
        for (final point in _trace)
          [point.x, point.y, if (point.connect) 1.0 else 0.0],
      ],
  };
}

MacosMenuBarReading? currentMacosMenuBarReading({
  required CgmSessionSnapshot snapshot,
  required DisplayPreferences preferences,
  required DateTime now,
  AppLanguage language = AppLanguage.english,
  int? restoredThroughMinute,
  DateTime? restoredThroughTime,
}) {
  final reading = snapshot.latestReading;
  if (reading == null) return null;
  final expiresAt = currentReadingDeadline(
    snapshot: snapshot,
    reading: reading,
    preferences: preferences,
    now: now,
    restoredThroughMinute: restoredThroughMinute,
    restoredThroughTime: restoredThroughTime,
  );
  if (expiresAt == null) return null;
  final value = reading.displayValue(preferences);
  final number = language.localizeDecimal(
    preferences.formatDisplayValue(value),
  );
  var text = '$number ${preferences.unit.label}';
  if (preferences.adjusted) {
    final l10n = lookupAppLocalizations(language.locale);
    text = '$text · ${l10n.macosMenuBarAdjusted}';
  }
  final points = _recentPoints(
    snapshot,
    preferences,
    reading,
    restoredThroughMinute,
    restoredThroughTime,
  );
  final trend = points.isNotEmpty && points.last.connect
      ? currentGlucoseTrend(
          snapshot: snapshot,
          history: snapshot.history,
          latest: reading,
          preferences: preferences,
          now: now,
        )
      : const GlucoseTrendSummary();
  final expiry = expiresAt.millisecondsSinceEpoch;
  return MacosMenuBarReading._(
    text: text,
    recordedAtMs: reading.recordedAt!.millisecondsSinceEpoch,
    expiresAtMs: expiry,
    change: trend.hasTrend
        ? (
            symbol: trend.symbol,
            delta: language.localizeDecimal(trend.deltaText),
            expiresAtMs: math.min(
              expiry,
              points[points.length - 2].at
                  .add(liveReadingFreshness)
                  .millisecondsSinceEpoch,
            ),
          )
        : null,
    trace: _normalizedTrace(points),
  );
}

typedef _Sample = ({DateTime at, double mgdl, bool connect});

/// The session's history can lag behind a live update. Withhold the entire
/// plot and change until that exact reading is also its final observation.
List<_Sample> _recentPoints(
  CgmSessionSnapshot snapshot,
  DisplayPreferences preferences,
  CgmReading latest,
  int? restoredThroughMinute,
  DateTime? restoredThroughTime,
) {
  final history = snapshot.history;
  final end = latest.recordedAt!;
  if (history.length < 2 ||
      history.last.recordedAt?.isAtSameMomentAs(end) != true ||
      history.last.sensorMinute != latest.sensorMinute ||
      history.last.valueMgdl != latest.valueMgdl ||
      !isConfirmedGlucose(history.last)) {
    return const [];
  }

  // Crop counts from the end of warmup, as on Now. Usually only the last
  // 61 entries need inspecting, even during a multi-day backfill.
  final info = snapshot.sessionInfo;
  final crop = preferences.cropFirstSamples;
  final tail = history.skip(math.max(0, history.length - _maxTracePoints));
  final visible = readingsAfterWarmup(
    crop > 0 ? history : tail,
    sessionStart: info.sessionStart,
    warmupMinutes: info.warmupMinutes,
  );
  final first = crop > 0 && crop < visible.length ? crop : 0;
  final allowed = visible
      .skip(math.max(first, visible.length - _maxTracePoints))
      .toSet();
  final start = end.subtract(_traceWindow);
  // Match the chart's 1.5-period gap rule and the controller's default
  // cadence. A skipped sensor minute also breaks a run after clock rebasing.
  final cadence = info.sampleIntervalMinutes ?? 1;
  final maxStep = Duration(
    seconds: cadence * Duration.secondsPerMinute * 3 ~/ 2,
  );
  final points = <_Sample>[];
  CgmReading? previous;
  for (final row in tail) {
    final at = row.recordedAt;
    final restored = restoredThroughMinute != null
        ? (row.sensorMinute ?? -1) <= restoredThroughMinute
        : restoredThroughTime != null &&
              at?.isAfter(restoredThroughTime) != true;
    if (at == null ||
        at.isBefore(start) ||
        restored ||
        !allowed.contains(row) ||
        !isConfirmedGlucose(row) ||
        !row.isChartReading(preferences)) {
      previous = null;
      continue;
    }
    if (points.isNotEmpty && !at.isAfter(points.last.at)) return const [];
    final minute = row.sensorMinute;
    final before = previous?.sensorMinute;
    final consecutive =
        minute == null ||
        before == null ||
        (minute > before && minute - before <= cadence);
    points.add((
      at: at,
      mgdl: preferences.calibrate(row.valueMgdl),
      connect:
          previous != null &&
          consecutive &&
          at.difference(points.last.at) <= maxStep,
    ));
    previous = row;
  }
  return points;
}

List<_TracePoint> _normalizedTrace(List<_Sample> points) {
  if (points.length < 3 || !points.any((point) => point.connect)) {
    return const [];
  }
  final low = points.map((point) => point.mgdl).reduce(math.min);
  final high = points.map((point) => point.mgdl).reduce(math.max);
  // Keep small fluctuations small. Do not stretch short bursts to an hour.
  final span = math.max(40, high - low);
  final padding = (span - (high - low)) / 2;
  final start = points.last.at.subtract(_traceWindow);
  return [
    for (final point in points)
      (
        x:
            point.at.difference(start).inMicroseconds /
            _traceWindow.inMicroseconds,
        y: (high - point.mgdl + padding) / span,
        connect: point.connect,
      ),
  ];
}

/// Publishes changes only, including the loss of a previously valid reading.
class MacosMenuBar {
  static const _channel = MethodChannel('com.openglucose.app/macos_status');
  MacosMenuBarReading? _lastReading;
  bool _sent = false;

  Future<void> setReading(MacosMenuBarReading? reading) async {
    if (_sent && (reading?._matches(_lastReading) ?? _lastReading == null)) {
      return;
    }
    _sent = true;
    _lastReading = reading;
    try {
      await _channel.invokeMethod<void>('setReading', reading?.toMap());
    } on MissingPluginException {
      // The receiver is absent alongside Dart-only tests or during teardown.
      _sent = false;
    } on PlatformException {
      if (_lastReading == reading) {
        _sent = false;
        if (reading != null) await setReading(null);
      }
    }
  }
}
