import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'display_preferences.dart';
import 'glance_theme.dart';
import 'live_activity_payload.dart';
import 'session_presentation.dart';

bool hasDashboardFault(CgmSessionSnapshot session) =>
    session.lastError != null ||
    session.health.error ||
    session.health.malfunction ||
    session.health.signalLost;

/// A selected historical point always has an explicit time and return action.
/// A stale value can be inspected on the trace but never looks live.
class GlanceReadout extends StatelessWidget {
  const GlanceReadout({
    required this.readings,
    required this.latest,
    required this.selected,
    this.gap,
    required this.preferences,
    required this.now,
    required this.onReturn,
    required this.showRangeColors,
    this.snapshot,
    super.key,
  });

  final CgmReading? latest;
  final CgmReading? selected;
  final DateTime? gap;
  final List<CgmReading> readings;
  final CgmSessionSnapshot? snapshot;
  final DisplayPreferences preferences;
  final DateTime now;
  final VoidCallback onReturn;
  final bool showRangeColors;

  String? _unavailable(BuildContext context, {required bool expired}) {
    final l = context.l10n;
    final session = snapshot;
    if (session != null) {
      if (expired) return l.sensorExpired;
      if (session.stage != CgmSyncStage.ready) {
        return stageLabelForSnapshot(session, language: context.appLanguage);
      }
      if (hasDashboardFault(session)) return l.glucoseUnavailable;
    }
    if (latest == null) return l.glucoseUnavailable;
    final at = latest!.recordedAt;
    if (at == null) return l.glanceUnknownTime;
    final age = now.difference(at);
    if (age.isNegative) return l.glanceFuture;
    if (age > liveReadingFreshness) return l.glanceDelayed;
    if (latest!.isDisplayProvisional || !latest!.isChartReading(preferences)) {
      return l.glucoseUnavailable;
    }
    return null;
  }

