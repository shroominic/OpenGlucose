import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';

/// Show the independent requirements for the exact window being summarized.
/// A large number of readings cannot compensate for a short observation span.
class TrendCoverageProgress extends StatelessWidget {
  const TrendCoverageProgress({super.key, required this.coverage});

  final AnalyticsCoverage coverage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final span = coverage.observedSpan;
    final minimum = coverage.minimumObservedSpan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Requirement(
          label: l10n.readings,
          current: '${coverage.readingCount}',
          minimum: '${coverage.minimumReadings}',
          fraction: coverage.readingCount / coverage.minimumReadings,
        ),
        // A single date is guaranteed as soon as there is a reading.
        if (coverage.minimumActiveDays > 1) ...[
          const SizedBox(height: 16),
          _Requirement(
            label: l10n.daysRepresented,
            current: '${coverage.activeDays}',
            minimum: '${coverage.minimumActiveDays}',
            fraction: coverage.activeDays / coverage.minimumActiveDays,
          ),
        ],
        const SizedBox(height: 16),
        _Requirement(
          label: l10n.trendsCoverageSpan,
          current: _duration(context, span),
          minimum: _duration(context, minimum),
          spokenCurrent: _duration(context, span, spoken: true),
          spokenMinimum: _duration(context, minimum, spoken: true),
          fraction: span.inMicroseconds / minimum.inMicroseconds,
        ),
      ],
    );
  }

  // Truncate the display, never round a partial interval up to its threshold.
  String _duration(
    BuildContext context,
    Duration value, {
    bool spoken = false,
  }) {
    final l10n = context.l10n;
    final days = value.inDays;
    final hours = value.inHours.remainder(Duration.hoursPerDay);
    final minutes = value.inMinutes.remainder(Duration.minutesPerHour);
    return [
      if (days > 0)
        spoken ? l10n.sensorTotalLife(days) : l10n.timeframeDaysShort(days),
      if (hours > 0 || value.inMinutes == 0)
        spoken ? l10n.durationHours(hours) : l10n.timeframeHoursShort(hours),
      if (days == 0 && minutes > 0)
        spoken
            ? l10n.trendsCoverageMinutes(minutes)
            : l10n.timeframeMinutesShort(minutes),
    ].join(' ');
  }
}

class _Requirement extends StatelessWidget {
  const _Requirement({
    required this.label,
    required this.current,
    required this.minimum,
    required this.fraction,
    this.spokenCurrent,
    this.spokenMinimum,
  });

  final String label;
  final String current;
  final String minimum;
  final double fraction;
  final String? spokenCurrent;
  final String? spokenMinimum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: label,
      value: context.l10n.trendsCoverageValue(
        spokenCurrent ?? current,
        spokenMinimum ?? minimum,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (fraction >= 1) ...[
                    const Icon(Icons.check_rounded, size: 16),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      '$current / $minimum',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            color: colors.onSurface,
            backgroundColor: colors.outlineVariant,
            minHeight: 6,
            borderRadius: BorderRadius.circular(6),
          ),
        ],
      ),
    );
  }
}
