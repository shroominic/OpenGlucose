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

/// A retained transfer flag must not obscure a connection or sensor fault.
CgmHistorySyncState? activeDashboardSync(
  CgmSessionSnapshot? session,
  DateTime now,
) {
  if (session == null ||
      !session.historySync.inProgress ||
      (session.stage != CgmSyncStage.ready &&
          session.stage != CgmSyncStage.syncing) ||
      hasDashboardFault(session)) {
    return null;
  }
  final sync = session.historySync;
  // Keep the waiting state stable during background range checks after
  // the initial transfer. Show progress again for an actual backfill.
  if (session.stage == CgmSyncStage.ready &&
      sync.lastSyncAt != null &&
      (sync.startIndex == null ||
          sync.targetIndex == null ||
          sync.startIndex! > sync.targetIndex!)) {
    return null;
  }
  final lifecycle = computeSensorLifecycle(session, now: now);
  return lifecycle.isExpired || lifecycle.isWarmingUp
      ? null
      : session.historySync;
}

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

  String? _unavailable(
    BuildContext context, {
    required bool expired,
    required bool awaitingReading,
    required CgmReading? previous,
  }) {
    final l = context.l10n;
    final session = snapshot;
    if (session != null) {
      if (expired) return l.sensorExpired;
      // An active transfer already identifies the connection phase. Keep
      // the saved reading's age visible, without treating it as current.
      if (session.stage != CgmSyncStage.ready && !awaitingReading) {
        return stageLabelForSnapshot(session, language: context.appLanguage);
      }
      if (session.health.malfunction) return l.sensorReportedFault;
      if (hasDashboardFault(session)) return l.glucoseUnavailable;
    }
    final candidate = latest ?? previous;
    if (candidate == null) {
      if (!awaitingReading) return l.glucoseUnavailable;
      return readings.isNotEmpty || session?.history.isNotEmpty == true
          ? l.waitingForGlucoseUpdate
          : l.waitingForFirstReading;
    }
    final at = candidate.recordedAt;
    if (at == null) return l.glanceUnknownTime;
    final age = now.difference(at);
    if (age.isNegative) return l.glanceFuture;
    if (age >= liveReadingFreshness) {
      return session == null ? l.glanceDelayed : l.stale;
    }
    if (latest == null) return l.waitingForGlucoseUpdate;
    if (!isConfirmedGlucose(candidate) ||
        !candidate.isChartReading(preferences)) {
      return l.glucoseUnavailable;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = snapshot;
    // The merged snapshot can explain a delay or a reconnect, but only the
    // controller's verified dashboard reading may populate the current value.
    final cached = session?.latestReading;
    final previous =
        latest == null &&
            session != null &&
            cached != null &&
            isConfirmedGlucose(cached) &&
            readingsAfterWarmup(
              [cached],
              sessionStart: session.sessionInfo.sessionStart,
              warmupMinutes: session.sessionInfo.warmupMinutes,
            ).isNotEmpty
        ? cached
        : null;
    final warmup = session == null
        ? null
        : computeWarmupStatus(
            session,
            latestReading: latest ?? previous,
            now: now,
          );
    final language = context.appLanguage;
    final reading = selected ?? latest;
    final expired =
        session != null && computeSensorLifecycle(session, now: now).isExpired;
    final historical = selected != null || gap != null;
    final warming = warmup != null && warmup.phase == WarmupPhase.warming;
    final canWait =
        session != null && !expired && !warming && !hasDashboardFault(session);
    final sync = activeDashboardSync(session, now);
    final waiting =
        canWait &&
        session.stage == CgmSyncStage.ready &&
        (warmup?.phase == WarmupPhase.waiting || previous != null);
    // A background history request can coexist with a live or selected
    // reading. Only replace the readout when there is no value to display.
    final awaitingReading =
        !historical && latest == null && (sync != null || waiting);
    final unavailable = _unavailable(
      context,
      expired: expired,
      awaitingReading: awaitingReading,
      previous: previous,
    );
    if (awaitingReading && unavailable != null) {
      final rejected = session!.health.liveReadingRejected;
      return _ReadingStatus(
        sync: sync,
        connected: rejected,
        message: rejected ? l.unverifiedSensorReading : unavailable,
        lastReading:
            previous != null && previous.recordedAt?.isAfter(now) == false
            ? l.latestReadingAt(_time(context, previous))
            : null,
      );
    }
    var number = '—';
    var unit = '';
    var trend = '';
    var label = '';
    var detail = '';
    Color? dot;
    var inRange = false;
    var firstDay = false;
    if (warming && !expired) {
      number = warmupBigValueText(warmup);
      unit = warmupUnitText(warmup, language: language);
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
      final last = latest ?? previous;
      if (last != null && last.recordedAt?.isAfter(now) == false) {
        detail = l.latestReadingAt(_time(context, last));
      }
    } else if (reading != null) {
      final start = session?.sessionInfo.sessionStart;
      final at = reading.recordedAt;
      final minute =
          reading.sensorMinute ??
          (at != null && start != null && !at.isBefore(start)
              ? at.difference(start).inMinutes
              : null);
      firstDay =
          minute != null && minute >= 0 && minute < Duration.minutesPerDay;
      final value = reading.displayValue(preferences);
      number = value.isFinite
          ? language.localizeDecimal(preferences.formatDisplayValue(value))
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
          trend = currentGlucoseTrend(
            snapshot: session,
            history: readings,
            latest: reading,
            preferences: preferences,
            now: now,
          ).symbol;
          inRange =
              mgdl >= preferences.targetLowMgdl &&
              mgdl <= preferences.targetHighMgdl;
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
            !warming)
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
                  fontFeatures: const [FontFeature.tabularFigures()],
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
            if (dot != null)
              DecoratedBox(
                key: const ValueKey('glanceRangeMark'),
                decoration: showRangeColors
                    ? BoxDecoration(shape: BoxShape.circle, color: dot)
                    : BoxDecoration(
                        color: inRange ? colors.onSurface : null,
                        border: Border.all(color: colors.onSurface, width: 1.5),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                child: const SizedBox.square(dimension: 9),
              ),
            // Announce a lost or stale connection without reading out the
            // glucose number or interrupting a person inspecting history.
            Semantics(
              container: true,
              liveRegion: !historical && !warming && unavailable != null,
              child: Text(
                label,
                style: theme.textTheme.labelLarge,
                textAlign: TextAlign.center,
              ),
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
        if (firstDay)
          Text(
            l.sensorFirstDayHint,
            key: const ValueKey('sensorFirstDayHint'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        if (sync != null &&
            (historical || session?.stage == CgmSyncStage.ready))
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

class _ReadingStatus extends StatelessWidget {
  const _ReadingStatus({
    required this.sync,
    required this.connected,
    required this.message,
    required this.lastReading,
  });

  final CgmHistorySyncState? sync;
  final bool connected;
  final String message;
  final String? lastReading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final detailStyle = theme.textTheme.bodyMedium?.copyWith(color: muted);
    final progress = sync;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (progress == null)
          Icon(Icons.schedule_rounded, color: muted, size: 32)
        else
          SizedBox.square(
            dimension: 32,
            child: CircularProgressIndicator(
              semanticsLabel: context.l10n.diagnosticHistory,
              strokeWidth: 3,
              strokeCap: StrokeCap.round,
              backgroundColor: theme.colorScheme.outlineVariant,
              // Stored rows can include restored history. Avoid a full
              // ring while the sensor still reports an active request.
              value: switch (historySyncPercent(progress)) {
                final int percent when percent > 0 && percent < 100 =>
                  percent / 100,
                _ => null,
              },
            ),
          ),
        const SizedBox(height: 14),
        // Announce a status change once. Progress and history timestamps
        // stay available on demand without repeating every backfilled page.
        Semantics(
          container: true,
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                connected
                    ? context.l10n.stageConnected
                    : progress == null
                    ? message
                    : context.l10n.glanceSyncing,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              if (progress != null || connected) ...[
                const SizedBox(height: 4),
                Text(message, textAlign: TextAlign.center, style: detailStyle),
              ],
            ],
          ),
        ),
        if (lastReading case final time?) ...[
          const SizedBox(height: 4),
          Text(time, textAlign: TextAlign.center, style: detailStyle),
        ],
      ],
    );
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