  String _trend(CgmReading reading) {
    if (readings.length < 2 || reading.isDisplayProvisional) return '';
    final end = readings.last;
    if (end.recordedAt != reading.recordedAt ||
        end.valueMgdl != reading.valueMgdl ||
        end.isDisplayProvisional) {
      return '';
    }
    final previous = readings[readings.length - 2];
    final at = previous.recordedAt;
    if (at == null ||
        previous.isDisplayProvisional ||
        !previous.isChartReading(preferences)) {
      return '';
    }
    final gap = end.recordedAt!.difference(at);
    if (gap <= Duration.zero || gap > const Duration(minutes: 5)) return '';
    return glucoseTrendSummary([previous, end], preferences).symbol;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = snapshot;
    final warmup = session == null
        ? null
        : computeWarmupStatus(session, latestReading: latest, now: now);
    final language = context.appLanguage;
    final reading = selected ?? latest;
    final expired =
        session != null && computeSensorLifecycle(session, now: now).isExpired;
    final unavailable = _unavailable(context, expired: expired);
    final historical = selected != null || gap != null;
    var number = '—';
    var unit = '';
    var trend = '';
    var label = '';
    var detail = '';
    Color? dot;
    if (warmup != null &&
        !expired &&
        (warmup.phase == WarmupPhase.warming ||
            (!historical &&
                session!.stage == CgmSyncStage.ready &&
                !hasDashboardFault(session)))) {
      number = warmupBigValueText(warmup);
      unit = warmup.phase == WarmupPhase.waiting
          ? l.waiting
          : warmupUnitText(warmup, language: language);
      label = warmupSubtext(warmup, language: language);
      if (session!.stage != CgmSyncStage.ready) {
        detail = stageLabelForSnapshot(session, language: language);
      }
    } else if (gap != null) {
      label = l.chartMissingReading;
      final local = gap!.toLocal();
      detail =
          '${MaterialLocalizations.of(context).formatShortDate(local)} · '
          '${TimeOfDay.fromDateTime(local).format(context)}';
    } else if (!historical && unavailable != null) {
      label = unavailable;
      if (latest?.recordedAt != null && !latest!.recordedAt!.isAfter(now)) {
        detail = l.latestReadingAt(_time(context, latest!));
      }
    } else if (reading != null) {
      final value = reading.displayValue(preferences);
      number = value.isFinite
          ? value.toStringAsFixed(preferences.unit == GlucoseUnit.mgdl ? 0 : 1)
          : '—';
      unit = preferences.unit.label;
      if (historical) {
        label = l.glanceHistory;
        detail = _time(context, reading);
      } else {
        final mgdl = preferences.calibrate(reading.valueMgdl);
        final age = now.difference(reading.recordedAt!).inMinutes;
        detail = age == 0 ? l.justNow : l.minutesAgo(age);
        if (!reading.isDisplayProvisional) {
          trend = _trend(reading);
          (label, dot) = mgdl < preferences.targetLowMgdl
              ? (l.glanceLow, GlanceColors.low(context))
              : mgdl > preferences.targetHighMgdl
              ? (l.glanceHigh, GlanceColors.high(context))
              : (l.glanceInRange, GlanceColors.good(context));
        }
      }
      if (reading.isDisplayProvisional) {
        label = historical
            ? '${l.glanceHistory} · ${l.chartProvisional}'
            : l.chartProvisional;
      }
      if (preferences.calibrationOffset != 0 ||
          preferences.calibrationScale != 1) {
        detail = '$detail · ${l.glanceAdjusted}';
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (session != null &&
            session.stage != CgmSyncStage.ready &&
            !historical &&
            latest == null &&
            warmup?.phase != WarmupPhase.warming)
          Text(l.glucoseUnavailable, style: theme.textTheme.bodyMedium),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                number,
                key: const ValueKey('glanceReading'),
                style: TextStyle(
                  fontSize: 112,
                  letterSpacing: -6.4,
                  height: 1.08,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 16),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (trend.isNotEmpty) ...[
                      _Trend(symbol: trend),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      unit,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            if (dot != null && showRangeColors)
              DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
                child: const SizedBox.square(dimension: 9),
              ),
            Text(
              label,
              style: theme.textTheme.labelLarge,
              textAlign: TextAlign.center,
            ),
            if (detail.isNotEmpty)
              Text(
                '·  $detail',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            if (historical)
              TextButton(
                key: const ValueKey('returnToLatest'),
                onPressed: onReturn,
                child: Text(l.glanceReturn),
              ),
          ],
        ),
        if (session != null &&
            session.historySync.inProgress &&
            session.stage != CgmSyncStage.error &&
            session.stage != CgmSyncStage.disconnected &&
            readings.isNotEmpty)
          Text(l.glanceSyncing, style: theme.textTheme.bodySmall),
      ],
    );
  }

  String _time(BuildContext context, CgmReading reading) {
    final time = reading.recordedAt?.toLocal();
    if (time == null) {
      return reading.sensorMinute == null
          ? context.l10n.glanceUnknownTime
          : context.l10n.chartAxisMinute(reading.sensorMinute!);
    }
    final clock = readingTimeText(
      reading,
      now: now,
      language: context.appLanguage,
    );
    if (DateUtils.isSameDay(time, now)) return clock;
    return '${MaterialLocalizations.of(context).formatShortDate(time)} · $clock';
  }
}

class _Trend extends StatelessWidget {
  const _Trend({required this.symbol});
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (icon, label) = switch (symbol) {
      '↑↑' || '↑' => (Icons.arrow_upward_rounded, l.glanceRising),
      '↗' => (Icons.north_east_rounded, l.glanceRising),
      '↘' => (Icons.south_east_rounded, l.glanceFalling),
      '↓↓' || '↓' => (Icons.arrow_downward_rounded, l.glanceFalling),
      _ => (Icons.arrow_forward_rounded, l.glanceSteady),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (symbol.length == 2) ...[
            Icon(icon, size: 27),
            Icon(icon, size: 27),
          ] else
            Icon(icon, size: 43),
        ],
      ),
    );
  }
}
