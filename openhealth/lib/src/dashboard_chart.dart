import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'app_localizations_extension.dart';
import 'dashboard_chart_events.dart';
import 'dashboard_chart_series.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'glance_theme.dart';

class CgmDashboardChart extends StatefulWidget {
  const CgmDashboardChart({
    super.key,
    required this.readings,
    required this.preferences,
    required this.historySync,
    this.events = const [],
    this.onEventTap,
    this.onReadingSelected,
    this.selectedReading,
    this.selectedGap,
    this.onGapSelected,
    this.initialHours = 3,
    this.showRangeBand = true,
    this.showRangeColors = true,
    this.showEvents = true,
    this.eventColors = true,
    this.compact = false,
    this.muted = false,
    this.now,
  });

  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final CgmHistorySyncState historySync;
  final List<HealthEvent> events;
  final ValueChanged<List<HealthEvent>>? onEventTap;

  /// With a callback, selection is owned by the dashboard's numeric readout.
  /// Without one the standalone chart displays a tooltip during the gesture.
  final ValueChanged<CgmReading?>? onReadingSelected;
  final CgmReading? selectedReading;
  final DateTime? selectedGap;
  final ValueChanged<DateTime>? onGapSelected;
  final int initialHours;
  final bool showRangeBand;
  final bool showRangeColors;
  final bool showEvents;
  final bool eventColors;
  final bool compact;
  final bool muted;

  /// Leave null for an archive. A live chart ends at [now], leaving any
  /// unobserved time after the final reading blank.
  final DateTime? now;

  @override
  State<CgmDashboardChart> createState() => _CgmDashboardChartState();
}

class _CgmDashboardChartState extends State<CgmDashboardChart> {
  late int _minutes = widget.initialHours * 60;
  CgmReading? _tooltip;

  @override
  void didUpdateWidget(CgmDashboardChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialHours != oldWidget.initialHours) {
      _minutes = widget.initialHours * 60;
      _tooltip = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = ChartSeries(
      readings: widget.readings,
      preferences: widget.preferences,
      minutes: _minutes,
      now: widget.now,
    );
    return Column(
      children: [
        Expanded(
          // The dashboard readout owns sync progress. Keep empty periods
          // and the time selector available while older history loads.
          child:
              !widget.compact &&
                  series.samples.isEmpty &&
                  widget.historySync.inProgress
              ? const Center(child: CircularProgressIndicator.adaptive())
              : _plot(series),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _controls(series),
        ),
      ],
    );
  }

