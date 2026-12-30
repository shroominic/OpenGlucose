import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../app_localizations_extension.dart';
import '../dashboard_chart_scale.dart';
import '../display_preferences.dart';
import '../glance_theme.dart';
import '../health_chart_presentation.dart';
import '../metrics_section.dart';
import '../weekly_recap/weekly_recap_screen.dart';
import 'coverage_progress.dart';
import 'daily_profile.dart';

/// Summaries use the core coverage gate for the selected observation window.
/// Missing or provisional readings do not become points in the daily profile.
class GlanceTrends extends StatefulWidget {
  const GlanceTrends({
    required this.readings,
    required this.preferences,
    required this.now,
    required this.isSampleData,
    this.initialTimeframe = AnalyticsTimeframe.last14d,
    this.onTimeframeChanged,
    this.showRangeColors = true,
    this.showRangeBand = true,
    this.onEditRange,
    this.onExperiments,
    super.key,
  });

  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final DateTime now;
  final bool isSampleData;
  final AnalyticsTimeframe initialTimeframe;
  final ValueChanged<AnalyticsTimeframe>? onTimeframeChanged;
  final bool showRangeColors;
  final bool showRangeBand;
  final VoidCallback? onEditRange;
  final VoidCallback? onExperiments;

  @override
  State<GlanceTrends> createState() => _GlanceTrendsState();
}

