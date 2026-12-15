import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_language_controller.dart';
import 'app_localizations_extension.dart';
import 'glance_theme.dart';
import 'session_presentation.dart';

/// Self-contained sensor lifecycle details card for Current sensor settings.
///
/// Renders, from the session timing alone (no extra wiring):
///  - sensor age, life used, and time remaining when known (progress arc),
///  - the warmup countdown while the sensor is warming up,
///  - a heads-up banner when the sensor is expiring soon,
///  - a full offboarding state (replace prompt) when the sensor has expired,
///  - the last-sync time.
///
/// Stateless: it recomputes the lifecycle on every parent rebuild. The
/// parent rebuilds on each controller notification, so the countdown/age stay
/// fresh without this widget owning a perpetual timer (which would break
/// `pumpAndSettle` in widget tests). [clock] is injectable for deterministic
/// tests.
class SensorLifecycleCard extends StatelessWidget {
  const SensorLifecycleCard({
    super.key,
    required this.snapshot,
    this.latestReading,
    this.onReplaceSensor,
    this.clock,
    this.outerPadding = const EdgeInsets.fromLTRB(20, 16, 20, 0),
  });

  final CgmSessionSnapshot snapshot;
  final CgmReading? latestReading;

  /// Invoked when the user taps "Replace sensor" in the expired state. Wire to
  /// the disconnect/rescan flow. When null the button is hidden.
  final VoidCallback? onReplaceSensor;

  /// Injectable clock for tests; defaults to [DateTime.now].
  final DateTime Function()? clock;

  /// Space around the lifecycle card. Settings can place it flush inside an
  /// already padded page.
  final EdgeInsetsGeometry outerPadding;

  @override
  Widget build(BuildContext context) {
    final now = (clock ?? DateTime.now)();
    final lifecycle = computeSensorLifecycle(
      snapshot,
      latestReading: latestReading,
      now: now,
    );

    if (lifecycle.phase == SensorLifecyclePhase.unknown) {
      final l10n = context.l10n;
      return Padding(
        padding: outerPadding,
        child: Card(
          key: ValueKey<String>('sensorLifecycleCard'),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.schedule_rounded,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.sensorLifecycle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(l10n.sensorLifecycleUnknownBody),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: outerPadding,
      child: Card(
        key: const ValueKey<String>('sensorLifecycleCard'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: lifecycle.isExpired
              ? _ExpiredOffboarding(
                  lifecycle: lifecycle,
                  lastReadingAt: latestReading?.recordedAt,
                  now: now,
                  onReplaceSensor: onReplaceSensor,
                )
              : _ActiveLifecycle(
                  lifecycle: lifecycle,
                  lastSyncAt: snapshot.historySync.lastSyncAt,
                  now: now,
                ),
        ),
      ),
    );
  }
}

class _ActiveLifecycle extends StatelessWidget {
  const _ActiveLifecycle({
    required this.lifecycle,
    required this.lastSyncAt,
    required this.now,
  });

  final SensorLifecycle lifecycle;
  final DateTime? lastSyncAt;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final language = context.appLanguage;
    final warmup = lifecycle.warmup;
    final isWarming = lifecycle.isWarmingUp && warmup != null;

    final accent = lifecycle.isExpiringSoon || isWarming
        ? GlanceColors.high(context)
        : theme.colorScheme.onSurface;

    final total = lifecycle.totalLife;
    final remaining = lifecycle.remaining;
    final remainingText = remaining == null
        ? l10n.lifeRemainingUnavailable
        : compactDurationText(remaining, language: language);
    final ageText = compactDurationText(lifecycle.age, language: language);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            Text(
              l10n.sensorLifecycle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            _LifecyclePill(
              label: isWarming
                  ? l10n.warmingUp
                  : lifecycle.isExpiringSoon
                  ? l10n.expiringSoon
                  : l10n.active,
              color: accent,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            _LifeRing(
              fraction: isWarming
                  ? warmup.elapsedMinutes / warmup.totalMinutes
                  : lifecycle.lifeUsedFraction,
              accent: accent,
              centerTop: isWarming
                  ? '${warmup.remainingMinutes}'
                  : '${lifecycle.lifeUsedPercent}%',
              centerBottom: isWarming ? l10n.minutesShort : l10n.lifeUsed,
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (isWarming) ...<Widget>[
                    _LifeStatRow(
                      label: l10n.warmup,
                      value: l10n.warmupTimeLeft(warmup.remainingMinutes),
                    ),
                    if (lifecycle.sessionStart != null)
                      _LifeStatRow(label: l10n.sensorAge, value: ageText),
                  ] else ...<Widget>[
                    _LifeStatRow(
                      label: l10n.timeRemaining,
                      value: remainingText,
                      emphasize: lifecycle.isExpiringSoon,
                    ),
                    _LifeStatRow(label: l10n.sensorAge, value: ageText),
                  ],
                  if (total != null)
                    _LifeStatRow(
                      label: l10n.totalLife,
                      value: total == Duration(days: total.inDays)
                          ? l10n.sensorTotalLife(total.inDays)
                          : compactDurationText(total, language: language),
                    ),
                  _LifeStatRow(
                    label: l10n.lastSync,
                    value: _lastSyncValue(context, lastSyncAt, now: now),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (isWarming) ...<Widget>[
          const SizedBox(height: 14),
          _InfoBanner(
            color: accent,
            icon: Icons.hourglass_top_rounded,
            text: l10n.sensorWarmupLifecycleBanner,
          ),
        ] else if (lifecycle.isExpiringSoon) ...<Widget>[
          const SizedBox(height: 14),
          _InfoBanner(
            color: accent,
            icon: Icons.notifications_active_rounded,
            text: l10n.sensorExpiringSoonBanner(remainingText),
          ),
        ],
      ],
    );
  }
}

class _ExpiredOffboarding extends StatelessWidget {
  const _ExpiredOffboarding({
    required this.lifecycle,
    required this.lastReadingAt,
    required this.now,
    required this.onReplaceSensor,
  });

  final SensorLifecycle lifecycle;
  final DateTime? lastReadingAt;
  final DateTime now;
  final VoidCallback? onReplaceSensor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final expiredColor = GlanceColors.low(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.event_busy_rounded, color: expiredColor, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.sensorExpired,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: expiredColor,
                ),
              ),
            ),
            _LifecyclePill(label: l10n.expired, color: expiredColor),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.sensorExpiredDetails,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        _InfoBanner(
          color: expiredColor,
          icon: Icons.history_toggle_off_rounded,
          text: lastReadingAt == null
              ? l10n.lastReadingPreservedBelow
              : l10n.lastReadingAndHistoryPreserved(
                  _lastSyncValue(context, lastReadingAt, now: now),
                ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.nextSteps,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        _OffboardingStep(index: 1, text: l10n.replaceExpiredSensorStep),
        _OffboardingStep(index: 2, text: l10n.applyReplacementSensorStep),
        _OffboardingStep(index: 3, text: l10n.startNewSensorSessionStep),
        if (onReplaceSensor != null) ...<Widget>[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey<String>('replaceSensorButton'),
              onPressed: onReplaceSensor,
              style: FilledButton.styleFrom(
                backgroundColor: expiredColor,
                foregroundColor: theme.colorScheme.surface,
              ),
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: Text(l10n.replaceSensor),
            ),
          ),
        ],
      ],
    );
  }
}

