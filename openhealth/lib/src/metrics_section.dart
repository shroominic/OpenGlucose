import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'display_preferences.dart';
import 'glance_theme.dart';

/// Explainable, wellness-framed metrics section for the dashboard.
///
/// Renders Time-in-Range, variability (CV/SD), average, an estimated
/// GMI-style indicator and a spike count for a selectable timeframe, each with
/// a one-line plain-language explanation. These are observations and patterns
/// for self-experimentation, not medical metrics or diagnosis.
class MetricsSection extends StatefulWidget {
  const MetricsSection({
    super.key,
    required this.readings,
    required this.preferences,
    this.now,
    this.fixedTimeframe,
  });

  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final DateTime? now;

  /// In a profile drill-down the parent owns the selected window.
  final AnalyticsTimeframe? fixedTimeframe;

  @override
  State<MetricsSection> createState() => _MetricsSectionState();
}

class _MetricsSectionState extends State<MetricsSection> {
  AnalyticsTimeframe _selected = AnalyticsTimeframe.last24h;
  AnalyticsTimeframe get _timeframe => widget.fixedTimeframe ?? _selected;

  String _formatGlucose(double mgdl) {
    final value = widget.preferences.unit.convertFromMgdl(mgdl);
    final text = context.localizeDecimal(
      widget.preferences.formatDisplayValue(value),
    );
    return '$text ${widget.preferences.unit.label}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final stats = GlucoseAnalytics.summarize(
      widget.readings,
      timeframe: _timeframe,
      bounds: widget.preferences.targetRange,
      now: widget.now,
    );
    final coverage = GlucoseAnalytics.assessCoverage(
      widget.readings,
      _timeframe,
      now: widget.now,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.patterns, style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            if (widget.fixedTimeframe == null)
              _TimeframeSelector(
                value: _timeframe,
                onChanged: (value) => setState(() => _selected = value),
              )
            else
              Text(_analyticsTimeframeLabel(context, _timeframe)),
            const SizedBox(height: 8),
            Text(
              l10n.patternsDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            if (!coverage.isSufficient)
              _InsufficientCoverage(coverage: coverage)
            else
              Column(
                children: <Widget>[
                  _MetricRow(
                    label: l10n.timeInRange,
                    value: '${stats.timeInRangePercent.round()}%',
                    explanation: l10n.timeInRangeExplanation(
                      _formatGlucose(stats.bounds.lowMgdl),
                      _formatGlucose(stats.bounds.highMgdl),
                    ),
                  ),
                  _MetricRow(
                    label: l10n.belowAbove,
                    value:
                        '${stats.timeBelowRangePercent.round()}% / '
                        '${stats.timeAboveRangePercent.round()}%',
                    explanation: l10n.belowAboveExplanation,
                  ),
                  _MetricRow(
                    label: l10n.average,
                    value: _formatGlucose(stats.averageMgdl!),
                    explanation: l10n.averageExplanation,
                  ),
                  _MetricRow(
                    label: l10n.variabilityCv,
                    value: stats.coefficientOfVariationPercent == null
                        ? l10n.unavailable
                        : '${stats.coefficientOfVariationPercent!.toStringAsFixed(0)}%',
                    explanation: l10n.variabilityExplanation(
                      stats.standardDeviationMgdl == null
                          ? l10n.unavailable
                          : _formatGlucose(stats.standardDeviationMgdl!),
                    ),
                  ),
                  if (_timeframe == AnalyticsTimeframe.last14d)
                    _MetricRow(
                      label: l10n.estimatedGmi,
                      value:
                          '~${context.localizeDecimal(stats.estimatedGmiPercent!.toStringAsFixed(1))}%',
                      explanation: l10n.estimatedGmiExplanation,
                    ),
                  _MetricRow(
                    label: l10n.spikes,
                    value: '${stats.spikeCount}',
                    explanation: l10n.spikesExplanation(
                      _formatGlucose(stats.bounds.highMgdl),
                    ),
                    isLast: true,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _InsufficientCoverage extends StatelessWidget {
  const _InsufficientCoverage({required this.coverage});

  final AnalyticsCoverage coverage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Container(
      key: const ValueKey<String>('patternsInsufficientData'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.hourglass_empty_rounded,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.patternsInsufficientCoverage(
                _analyticsTimeframeLabel(context, coverage.timeframe),
                coverage.readingCount,
                coverage.activeDays,
                coverage.minimumReadings,
                coverage.minimumActiveDays,
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeframeSelector extends StatelessWidget {
  const _TimeframeSelector({required this.value, required this.onChanged});

  final AnalyticsTimeframe value;
  final ValueChanged<AnalyticsTimeframe> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlanceSegments<AnalyticsTimeframe>(
      selected: value,
      onChanged: onChanged,
      values: {
        for (final timeframe in AnalyticsTimeframe.values)
          timeframe: _analyticsTimeframeLabel(context, timeframe),
      },
    );
  }
}

String _analyticsTimeframeLabel(
  BuildContext context,
  AnalyticsTimeframe timeframe,
) {
  final l10n = context.l10n;
  return switch (timeframe) {
    AnalyticsTimeframe.last24h => l10n.timeframeHoursShort(24),
    AnalyticsTimeframe.last7d => l10n.timeframeDaysShort(7),
    AnalyticsTimeframe.last14d => l10n.timeframeDaysShort(14),
  };
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.explanation,
    this.isLast = false,
  });

  final String label;
  final String value;
  final String explanation;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            explanation,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
