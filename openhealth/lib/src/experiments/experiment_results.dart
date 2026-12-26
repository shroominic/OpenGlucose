import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../display_preferences.dart';
import '../glance_theme.dart';
import '../journal/meal_glucose.dart';
import 'experiment_analysis.dart';

/// Only the newest pair supplies the individual traces. Earlier matching
/// trials contribute to the summary, never to the plotted points.
class ExperimentResults extends StatelessWidget {
  const ExperimentResults({
    required this.data,
    required this.journal,
    required this.pairs,
    required this.firstLabel,
    required this.secondLabel,
    super.key,
  });

  final MealGlucoseData data;
  final List<HealthEvent> journal;
  final List<TrialMeals> pairs;
  final String firstLabel;
  final String secondLabel;

  static bool canCompare({
    required MealGlucoseData data,
    required List<HealthEvent> journal,
    required TrialMeals pair,
  }) => assessTrial(data, journal, pair) is ComparableTrial;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final result = pairs.isEmpty
        ? TrialIssue.missing
        : assessTrial(data, journal, pairs.first);
    if (result is TrialIssue) {
      return Text(switch (result) {
        TrialIssue.missing => l.trialUnavailable,
        TrialIssue.separateDays => l.trialSeparateDays,
        TrialIssue.waiting => l.mealGlucoseWaiting,
        TrialIssue.overlap => l.mealGlucoseOverlap,
        TrialIssue.sparse => l.mealGlucoseInsufficient,
        TrialIssue.sources => l.trialMixedSources,
      });
    }
    final pair = result as ComparableTrial;
    final differences = comparableDifferences(data, journal, pairs, pair);
    final prefs = data.preferences;
    final observations = [pair.first, pair.second];
    final accent = GlanceColors.exercise(context);
    final theme = Theme.of(context);
    String delta(double value) => prefs.mealValue(context, value, signed: true);