  Widget _controls(ChartSeries series) {
    final l10n = context.l10n;
    final extra = {
      if (series.historyMinutes >= 3 * 1440)
        3 * 1440: l10n.timeframeDaysShort(3),
      if (series.historyMinutes >= 7 * 1440)
        7 * 1440: l10n.timeframeDaysShort(7),
      0: l10n.timeframeAll,
    };
    final hours = {
      for (final hour in DesignPreferences.windows)
        hour * 60: hour == 24 && !widget.compact
            ? l10n.timeframeDaysShort(1)
            : l10n.timeframeHoursShort(hour),
    };
    if (!widget.compact) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GlanceSegments<int>(
          values: {...hours, ...extra},
          selected: _minutes,
          onChanged: _setWindow,
        ),
      );
    }
    final longRange = extra.containsKey(_minutes);
    return Row(
      children: [
        Expanded(
          child: GlanceSegments<int>(
            values: hours,
            selected: _minutes,
            onChanged: _setWindow,
          ),
        ),
        if (series.historyMinutes > 1440 || longRange)
          PopupMenuButton<int>(
            tooltip: l10n.chartMorePeriods,
            initialValue: longRange ? _minutes : null,
            onSelected: _setWindow,
            icon: longRange
                ? Text(
                    extra[_minutes]!,
                    style: Theme.of(context).textTheme.labelLarge,
                  )
                : const Icon(Icons.more_horiz_rounded),
            itemBuilder: (context) => [
              for (final entry in extra.entries)
                PopupMenuItem(value: entry.key, child: Text(entry.value)),
            ],
          ),
      ],
    );
  }

  void _setWindow(int minutes) {
    setState(() {
      _minutes = minutes;
      _tooltip = null;
    });
    if (widget.selectedReading != null || widget.selectedGap != null) {
      widget.onReadingSelected?.call(null);
    }
  }

  CgmReading? get _selection =>
      widget.onReadingSelected == null ? _tooltip : widget.selectedReading;

  void _choose(CgmReading? reading) {
    if (_selection == reading && widget.selectedGap == null) return;
    final onSelect = widget.onReadingSelected;
    if (onSelect == null) {
      setState(() => _tooltip = reading);
    } else {
      onSelect(reading);
    }
    if (reading != null) unawaited(HapticFeedback.selectionClick());
  }

  Widget _plot(ChartSeries series) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).languageCode;
    final preferences = widget.preferences;
    final unit = preferences.unit;
    final decimals = unit == GlucoseUnit.mgdl ? 0 : 1;
    final low = unit.convertFromMgdl(preferences.targetLowMgdl);
    final high = unit.convertFromMgdl(preferences.targetHighMgdl);
    final points = series.samples;
    final last = points.lastOrNull?.reading.recordedAt;
    final muted =
        widget.muted ||
        (widget.now != null &&
            (last == null ||
                widget.now!.difference(last) > const Duration(minutes: 10)));
    final showEvents =
        widget.showEvents &&
        series.usesClock &&
        widget.onEventTap != null &&
        widget.events.any((e) => ChartEventLayout.inWindow(e, series));
    final selected = _selection;
    final index = selected == null
        ? -1
        : points.indexWhere(
            (p) =>
                p.reading == selected ||
                (p.reading.recordedAt == selected.recordedAt &&
                    p.reading.sensorMinute == selected.sensorMinute),
          );
    final selectedPoint = index < 0 ? null : points[index];
    final textStyle = theme.textTheme.labelMedium!.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w400,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final date = DateFormat.MMMd(locale).add_Hm();
    String description(ChartSample sample) {
      final timestamp = sample.reading.recordedAt;
      return [
        '${sample.value.toStringAsFixed(decimals)} ${unit.label}',
        if (sample.reading.isDisplayProvisional) l10n.chartProvisional,
        if (timestamp != null)
          date.format(timestamp.toLocal())
        else
          l10n.chartMinute(sample.reading.sensorMinute!),
      ].join(' · ');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final labelHeight = scaler.scale(textStyle.fontSize!) * 1.5;
        final right = math.max(33, scaler.scale(29) + 6);
        final eventHeight = showEvents ? DashboardChartEvents.height : 0.0;
        final plot = Rect.fromLTWH(
          5,
          8 + eventHeight,
          math.max(1, size.width - right - 5),
          math.max(
            1,
            size.height - 24 - labelHeight - eventHeight,
          ),
        );
        final layout = showEvents
            ? ChartEventLayout(
                series: series,
                plot: plot,
                events: widget.events,
              )
            : null;
        final paints = _ChartPainter(
          plot: plot,
          guides: layout?.guides ?? const [],
          series: series,
          low: low,
          high: high,
          decimals: decimals,
          scheme: scheme,
          labelStyle: textStyle,
          textScaler: scaler,
          selectedIndex: index,
          style: preferences.chartStyle,
          muted: muted,
          showRangeBand: widget.showRangeBand,
          lowColor: widget.showRangeColors
              ? GlanceColors.low(context)
              : scheme.onSurface,
          highColor: widget.showRangeColors
              ? GlanceColors.high(context)
              : scheme.onSurface,
        );

        void inspect(Offset position) {
          final fraction = ((position.dx - plot.left) / plot.width).clamp(
            0.0,
            1.0,
          );
          final nearest = series.nearest(fraction);
          if (nearest == null &&
              series.usesClock &&
              widget.onGapSelected != null) {
            final at =
                series.start + ((series.end - series.start) * fraction).round();
            widget.onGapSelected!(
              DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
            );
            return;
          }
          _choose(nearest == null ? null : points[nearest].reading);
        }

        final painting = CustomPaint(
          painter: paints,
          child: const SizedBox.expand(),
        );
        final current = index >= 0 ? index : points.length - 1;
        final slider = Semantics(
          label: l10n.glucoseHistory,
          slider: points.length > 1,
          value: widget.selectedGap != null
              ? l10n.chartMissingReading
              : current < 0
              ? null
              : description(points[current]),
          increasedValue: current + 1 < points.length
              ? description(points[current + 1])
              : null,
          decreasedValue: current > 0 ? description(points[current - 1]) : null,
          onIncrease: current + 1 < points.length
              ? () => _choose(points[current + 1].reading)
              : null,
          onDecrease: current > 0
              ? () => _choose(points[current - 1].reading)
              : null,
          child: widget.onReadingSelected == null
              ? Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => inspect(e.localPosition),
                  onPointerMove: (e) => inspect(e.localPosition),
                  onPointerUp: (_) => _choose(null),
                  onPointerCancel: (_) => _choose(null),
                  child: painting,
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => inspect(d.localPosition),
                  onHorizontalDragStart: (d) => inspect(d.localPosition),
                  onHorizontalDragUpdate: (d) => inspect(d.localPosition),
                  child: painting,
                ),
        );

        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: plot.bottom + 6,
              child: points.isEmpty
                  ? Padding(
                      padding: EdgeInsets.only(top: eventHeight),
                      child: Center(
                        child: Text(
                          l10n.chartNoReadings,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : slider,
            ),
            if (layout != null)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: eventHeight,
                child: DashboardChartEvents(
                  plot: plot,
                  layout: layout,
                  colors: widget.eventColors,
                  onTap: widget.onEventTap!,
                ),
              ),
            if (series.start != series.end && (points.isNotEmpty || showEvents))
              Positioned(
                left: 0,
                width: plot.right + 4,
                bottom: 0,
                child: _axis(series, textStyle, plot.width, locale),
              ),
            if (widget.onReadingSelected == null && selectedPoint != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.inverseSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          description(selectedPoint),
                          style: textStyle.copyWith(
                            color: scheme.onInverseSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _axis(
    ChartSeries series,
    TextStyle style,
    double width,
    String locale,
  ) {
    final l10n = context.l10n;
    final multiDay = series.end - series.start > Duration.microsecondsPerDay;
    final format = multiDay ? DateFormat.MMMd(locale) : DateFormat.Hm(locale);
    final maxWidth = MediaQuery.textScalerOf(context).scale(multiDay ? 76 : 60);
    final count = (width / maxWidth).floor().clamp(2, 4);
    String label(int i) {
      if (i == count - 1 && widget.now != null && series.usesClock) {
        return l10n.glanceNow;
      }
      final pos =
          series.start +
          ((series.end - series.start) * i / (count - 1)).round();
      if (!series.usesClock) {
        return l10n.chartAxisMinute(pos ~/ Duration.microsecondsPerMinute);
      }
      return format.format(DateTime.fromMicrosecondsSinceEpoch(pos));
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < count; i++)
          Flexible(
            child: Text(
              label(i),
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.plot,
    required this.guides,
    required this.series,
    required this.low,
    required this.high,
    required this.decimals,
    required this.scheme,
    required this.labelStyle,
    required this.textScaler,
    required this.selectedIndex,
    required this.style,
    required this.muted,
    required this.showRangeBand,
    required this.lowColor,
    required this.highColor,
  });

  final Rect plot;
  final List<({double x, int index})> guides;
  final ChartSeries series;
  final double low;
  final double high;
  final int decimals;
  final ColorScheme scheme;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final int selectedIndex;
  final ChartStyle style;
  final bool muted;
  final bool showRangeBand;
  final Color lowColor;
  final Color highColor;

  @override
  void paint(Canvas canvas, Size size) {
    final samples = series.samples;
    if (samples.isEmpty) return;
    var minValue = low;
    var maxValue = high;
    for (final sample in samples) {
      minValue = math.min(sample.value, minValue);
      maxValue = math.max(sample.value, maxValue);
    }
    final padding = (maxValue - minValue) * .15;
    double y(double value) =>
        plot.top +
        plot.height *
            (maxValue + padding - value) /
            (maxValue - minValue + 2 * padding);
    final top = y(high);
    final bottom = y(low);
    if (showRangeBand) {
      canvas.drawRect(
        Rect.fromLTRB(plot.left, top, plot.right, bottom),
        Paint()..color = scheme.surfaceContainer,
      );
    }
    for (final limit in [high, low]) {
      final dy = y(limit);
      canvas.drawLine(
        Offset(plot.left, dy),
        Offset(plot.right, dy),
        Paint()
          ..color = scheme.outlineVariant
          ..strokeWidth = .8,
      );
      final text = TextPainter(
        text: TextSpan(
          text: limit.toStringAsFixed(decimals),
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      text.paint(canvas, Offset(size.width - text.width, dy - text.height / 2));
      text.dispose();
    }
    final points = [
      for (final sample in samples)
        Offset(
          plot.left + series.fraction(sample.position) * plot.width,
          y(sample.value),
        ),
    ];
    Color color(int i) => muted || samples[i].reading.isDisplayProvisional
        ? scheme.onSurfaceVariant
        : samples[i].value > high
        ? highColor
        : samples[i].value < low
        ? lowColor
        : scheme.onSurface;
    bool joined(int i) =>
        i > 0 &&
        samples[i].position - samples[i - 1].position <= series.maxStep;
    // Draw behind the glucose trace, never across the rest of the plot.
    // Only the short shoulder below the badge shifts to the sample's x.
    final guidePaint = Paint()
      ..color = scheme.onSurfaceVariant.withValues(alpha: .58)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (final guide in guides) {
      if (guide.index == selectedIndex) continue;
      final point = points[guide.index];
      const start = ChartEventLayout.target - 2;
      for (var dy = start; dy < point.dy - 7; dy += 5) {
        final t = ((dy - start) / (plot.top - start)).clamp(0.0, 1.0);
        final dx = guide.x + (point.dx - guide.x) * t;
        canvas.drawLine(Offset(dx, dy), Offset(dx, dy + 1.5), guidePaint);
      }
    }
    final paint = Paint()..strokeCap = StrokeCap.round;
    if (style == ChartStyle.line) {
      final path = Path();
      Path? provisional;
      Path? previousPath;
      for (var i = 0; i < points.length; i++) {
        final p = points[i];
        if (!joined(i)) {
          previousPath = null;
          if (i == points.length - 1 || !joined(i + 1)) {
            canvas.drawCircle(p, 2.2, paint..color = color(i));
          }
          continue;
        }
        // A historical page can consist entirely of provisional samples.
        // Mute those spans without drawing a halo around every observation.
        final segment =
            samples[i].reading.isDisplayProvisional ||
                samples[i - 1].reading.isDisplayProvisional
            ? (provisional ??= Path())
            : path;
        if (segment != previousPath) {
          segment.moveTo(points[i - 1].dx, points[i - 1].dy);
        }
        segment.lineTo(p.dx, p.dy);
        previousPath = segment;
      }
      paint
        ..color = muted ? scheme.onSurfaceVariant : scheme.onSurface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, paint);
      // Clip the same path at the actual threshold crossings. Coloring an
      // entire segment by its endpoint would misstate part of the interval.
      void accent(Rect clip, Color color) {
        if (muted || color == scheme.onSurface) return;
        canvas.save();
        canvas.clipRect(clip);
        canvas.drawPath(path, paint..color = color);
        canvas.restore();
      }

      if (maxValue > high) {
        accent(Rect.fromLTRB(0, 0, size.width, top), highColor);
      }
      if (minValue < low) {
        accent(Rect.fromLTRB(0, bottom, size.width, size.height), lowColor);
      }
      if (provisional != null) {
        canvas.drawPath(provisional, paint..color = scheme.onSurfaceVariant);
      }
      paint.style = PaintingStyle.fill;
    }
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      paint.color = color(i);
      if (style == ChartStyle.dots) canvas.drawCircle(point, 2.5, paint);
      if (style == ChartStyle.candles) {
        canvas.drawLine(
          point,
          Offset(point.dx, plot.bottom),
          paint
            ..color = color(i).withValues(alpha: .65)
            ..strokeWidth = 3,
        );
      }
      if (i == points.length - 1) {
        final provisional = samples[i].reading.isDisplayProvisional;
        canvas.drawCircle(point, 5.2, paint..color = scheme.surface);
        canvas.drawCircle(point, 4, paint..color = color(i));
        if (provisional || muted) {
          canvas.drawCircle(point, 2.4, paint..color = scheme.surface);
        }
      }
    }
    // Keep the selection ring and endpoint distinct from event markers.
    for (final guide in guides) {
      final i = guide.index;
      final point = points[i];
      // On a dense chart even different samples can share the same pixel.
      if (i == selectedIndex || (point - points.last).distance < 11) continue;
      final background = showRangeBand && point.dy >= top && point.dy <= bottom
          ? scheme.surfaceContainer
          : scheme.surface;
      canvas.drawCircle(point, 5.5, paint..color = background);
      canvas.drawCircle(point, 3.4, paint..color = color(i));
    }
    if (selectedIndex >= 0) {
      final point = points[selectedIndex];
      paint
        ..color = scheme.onSurfaceVariant
        ..strokeWidth = 1;
      for (var dy = plot.top; dy < plot.bottom; dy += 6) {
        canvas.drawLine(Offset(point.dx, dy), Offset(point.dx, dy + 2), paint);
      }
      canvas.drawCircle(point, 6, paint..color = color(selectedIndex));
      canvas.drawCircle(point, 3.8, paint..color = scheme.surface);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.guides != guides ||
      oldDelegate.plot != plot ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.scheme != scheme ||
      oldDelegate.muted != muted ||
      oldDelegate.style != style ||
      oldDelegate.showRangeBand != showRangeBand ||
      oldDelegate.highColor != highColor ||
      oldDelegate.lowColor != lowColor ||
      oldDelegate.low != low ||
      oldDelegate.high != high ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.textScaler != textScaler;
}