class _GlanceTrendsState extends State<GlanceTrends> {
  late AnalyticsTimeframe _timeframe = widget.initialTimeframe;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final prefs = widget.preferences;
    final now = widget.now;
    final sample = widget.isSampleData;
    final showRangeColors = widget.showRangeColors;
    final readings = trendReadings(widget.readings, prefs, now);
    final window = GlucoseAnalytics.readingsInTimeframe(
      readings,
      _timeframe,
      now: now,
    );
    final coverage = GlucoseAnalytics.assessCoverage(
      window,
      _timeframe,
      now: now,
    );
    final gaps = trendGaps(window);
    final stats = coverage.isSufficient
        ? GlucoseAnalytics.summarize(
            window,
            timeframe: _timeframe,
            bounds: prefs.targetRange,
            preFiltered: true,
          )
        : null;
    final adjusted =
        prefs.calibrationScale != 1 || prefs.calibrationOffset != 0;
    final explanation = _profileExplanation(
      context,
      _timeframe,
      prefs.chartStyle,
    );
    final range =
        '${context.localizeDecimal(prefs.targetLabel)} ${prefs.unit.label}';
    final subtitle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return LayoutBuilder(
      builder: (context, box) {
        final plotHeight = box.hasBoundedHeight
            ? (box.maxHeight * 0.35).clamp(154.0, 232.0)
            : 190.0;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: box.hasBoundedHeight ? box.maxHeight : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Text(
                        l10n.trendsReadingsInRange,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      if (stats != null) ...[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${stats.timeInRangePercent.round()}%',
                            key: const ValueKey('trendRangeValue'),
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontSize: 100,
                              height: 1.05,
                              letterSpacing: -5,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (widget.onEditRange == null)
                        Text(
                          range,
                          style: subtitle,
                          textAlign: TextAlign.center,
                        )
                      else
                        TextButton.icon(
                          onPressed: widget.onEditRange,
                          key: const ValueKey('editReferenceRange'),
                          label: Text(range, style: subtitle),
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                          ),
                          iconAlignment: IconAlignment.end,
                        ),
                      if (adjusted) Text(l10n.trendsAdjusted, style: subtitle),
                    ],
                  ),
                ),
                if (stats == null)
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 480),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.trendsCoverageHint,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 18),
                          TrendCoverageProgress(coverage: coverage),
                        ],
                      ),
                    ),
                  )
                else
                  Semantics(
                    image: true,
                    label: '${l10n.trendsProfile}. $explanation',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: plotHeight,
                        child: CustomPaint(
                          key: const ValueKey('trendDailyProfile'),
                          painter: _ProfilePainter(
                            style: prefs.chartStyle,
                            points: dailyProfile(
                              window,
                              timeframe: _timeframe,
                              now: now,
                              includeRollingSpread:
                                  prefs.chartStyle == ChartStyle.candles,
                            ),
                            bounds: prefs.targetRange,
                            low: context.localizeDecimal(prefs.targetLowLabel),
                            high: context.localizeDecimal(
                              prefs.targetHighLabel,
                            ),
                            times: _axisTimes(now, _timeframe),
                            lineColor: colors.onSurface,
                            scheme: colors,
                            showBand: widget.showRangeBand,
                            labelStyle: theme.textTheme.labelMedium!.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                            scaler: MediaQuery.textScalerOf(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (gaps != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _GapSummary(gaps: gaps, textAlign: TextAlign.center),
                  ),
                Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 480),
                    padding: const EdgeInsets.only(top: 16, bottom: 6),
                    child: GlanceSegments<AnalyticsTimeframe>(
                      selected: _timeframe,
                      values: {
                        AnalyticsTimeframe.last24h: l10n.timeframeHoursShort(
                          24,
                        ),
                        AnalyticsTimeframe.last7d: l10n.timeframeDaysShort(7),
                        AnalyticsTimeframe.last14d: l10n.timeframeDaysShort(14),
                      },
                      onChanged: (value) {
                        setState(() => _timeframe = value);
                        widget.onTimeframeChanged?.call(value);
                      },
                    ),
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    if (widget.onExperiments != null)
                      FilledButton.tonalIcon(
                        key: const ValueKey('trends-experiments'),
                        onPressed: widget.onExperiments,
                        label: Text(l10n.experimentsTitle),
                        icon: const Icon(Icons.science_outlined, size: 20),
                      ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => _TrendDetails(
                            readings: readings,
                            preferences: prefs,
                            now: now,
                            isSampleData: sample,
                            showRangeColors: showRangeColors,
                            stats: stats,
                            coverage: coverage,
                            gaps: gaps,
                            adjusted: adjusted,
                          ),
                        ),
                      ),
                      label: Text(l10n.trendsDetails),
                      icon: const Icon(Icons.chevron_right_rounded, size: 18),
                      iconAlignment: IconAlignment.end,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _profileExplanation(
  BuildContext context,
  AnalyticsTimeframe timeframe,
  ChartStyle style,
) {
  final l10n = context.l10n;
  final rolling = timeframe == AnalyticsTimeframe.last24h;
  if (style == ChartStyle.candles) {
    return rolling
        ? l10n.trendsDayCandlesDescription
        : l10n.trendsDailyCandlesDescription;
  }
  return rolling ? l10n.trendsDayDescription : l10n.trendsDailyDescription;
}

List<String> _axisTimes(DateTime now, AnalyticsTimeframe timeframe) {
  final rolling = timeframe == AnalyticsTimeframe.last24h;
  final start = rolling
      ? now.toLocal().subtract(timeframe.duration)
      : DateTime.utc(2000);
  final format = DateFormat.Hm();
  return [
    for (var i = 0; i <= 24; i += 6)
      format.format(start.add(Duration(hours: i))),
  ];
}

class _GapSummary extends StatelessWidget {
  const _GapSummary({required this.gaps, this.textAlign = TextAlign.start});

  final TrendGaps gaps;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Text(
      l10n.trendsGapSummary(
        gaps.count,
        activityDurationLabel(context, trendGapThreshold, compact: true),
        activityDurationLabel(context, gaps.longest, compact: true),
      ),
      semanticsLabel: l10n.trendsGapDescription(
        gaps.count,
        activityDurationLabel(context, trendGapThreshold),
        activityDurationLabel(context, gaps.longest),
      ),
      textAlign: textAlign,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _TrendDetails extends StatelessWidget {
  const _TrendDetails({
    required this.readings,
    required this.preferences,
    required this.now,
    required this.isSampleData,
    required this.showRangeColors,
    required this.stats,
    required this.coverage,
    required this.gaps,
    required this.adjusted,
  });

  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final DateTime now;
  final bool isSampleData;
  final bool showRangeColors;
  final GlucoseStats? stats;
  final AnalyticsCoverage coverage;
  final TrendGaps? gaps;
  final bool adjusted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final summary = stats;
    final explanation = _profileExplanation(
      context,
      coverage.timeframe,
      preferences.chartStyle,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trendsProfile)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (isSampleData)
              Text(l10n.sampleDataNotSensor, style: theme.textTheme.titleSmall),
            if (adjusted) Text(l10n.trendsAdjusted, style: muted),
            Text(
              '${l10n.readingCount(coverage.readingCount)} · ${l10n.daysRepresented} ${coverage.activeDays}',
              style: muted,
            ),
            if (gaps case final gaps?) _GapSummary(gaps: gaps),
            if (summary != null) ...[
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: [
                      for (final (amount, color) in [
                        (
                          summary.timeBelowRangePercent,
                          showRangeColors
                              ? GlanceColors.low(context)
                              : colors.onSurfaceVariant,
                        ),
                        (
                          summary.timeInRangePercent,
                          showRangeColors
                              ? GlanceColors.good(context)
                              : colors.onSurface,
                        ),
                        (
                          summary.timeAboveRangePercent,
                          showRangeColors
                              ? GlanceColors.high(context)
                              : colors.outline,
                        ),
                      ])
                        if (amount > 0)
                          Expanded(
                            flex: math.max(1, (amount * 100).round()),
                            child: ColoredBox(
                              color: color,
                              child: const SizedBox.expand(),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.trendsRangeSummary(
                  summary.timeBelowRangePercent.round(),
                  summary.timeInRangePercent.round(),
                  summary.timeAboveRangePercent.round(),
                ),
                style: muted,
              ),
              const SizedBox(height: 12),
              Text(explanation, style: muted),
            ],
            const SizedBox(height: 12),
            ListTile(
              key: const ValueKey('dashboardWeeklyRecapSection'),
              contentPadding: EdgeInsets.zero,
              title: Text(
                isSampleData ? l10n.openSampleWeeklyRecap : l10n.weeklyRecap,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => WeeklyRecapScreen(
                    readings: readings,
                    preferences: preferences,
                    now: now,
                    isSampleData: isSampleData,
                    showRangeColors: showRangeColors,
                    isAdjusted: adjusted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            MetricsSection(
              key: const ValueKey('dashboardPatternsSection'),
              readings: readings,
              preferences: preferences,
              now: now,
              fixedTimeframe: coverage.timeframe,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.style,
    required this.points,
    required this.bounds,
    required this.low,
    required this.high,
    required this.times,
    required this.lineColor,
    required this.scheme,
    required this.showBand,
    required this.labelStyle,
    required this.scaler,
  });

  final ChartStyle style;
  final List<ProfilePoint?> points;
  final GlucoseRangeBounds bounds;
  final String low;
  final String high;
  final List<String> times;
  final Color lineColor;
  final ColorScheme scheme;
  final bool showBand;
  final TextStyle labelStyle;
  final TextScaler scaler;

  TextPainter _label(String value) => TextPainter(
    text: TextSpan(text: value, style: labelStyle),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final lowLabel = _label(low);
    final highLabel = _label(high);
    final labels = times.map(_label).toList(growable: false);
    final width = size.width - math.max(lowLabel.width, highLabel.width) - 8;
    final height = size.height - labels.first.height - 12;
    if (width > 0 && height > 0) {
      final span = bounds.highMgdl - bounds.lowMgdl;
      var bottom = bounds.lowMgdl - span * .22;
      var top = bounds.highMgdl + span * .22;
      for (final point in points.nonNulls) {
        bottom = math.min(bottom, point.p05 - span * .1);
        top = math.max(top, point.p95 + span * .1);
      }
      double y(double value) => height * (top - value) / (top - bottom);

      final upper = y(bounds.highMgdl);
      final lower = y(bounds.lowMgdl);
      paintChartReferenceRange(
        canvas,
        Rect.fromLTRB(0, upper, width, lower),
        scheme: scheme,
        showBand: showBand,
      );
      final gap = math.max(lowLabel.height, highLabel.height) + 3;
      final highTop = math
          .min(upper - highLabel.height / 2, (upper + lower) / 2 - gap)
          .clamp(0.0, math.max(0.0, height - gap - lowLabel.height))
          .toDouble();
      final lowTop = math
          .max(lower - lowLabel.height / 2, highTop + gap)
          .clamp(0.0, math.max(0.0, height - lowLabel.height))
          .toDouble();
      highLabel.paint(canvas, Offset(size.width - highLabel.width, highTop));
      lowLabel.paint(canvas, Offset(size.width - lowLabel.width, lowTop));
      final stride = labels.first.width * 6.5 < width
          ? 1
          : labels.first.width * 3.5 < width
          ? 2
          : 4;
      for (var i = 0; i < labels.length; i += stride) {
        final label = labels[i];
        final left = (width * i / (labels.length - 1) - label.width / 2)
            .clamp(0, math.max<double>(0, width - label.width))
            .toDouble();
        label.paint(canvas, Offset(left, height + 10));
      }

      _paintProfile(canvas, width / points.length, y);
    }
    for (final label in [lowLabel, highLabel, ...labels]) {
      label.dispose();
    }
  }

  void _paintProfile(Canvas canvas, double step, double Function(double) y) {
    double x(int index) => step * (index + .5);
    if (style == ChartStyle.candles) {
      // Show the middle 90%, middle 50% and median of each occupied bucket.
      final halfWidth = math.min<double>(6, step * .33);
      final wick = Paint()
        ..color = lineColor.withValues(alpha: .65)
        ..strokeWidth = 1.2;
      final body = Paint()..color = lineColor.withValues(alpha: .35);
      final median = Paint()
        ..color = lineColor
        ..strokeWidth = 2;
      for (final (index, p) in points.indexed) {
        if (p == null) continue;
        final mid = x(index);
        final left = mid - halfWidth;
        final right = mid + halfWidth;
        if (p.p95 > p.p75) {
          canvas.drawLine(Offset(mid, y(p.p95)), Offset(mid, y(p.p75)), wick);
        }
        if (p.p25 > p.p05) {
          canvas.drawLine(Offset(mid, y(p.p25)), Offset(mid, y(p.p05)), wick);
        }
        if (p.p75 > p.p25) {
          canvas.drawRect(Rect.fromLTRB(left, y(p.p75), right, y(p.p25)), body);
        }
        canvas.drawLine(
          Offset(left, y(p.median)),
          Offset(right, y(p.median)),
          median,
        );
      }
      return;
    }

    // Paint each contiguous run separately. Empty buckets remain gaps.
    final ink = Paint()..color = lineColor;
    final outerBand = Paint()..color = lineColor.withValues(alpha: .065);
    final innerBand = Paint()..color = lineColor.withValues(alpha: .11);
    final radius = style == ChartStyle.dots ? math.min(2.6, step * .32) : 2.0;
    for (var start = 0; start < points.length; start++) {
      if (points[start] == null) continue;
      var last = start;
      while (last + 1 < points.length && points[last + 1] != null) {
        last++;
      }
      if (start == last) {
        // A lone occupied bucket has no adjacent point for the band path.
        // Keep its spread inside that half hour and both gaps empty.
        final p = points[start]!;
        final mid = x(start);
        final half = step * .4;
        void band(double lo, double hi, Paint paint) {
          if (lo == hi) return;
          canvas.drawRect(
            Rect.fromLTRB(mid - half, y(hi), mid + half, y(lo)),
            paint,
          );
        }

        band(p.p05, p.p95, outerBand);
        band(p.p25, p.p75, innerBand);
        canvas.drawCircle(Offset(mid, y(p.median)), radius, ink);
      } else {
        final median = style == ChartStyle.line ? Path() : null;
        final center = Path();
        final outer = Path();
        for (var i = start; i <= last; i++) {
          final p = points[i]!;
          if (i == start) {
            median?.moveTo(x(i), y(p.median));
            center.moveTo(x(i), y(p.p25));
            outer.moveTo(x(i), y(p.p05));
          } else {
            median?.lineTo(x(i), y(p.median));
            center.lineTo(x(i), y(p.p25));
            outer.lineTo(x(i), y(p.p05));
          }
        }
        for (var i = last; i >= start; i--) {
          final p = points[i]!;
          center.lineTo(x(i), y(p.p75));
          outer.lineTo(x(i), y(p.p95));
        }
        canvas.drawPath(outer..close(), outerBand);
        canvas.drawPath(center..close(), innerBand);
        if (median == null) {
          for (var i = start; i <= last; i++) {
            canvas.drawCircle(Offset(x(i), y(points[i]!.median)), radius, ink);
          }
        } else {
          canvas.drawPath(
            median,
            Paint()
              ..color = lineColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..strokeJoin = StrokeJoin.round
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      start = last;
    }
  }

  @override
  bool shouldRepaint(_ProfilePainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.points != points ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.scheme != scheme ||
      oldDelegate.showBand != showBand ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.scaler != scaler ||
      oldDelegate.bounds != bounds ||
      oldDelegate.low != low ||
      oldDelegate.high != high;
}
