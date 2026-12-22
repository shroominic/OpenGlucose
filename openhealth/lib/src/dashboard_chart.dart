import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'app_localizations_extension.dart';
import 'dashboard_chart_events.dart';
import 'dashboard_chart_marks.dart';
import 'dashboard_chart_scale.dart';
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
    this.onHoursChanged,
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

  /// Zero represents the full history of this session.
  final ValueChanged<int>? onHoursChanged;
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
  final _chartFocus = FocusNode();

  @override
  void dispose() {
    _chartFocus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CgmDashboardChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialHours != oldWidget.initialHours) {
      _minutes = widget.initialHours * 60;
      _tooltip = null;
    }
    if (widget.preferences.chartStyle != oldWidget.preferences.chartStyle) {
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
        if (series.isCleaned)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              context.l10n.signalCleanupActive,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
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
    const day = Duration.minutesPerDay;
    final periods = {
      for (final hour in DesignPreferences.windows)
        hour * 60: hour == 24 && !widget.compact
            ? l10n.timeframeDaysShort(1)
            : l10n.timeframeHoursShort(hour),
      for (final days in [3, 7])
        if (series.historyMinutes >= days * day || _minutes == days * day)
          days * day: l10n.timeframeDaysShort(days),
      if (!widget.compact || series.historyMinutes > day || _minutes == 0)
        0: l10n.timeframeAll,
    };
    if (!widget.compact) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GlanceSegments<int>(
          values: periods,
          selected: _minutes,
          onChanged: _setWindow,
        ),
      );
    }
    return GlanceSegments<int>(
      values: periods,
      selected: _minutes,
      onChanged: _setWindow,
      overflowLabel: l10n.chartMorePeriods,
      describe: (minutes) => switch (minutes) {
        0 => l10n.timeframeAll,
        > day => l10n.durationDays('${minutes ~/ day}'),
        _ => l10n.durationHours(minutes ~/ 60),
      },
    );
  }

  void _setWindow(int minutes) {
    setState(() {
      _minutes = minutes;
      _tooltip = null;
    });
    widget.onHoursChanged?.call(minutes ~/ Duration.minutesPerHour);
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
    var index = selected == null
        ? -1
        : points.indexWhere((p) => p.reading == selected);
    if (index < 0 && selected != null) {
      // Prefer the exact sample when several share a timestamp. Fall back
      // to its position only when the history has been reloaded.
      index = points.indexWhere(
        (p) =>
            p.reading.recordedAt == selected.recordedAt &&
            p.reading.sensorMinute == selected.sensorMinute,
      );
    }
    final textStyle = theme.textTheme.labelMedium!.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w400,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final date = DateFormat.MMMd(locale).add_Hm();
    String description(ChartSample sample) {
      final timestamp = sample.reading.recordedAt;
      return [
        '${context.localizeDecimal(preferences.formatDisplayValue(sample.value))} ${unit.label}',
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
        final timeLabelHeight = scaler.scale(textStyle.fontSize!) * 1.5;
        final right = math.max(33, scaler.scale(29) + 6);
        final eventHeight = showEvents ? DashboardChartEvents.height : 0.0;
        final available = size.height - timeLabelHeight - eventHeight - 4;
        // Both limits remain legible when the event strip and large text
        // have to share a short window. Fit the labels before they overlap.
        final labelHeight = math.min(
          timeLabelHeight,
          math.max<double>(1, (available - 3) / 2),
        );
        final plot = Rect.fromLTWH(
          5,
          labelHeight / 2,
          math.max(1, size.width - right - 5),
          math.max(1, available - (showEvents ? labelHeight / 2 : labelHeight)),
        );
        final layout = showEvents
            ? ChartEventLayout(
                series: series,
                plot: plot,
                width: size.width,
                events: widget.events,
              )
            : null;
        final scale = DashboardChartScale(
          plot: plot,
          samples: points,
          preferences: preferences,
          labelHeight: labelHeight,
        );
        final marks = ChartMarks(series, scale, preferences.chartStyle);
        ChartSample sample(int mark) => points[marks.sampleFor(mark)];
        final selectedMark = index < 0 ? -1 : marks.markFor(index) ?? -1;
        final selectedPoint = selectedMark < 0 ? null : sample(selectedMark);
        if (index >= 0 &&
            selectedPoint?.reading != selected &&
            (selectedMark < 0 || marks.sampleFor(selectedMark) != index)) {
          // Resizing can regroup candles or hide a previously visible dot.
          // Keep the external readout aligned without a new haptic gesture.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _selection != selected) return;
            if (widget.onReadingSelected == null) {
              _tooltip = selectedPoint?.reading;
            } else {
              widget.onReadingSelected!(selectedPoint?.reading);
            }
          });
        }
        final paints = _ChartPainter(
          bands:
              layout?.bands(context, plot, colors: widget.eventColors) ??
              const [],
          marks: marks,
          scheme: scheme,
          selectedMark: selectedMark,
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
          _chartFocus.requestFocus();
          final fraction = ((position.dx - plot.left) / plot.width).clamp(
            0.0,
            1.0,
          );
          final nearest = marks.nearest(fraction);
          if (nearest == null &&
              series.usesClock &&
              widget.onGapSelected != null) {
            final at = series.positionAt(fraction);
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
        final current = selectedMark >= 0 ? selectedMark : marks.length - 1;
        final gap = widget.selectedGap;
        final nextMark = gap == null
            ? current + 1
            : marks.firstAfter(gap.microsecondsSinceEpoch);
        final previousMark = gap == null ? current - 1 : nextMark - 1;
        final next = nextMark < marks.length ? sample(nextMark) : null;
        final previous = previousMark >= 0 ? sample(previousMark) : null;
        final slider = Semantics(
          label: l10n.glucoseHistory,
          hint:
              '${l10n.referenceRange} ${context.localizeDecimal(preferences.targetLabel)} ${unit.label}',
          slider: next != null || previous != null,
          value: widget.selectedGap != null
              ? l10n.chartMissingReading
              : current < 0
              ? null
              : description(sample(current)),
          increasedValue: next == null ? null : description(next),
          decreasedValue: previous == null ? null : description(previous),
          onIncrease: next == null ? null : () => _choose(next.reading),
          onDecrease: previous == null ? null : () => _choose(previous.reading),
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
                  ? CustomPaint(
                      painter: paints,
                      child: Center(
                        child: Text(
                          l10n.chartNoReadings,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : Focus(
                      focusNode: _chartFocus,
                      onKeyEvent: (_, event) {
                        if (event is KeyUpEvent) return KeyEventResult.ignored;
                        final key = event.logicalKey;
                        if (key == LogicalKeyboardKey.arrowLeft) {
                          if (previous != null) _choose(previous.reading);
                        } else if (key == LogicalKeyboardKey.arrowRight) {
                          if (next != null) _choose(next.reading);
                        } else if (key == LogicalKeyboardKey.escape &&
                            (selected != null || widget.selectedGap != null)) {
                          _choose(null);
                        } else {
                          return KeyEventResult.ignored;
                        }
                        return KeyEventResult.handled;
                      },
                      child: slider,
                    ),
            ),
            if (points.isNotEmpty)
              for (final tick in scale.ticks)
                Positioned(
                  right: 0,
                  width: right - 7,
                  top: tick.labelY - labelHeight / 2,
                  height: labelHeight,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          context.localizeDecimal(
                            preferences.formatReferenceValue(tick.value),
                          ),
                          style: textStyle,
                        ),
                      ),
                    ),
                  ),
                ),
            if (layout != null)
              Positioned(
                left: 0,
                right: 0,
                top: plot.bottom,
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
    required this.bands,
    required this.marks,
    required this.scheme,
    required this.selectedMark,
    required this.muted,
    required this.showRangeBand,
    required this.lowColor,
    required this.highColor,
  });

  DashboardChartScale get scale => marks.scale;
  final List<ChartEventBand> bands;
  final ChartMarks marks;
  ChartSeries get series => marks.series;
  final ColorScheme scheme;
  final int selectedMark;
  ChartStyle get style => marks.style;
  final bool muted;
  final bool showRangeBand;
  final Color lowColor;
  final Color highColor;

  @override
  void paint(Canvas canvas, Size size) {
    final samples = series.samples;
    final plot = scale.plot;
    for (final band in bands) {
      canvas.drawRect(
        band.rect,
        Paint()..color = band.color.withValues(alpha: .075),
      );
    }
    if (samples.isEmpty) return;
    final low = scale.low;
    final high = scale.high;
    final y = scale.y;
    final top = y(high);
    final bottom = y(low);
    paintChartReferenceRange(
      canvas,
      Rect.fromLTRB(plot.left, top, plot.right, bottom),
      scheme: scheme,
      showBand: showRangeBand,
    );
    final points = marks.points;
    Color color(int i) => muted || samples[i].reading.isDisplayProvisional
        ? scheme.onSurfaceVariant
        : samples[i].trace > high
        ? highColor
        : samples[i].trace < low
        ? lowColor
        : scheme.onSurface;
    bool joined(int i) =>
        i > 0 &&
        samples[i].position - samples[i - 1].position <= series.maxStep;
    final paint = Paint()..strokeCap = StrokeCap.round;
    if (style == ChartStyle.line) {
      final path = Path();
      Path? provisional;
      Path? previousPath;

      // A monotone cubic passes through every observation without adding
      // peaks or dips. Don't use a neighbour across a gap or quality change.
      double slope(int i) {
        final delta = points[i] - points[i - 1];
        return delta.dx > 0 ? delta.dy / delta.dx : 0;
      }

      double tangent(int i, double current) {
        if (i == 0 ||
            i == points.length - 1 ||
            !joined(i) ||
            !joined(i + 1) ||
            samples[i - 1].reading.isDisplayProvisional ||
            samples[i + 1].reading.isDisplayProvisional) {
          return current;
        }
        final a = slope(i);
        final b = slope(i + 1);
        return a * b <= 0 ? 0 : 2 * a * b / (a + b);
      }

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
        final start = points[i - 1];
        final dx = p.dx - start.dx;
        // Preserve the exact linear crossing of each range limit. At dense
        // zoom levels retain all original vertices instead of adding curves.
        bool crosses(double y) => (start.dy - y) * (p.dy - y) < 0;
        if (segment == provisional ||
            dx < 3 ||
            crosses(top) ||
            crosses(bottom)) {
          segment.lineTo(p.dx, p.dy);
        } else {
          final m = slope(i);
          final third = dx / 3;
          segment.cubicTo(
            start.dx + third,
            start.dy + third * tangent(i - 1, m),
            p.dx - third,
            p.dy - third * tangent(i, m),
            p.dx,
            p.dy,
          );
        }
        previousPath = segment;
      }
      paint
        ..color = muted ? scheme.onSurfaceVariant : scheme.onSurface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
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

      if (scale.above) {
        accent(Rect.fromLTRB(0, 0, size.width, top), highColor);
      }
      if (scale.below) {
        accent(Rect.fromLTRB(0, bottom, size.width, size.height), lowColor);
      }
      if (provisional != null) {
        canvas.drawPath(provisional, paint..color = scheme.onSurfaceVariant);
      }
      paint.style = PaintingStyle.fill;
    } else if (style == ChartStyle.dots) {
      for (final i in marks.dots!) {
        canvas.drawCircle(points[i], chartDotRadius, paint..color = color(i));
      }
    } else {
      _paintCandles(canvas, points);
    }
    final endpoint = marks.anchor(marks.length - 1);
    canvas.drawCircle(
      endpoint,
      chartEndpointHaloRadius,
      paint..color = scheme.surface,
    );
    canvas.drawCircle(
      endpoint,
      4.5,
      paint..color = color(points.length - 1),
    );
    if (samples.last.reading.isDisplayProvisional || muted) {
      canvas.drawCircle(endpoint, 2.4, paint..color = scheme.surface);
    }
    if (selectedMark >= 0) {
      final point = marks.anchor(selectedMark);
      paint
        ..color = scheme.onSurfaceVariant
        ..strokeWidth = 1;
      for (var dy = plot.top; dy < plot.bottom; dy += 6) {
        canvas.drawLine(Offset(point.dx, dy), Offset(point.dx, dy + 2), paint);
      }
      canvas.drawCircle(
        point,
        6,
        paint..color = color(marks.sampleFor(selectedMark)),
      );
      canvas.drawCircle(point, 3.8, paint..color = scheme.surface);
    }
  }

  void _paintCandles(Canvas canvas, List<Offset> points) {
    final plot = scale.plot;
    final top = scale.y(scale.high);
    final bottom = scale.y(scale.low);
    for (final (mark, group) in marks.candles!.indexed) {
      final first = points[group.first];
      final last = points[group.last];
      final high = points[group.high].dy;
      final low = points[group.low].dy;
      final width = ((last.dx - first.dx) * .8).clamp(4.0, 14.0);
      void draw(Color ink) => paintCandle(
        canvas,
        x: marks.anchor(mark).dx,
        width: width,
        openY: first.dy,
        closeY: last.dy,
        highY: high,
        lowY: low,
        color: ink,
      );

      if (muted || series.samples[group.first].reading.isDisplayProvisional) {
        draw(scheme.onSurfaceVariant);
        continue;
      }
      // A wick can cross both limits even when the body is in range.
      draw(scheme.onSurface);
      void accent(double from, double to, Color color) {
        if (color == scheme.onSurface) return;
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(plot.left - 8, from, plot.right + 8, to));
        draw(color);
        canvas.restore();
      }

      if (high < top) accent(0, top, highColor);
      if (low > bottom) accent(bottom, plot.bottom + 6, lowColor);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.bands != bands ||
      oldDelegate.scale != scale ||
      oldDelegate.selectedMark != selectedMark ||
      oldDelegate.scheme != scheme ||
      oldDelegate.muted != muted ||
      oldDelegate.style != style ||
      oldDelegate.showRangeBand != showRangeBand ||
      oldDelegate.highColor != highColor ||
      oldDelegate.lowColor != lowColor;
}