class _OffboardingStep extends StatelessWidget {
  const _OffboardingStep({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifeRing extends StatelessWidget {
  const _LifeRing({
    required this.fraction,
    required this.accent,
    required this.centerTop,
    required this.centerBottom,
  });

  final double fraction;
  final Color accent;
  final String centerTop;
  final String centerBottom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          SizedBox(
            width: 84,
            height: 84,
            child: CircularProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              strokeWidth: 8,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    centerTop,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                      color: accent,
                    ),
                  ),
                  Text(
                    centerBottom,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifeStatRow extends StatelessWidget {
  const _LifeStatRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: emphasize ? GlanceColors.high(context) : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecyclePill extends StatelessWidget {
  const _LifecyclePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.color,
    required this.icon,
    required this.text,
  });

  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Exposed for completeness so callers can format the sensor start timestamp
/// identically to the rest of the dashboard if needed.
String sensorStartLabel(
  DateTime? sessionStart, {
  Locale locale = const Locale('en'),
}) {
  if (sessionStart == null) {
    return '--';
  }
  final localeName = AppLanguage.fromLocale(locale).locale.languageCode;
  return DateFormat.MMMd(localeName).add_Hm().format(sessionStart.toLocal());
}

String _lastSyncValue(
  BuildContext context,
  DateTime? lastSyncAt, {
  required DateTime now,
}) {
  final l10n = context.l10n;
  if (lastSyncAt == null) {
    return l10n.notYet;
  }
  final elapsed = now.difference(lastSyncAt.toLocal());
  if (elapsed.isNegative || elapsed < const Duration(seconds: 45)) {
    return l10n.justNow;
  }
  if (elapsed < const Duration(hours: 1)) {
    return l10n.minutesAgo(elapsed.inMinutes);
  }
  if (elapsed < const Duration(days: 1)) {
    return l10n.hoursAgo(elapsed.inHours);
  }
  return l10n.daysAgo(elapsed.inDays);
}