    return Column(
      key: const ValueKey('experiment-comparison'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _ComparisonPlot(
          title: l.trialChartTitle,
          preferences: prefs,
          accent: accent,
          hours: MealGlucoseData.policy.responseWindow.inHours,
          series: [
            for (final observation in observations)
              _trace(
                observation.postMeal,
                observation.response.mealAt,
                baseline: observation.response.baselineMgdl!,
              ),
          ],
        ),
        Text(l.trialPeakChange, style: theme.textTheme.titleMedium),
        for (final (index, observation) in observations.indexed)
          _LegendEntry(
            accent: accent,
            first: index == 0,
            label: index == 0 ? 'A · $firstLabel' : 'B · $secondLabel',
            detail:
                '${_stamp(context, observation.response.mealAt)} · '
                '${l.readingCount(observation.response.evidence.readingCount)}',
            value: delta(observation.response.peakDeltaMgdl!),
          ),
        _Summary(
          children: [
            _metric(context, l.trialDifference, delta(pair.difference)),
            if (differences.length > 1) ...[
              const Divider(),
              _metric(context, l.trialRepeats, '${differences.length}'),
              _metric(
                context,
                l.trialSmallerCount,
                '${differences.where((v) => v < 0).length} / ${differences.length}',
              ),
              _metric(
                context,
                l.trialAverageDifference,
                delta(differences.reduce((a, b) => a + b) / differences.length),
              ),
            ],
            Text(l.trialNoCause, style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// Retrospective observations, never live alarms. No imported sleep records
/// are requested or retained by the review.
class MorningReview extends StatelessWidget {
  const MorningReview({required this.data, required this.journal, super.key});

  final MealGlucoseData data;
  final List<HealthEvent> journal;

  static bool hasPattern({
    required MealGlucoseData data,
    required List<HealthEvent> journal,
  }) => reviewSleep(data, journal).where((night) => night.dip).length >= 2;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final nights = reviewSleep(data, journal);
    if (nights.length < 2) return Text(l.sleepReviewEmpty);
    final dips = nights.where((night) => night.dip).toList();
    final examples = dips.take(2);
    final prefs = data.preferences;
    final theme = Theme.of(context);
    final accent = GlanceColors.sleep(context);
    final limit =
        '${context.localizeDecimal(prefs.targetLowLabel)} ${prefs.unit.label}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          dips.length >= 2 ? l.sleepReviewRepeated : l.sleepReviewNoPattern,
          style: theme.textTheme.titleLarge,
        ),
        _metric(
          context,
          l.sleepReviewCount,
          '${dips.length} / ${nights.length}',
        ),
        if (dips.length >= 2) ...[
          _ComparisonPlot(
            key: const ValueKey('sleep-review-comparison'),
            title: l.sleepReviewChart,
            preferences: prefs,
            accent: accent,
            hours: examples
                .map(
                  (n) =>
                      n.window.end.difference(n.window.start).inMicroseconds /
                      Duration.microsecondsPerHour,
                )
                .reduce(math.max)
                .ceil(),
            series: [
              for (final night in examples)
                _trace(night.readings, night.window.start),
            ],
            sleep: true,
          ),
          Text(l.sleepReviewMinimum, style: theme.textTheme.titleMedium),
          for (final (index, night) in examples.indexed)
            _nightEntry(context, night, index == 0, accent),
        ] else if (prefs.adjusted)
          Text(l.trendsAdjusted, style: theme.textTheme.bodySmall),
        _Summary(
          children: [
            _metric(context, l.referenceLow, limit),
            Text(l.sleepReviewRule),
            Text(l.sleepReviewCaution, style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }

  Widget _nightEntry(
    BuildContext context,
    ReviewedNight night,
    bool first,
    Color accent,
  ) {
    final l = context.l10n;
    final minimum = night.readings.reduce(
      (a, b) => a.valueMgdl <= b.valueMgdl ? a : b,
    );
    return _LegendEntry(
      accent: accent,
      first: first,
      label: _stamp(context, minimum.recordedAt!),
      detail:
          '${l.journalStart} · ${_stamp(context, night.window.start)}'
          ' · ${l.readingCount(night.readings.length)}',
      value: data.preferences.mealValue(context, minimum.valueMgdl),
    );
  }
}

String _stamp(BuildContext context, DateTime at) {
  final local = at.toLocal();
  final date = MaterialLocalizations.of(context).formatShortDate(local);
  return '$date · ${TimeOfDay.fromDateTime(local).format(context)}';
}

class _Summary extends StatelessWidget {
  const _Summary({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: children,
    ),
  );
}

Widget _metric(BuildContext context, String name, String value) => Wrap(
  alignment: WrapAlignment.spaceBetween,
  spacing: 8,
  children: [
    Text(name),
    Text(value, style: Theme.of(context).textTheme.titleSmall),
  ],
);

class _LegendEntry extends StatelessWidget {
  const _LegendEntry({
    required this.accent,
    required this.first,
    required this.label,
    required this.detail,
    required this.value,
  });

  final Color accent;
  final bool first;
  final String label;
  final String detail;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = first ? theme.colorScheme.onSurfaceVariant : accent;
    return Row(
      children: [
        SizedBox(
          width: 28,
          child: Row(
            spacing: 3,
            children: [
              for (var i = 0; i < (first ? 3 : 1); i++)
                Expanded(child: Container(height: 3, color: color)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _metric(context, label, value),
              Text(
                detail,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Elapsed hours from the actual event. There is no interpolation to fill
/// the start or end of the plotted window.
List<Offset> _trace(
  List<CgmReading> readings,
  DateTime start, {
  double baseline = 0,
}) => [
  for (final reading in readings)
    Offset(
      reading.recordedAt!.difference(start).inMicroseconds /
          Duration.microsecondsPerHour,
      reading.valueMgdl - baseline,
    ),
];

class _ComparisonPlot extends StatelessWidget {
  const _ComparisonPlot({
    required this.title,
    required this.preferences,
    required this.accent,
    required this.series,
    required this.hours,
    this.sleep = false,
    super.key,
  });

  final String title;
  final DisplayPreferences preferences;
  final Color accent;
  final List<List<Offset>> series;
  final int hours;
  final bool sleep;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final values = series.expand((points) => points).map((p) => p.dy);
    final reference = sleep ? preferences.targetLowMgdl : 0.0;
    final top = math.max(reference + 5, values.reduce(math.max) + 3);
    final bottom = math.min(reference - 5, values.reduce(math.min) - 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(
          '$title · ${preferences.unit.label}',
          style: theme.textTheme.titleSmall,
        ),
        if (preferences.adjusted) Text(l.trendsAdjusted, style: muted),
        // Each series has a full text equivalent in the legend below.
        ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: CustomPaint(
                        size: const Size(double.infinity, 140),
                        painter: _PlotPainter(
                          series: series,
                          hours: hours,
                          top: top,
                          bottom: bottom,
                          accent: accent,
                          colors: colors,
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            sleep ? l.timeframeHoursShort(0) : l.trialFirstBite,
                            style: muted,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            hours.isEven
                                ? l.timeframeHoursShort(hours ~/ 2)
                                : '',
                            textAlign: TextAlign.center,
                            style: muted,
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            l.timeframeHoursShort(hours),
                            textAlign: TextAlign.end,
                            style: muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 164,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final tick in [top, (top + bottom) / 2, bottom])
                      Text(
                        preferences.mealValue(context, tick, showUnit: false),
                        style: muted,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlotPainter extends CustomPainter {
  _PlotPainter({
    required this.series,
    required this.hours,
    required this.top,
    required this.bottom,
    required this.accent,
    required this.colors,
  });

  final List<List<Offset>> series;
  final int hours;
  final double top;
  final double bottom;
  final Color accent;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = colors.outlineVariant;
    for (final y in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.5;
    // Draw the dashed line last so matching curves remain distinguishable.
    for (final (index, points) in series.reversed.indexed) {
      final path = Path()
        ..addPolygon([
          for (final point in points)
            Offset(
              point.dx / hours * size.width,
              (top - point.dy) / (top - bottom) * size.height,
            ),
        ], false);
      if (index == 1) {
        ink.color = colors.onSurfaceVariant;
        for (final metric in path.computeMetrics()) {
          for (var i = 0.0; i < metric.length; i += 10) {
            canvas.drawPath(metric.extractPath(i, i + 6), ink);
          }
        }
      } else {
        canvas.drawPath(path, ink..color = accent);
      }
    }
  }

  @override
  bool shouldRepaint(_PlotPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.colors != colors ||
      oldDelegate.accent != accent;
}
