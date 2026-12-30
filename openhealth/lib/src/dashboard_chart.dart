import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'app_localizations_extension.dart';
import 'chart_peaks.dart';
import 'dashboard_chart_events.dart';
import 'dashboard_chart_marks.dart';
import 'dashboard_chart_scale.dart';
import 'dashboard_chart_series.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'fasting/fasting.dart';
import 'glance_theme.dart';

class CgmDashboardChart extends StatefulWidget {
  static const _reviewSize = 44.0;
  static double _reviewAxisHeight(double tick) =>
      math.max(_reviewSize, tick + 18);

  /// The Now pane can scroll. Reserve room for labels and controls before
  /// sizing the plot, even when the cleanup caption wraps to several lines.
  static double minimumNowHeight(
    BuildContext context,
    DisplayPreferences preferences,
    double width,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final text = Theme.of(context).textTheme;
    final tick = scaler.scale(text.labelMedium!.fontSize!) * 1.5;
    final period = scaler.scale(text.labelLarge!.fontSize!) * 1.5;
    final selector = 6 + math.max(44, period + 14);
    const trace = 92.0;
    const badge = 36.0;
    final plot =
        trace +
        badge +
        DashboardChartEvents.height +
        _reviewAxisHeight(tick) +
        tick / 2;
    if (!ChartSeries.cleans(preferences)) return plot + selector;
    final caption = TextPainter(
      text: TextSpan(
        text: context.l10n.signalCleanupActive,
        style: text.labelMedium,
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: math.max(1, width));
    final height = caption.height;
    caption.dispose();
    return plot + selector + 8 + height;
  }

  const CgmDashboardChart({
    super.key,
    required this.readings,
    required this.preferences,
    required this.historySync,
    this.events = const [],
    this.onEventTap,
    this.onInspectPeaks,
    this.reviewPeaks,
    this.askAbout,
    this.recentRises = const [],
    this.onReviewRecent,
    this.fasting,
    this.focusAt,
    this.markerAt,
    this.onMarkerMoved,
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
  final ValueChanged<ChartPeak>? onInspectPeaks;

  /// Precomputed with the same context as the fasting estimate.
  final List<ChartPeak>? reviewPeaks;

  /// Peaks without an answer in the log get a question mark.
  final bool Function(ChartPeak peak)? askAbout;

  /// Confirmed, unanswered rises from the last day, in chronological order.
  /// Now can offer review of those without a visible question mark.
  final List<ChartPeak> recentRises;
  final ValueChanged<ChartPeak>? onReviewRecent;

  /// Shade the eating windows of an active plan.
  final FastingPlan? fasting;

  /// A historical detail plot has a fixed center and external zoom controls.
  final DateTime? focusAt;

  /// The time a new event would get. Tapping or dragging the detail plot moves
  /// it, up to [focusAt]. Only used together with [focusAt].
  final DateTime? markerAt;
  final ValueChanged<DateTime>? onMarkerMoved;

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
  final _traceCache = ChartTraceCache();

  @override
  void dispose() {
    _chartFocus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CgmDashboardChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialHours != oldWidget.initialHours ||
        widget.focusAt != oldWidget.focusAt) {
      _minutes = widget.initialHours * 60;
      _tooltip = null;
    }
    if (widget.preferences.chartStyle != oldWidget.preferences.chartStyle) {
      _tooltip = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final focus = widget.focusAt;
    final centeredEnd = focus?.add(Duration(minutes: _minutes ~/ 2));
    final cutoff =
        centeredEnd != null &&
            (widget.now == null || centeredEnd.isBefore(widget.now!))
        ? centeredEnd
        : widget.now;
    final series = ChartSeries(
      readings: widget.readings,
      preferences: widget.preferences,
      minutes: _minutes,
      now: cutoff,
      traceCache: _traceCache,
    );
    if (focus != null) return _plot(series, const []);
    final peaks = widget.onInspectPeaks == null
        ? const <ChartPeak>[]
        : widget.reviewPeaks ?? chartPeaks(series, widget.preferences);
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
              : _plot(series, peaks),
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
          ),
        ?_controls(series),
      ],
    );
  }

  /// Only offer a longer period when it would reveal more readings.
  Widget? _controls(ChartSeries series) {
    final l10n = context.l10n;
    const day = Duration.minutesPerDay;
    final periods = {
      for (final (index, hour) in DesignPreferences.windows.indexed)
        if (index == 0 ||
            _minutes == hour * 60 ||
            series.historyMinutes > DesignPreferences.windows[index - 1] * 60)
          hour * 60: hour == 24 && !widget.compact
              ? l10n.timeframeDaysShort(1)
              : l10n.timeframeHoursShort(hour),
      for (final days in [3, 7])
        if (series.historyMinutes >= days * day || _minutes == days * day)
          days * day: l10n.timeframeDaysShort(days),
      if (!widget.compact || series.historyMinutes > day || _minutes == 0)
        0: l10n.timeframeAll,
    };
    if (periods.length < 2) return null;
    Widget framed(Widget child) => Padding(
      // The review axis already includes the space above the selector.
      padding: EdgeInsets.only(top: widget.onReviewRecent == null ? 14 : 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: child,
      ),
    );
    if (!widget.compact) {
      return framed(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: GlanceSegments<int>(
            values: periods,
            selected: _minutes,
            onChanged: _setWindow,
          ),
        ),
      );
    }
    return framed(
      GlanceSegments<int>(
        values: periods,
        selected: _minutes,
        onChanged: _setWindow,
        overflowLabel: l10n.chartMorePeriods,
        describe: (minutes) => switch (minutes) {
          0 => l10n.timeframeAll,
          > day => l10n.durationDays('${minutes ~/ day}'),
          _ => l10n.durationHours(minutes ~/ 60),
        },
      ),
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

  Widget _plot(ChartSeries series, List<ChartPeak> peaks) {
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
        (widget.focusAt == null &&
            widget.now != null &&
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
    final date = DateFormat.MMMd(locale);
    String clock(DateTime at) =>
        TimeOfDay.fromDateTime(at.toLocal()).format(context);
    String description(ChartSample sample) {
      final timestamp = sample.reading.recordedAt;
      return [
        '${context.localizeDecimal(preferences.formatDisplayValue(sample.value))} ${unit.label}',
        if (sample.reading.isDisplayProvisional) l10n.chartProvisional,
        if (timestamp != null)
          '${date.format(timestamp.toLocal())} ${clock(timestamp)}'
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
        final reviewSlot = widget.onReviewRecent != null;
        final axisHeight = reviewSlot
            ? CgmDashboardChart._reviewAxisHeight(timeLabelHeight)
            : timeLabelHeight + 4;
        final available = size.height - axisHeight - eventHeight;
        // Both limits remain legible when the event strip and large text
        // have to share a short window. Fit the labels before they overlap.
        final labelHeight = math.min(
          timeLabelHeight,
          math.max<double>(1, (available - 3) / 2),
        );
        // The marker's time sits in its own strip, clear of the trace.
        final markerAt = widget.focusAt == null ? null : widget.markerAt;
        final markerHeight = markerAt == null ? 0.0 : timeLabelHeight + 14;
        // Keep the trace still when a question is answered. Minor rings
        // alone need no extra space for a badge.
        final showBadges =
            widget.askAbout != null &&
            peaks.any((peak) => isNotableRise(peak, preferences));
        final head = markerHeight + (showBadges ? 36 : 0);
        final plot = Rect.fromLTWH(
          5,
          labelHeight / 2 + head,
          math.max(1, size.width - right - 5),
          math.max(
            1,
            available - head - (showEvents ? labelHeight / 2 : labelHeight),
          ),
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
        final questions = _peakAnchors(
          marks,
          peaks,
          unit.convertFromMgdl(preferences.targetHighMgdl),
        );
        // The endpoint owns the reading tap. Put its question above it
        // without painting a second ring over the current value.
        final endpoint = marks.length == 0
            ? Offset.zero
            : marks.anchor(marks.length - 1);
        final ringBounds = Size(size.width, plot.bottom);
        final (tags, labeled) = _peakTags(
          questions,
          peaks,
          endpoint: endpoint,
          bounds: ringBounds,
        );
        final hidden = widget.recentRises.reversed
            .where((peak) => !labeled.contains(peak.highest.position))
            .firstOrNull;
        final anchors = Map.of(questions)
          ..removeWhere(
            (_, p) => (p - endpoint).distance <= chartEndpointHaloRadius + 5,
          );
        final focus = widget.focusAt;
        final focusIndex = focus == null
            ? -1
            : points.indexWhere(
                (s) => s.position == focus.microsecondsSinceEpoch,
              );
        final selectedPoint = selectedMark < 0 ? null : sample(selectedMark);
        // Zooming can leave the marker outside the window. Pin it to the edge;
        // its label still states the actual time.
        final markerX = markerAt == null || series.start == series.end
            ? null
            : plot.left +
                  plot.width *
                      ((markerAt.microsecondsSinceEpoch - series.start) /
                              (series.end - series.start))
                          .clamp(0.0, 1.0);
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
        final plan = widget.fasting;
        final windows = <Rect>[
          if (plan != null && plan.enabled && series.usesClock)
            for (final window in plan.windowsBetween(
              DateTime.fromMicrosecondsSinceEpoch(series.start),
              DateTime.fromMicrosecondsSinceEpoch(series.end),
            ))
              Rect.fromLTRB(
                plot.left +
                    plot.width *
                        math.max(
                          0,
                          series.fraction(window.start.microsecondsSinceEpoch),
                        ),
                plot.top,
                plot.left +
                    plot.width *
                        math.min(
                          1,
                          series.fraction(window.end.microsecondsSinceEpoch),
                        ),
                plot.bottom,
              ),
        ];
        final paints = _ChartPainter(
          windows: windows,
          windowColor: widget.showRangeColors
              ? GlanceColors.good(context)
              : scheme.onSurfaceVariant,
          peaks: anchors.values,
          markerX: markerX,
          bands:
              layout?.bands(context, plot, colors: widget.eventColors) ??
              const [],
          marks: marks,
          scheme: scheme,
          selectedMark: selectedMark < 0 && focusIndex >= 0
              ? marks.markFor(focusIndex) ?? -1
              : selectedMark,
          muted: muted,
          showRangeBand: widget.showRangeBand,
          lowColor: widget.showRangeColors
              ? GlanceColors.low(context)
              : scheme.onSurface,
          highColor: widget.showRangeColors
              ? GlanceColors.high(context)
              : scheme.onSurface,
        );

        void moveMarker(DateTime at) {
          final latest = widget.focusAt!;
          // Whole five-minute steps back from the peak feel steady under a
          // finger and never suggest more precision than a memory has.
          final steps = math.max(
            0,
            (latest.difference(at).inSeconds / 300).round(),
          );
          final next = latest.subtract(Duration(minutes: steps * 5));
          if (next.isAtSameMomentAs(markerAt!)) return;
          widget.onMarkerMoved?.call(next);
          unawaited(HapticFeedback.selectionClick());
        }

        void stepMarker(int minutes) =>
            moveMarker(markerAt!.add(Duration(minutes: minutes)));

        void inspect(Offset position, {bool tap = false}) {
          _chartFocus.requestFocus();
          if (markerAt != null) {
            final fraction = ((position.dx - plot.left) / plot.width).clamp(
              0.0,
              1.0,
            );
            moveMarker(
              DateTime.fromMicrosecondsSinceEpoch(
                series.positionAt(fraction),
                isUtc: true,
              ),
            );
            return;
          }
          if (tap &&
              anchors.isNotEmpty &&
              (position - marks.anchor(marks.length - 1)).distance >
                  chartEndpointHaloRadius) {
            // One hit test for the trace keeps crowded rings unambiguous.
            // A drag always scrubs, even if it starts inside a tap target.
            var distance = double.infinity;
            int? hit;
            for (final marker in anchors.entries) {
              if (!_ringTarget(marker.value, ringBounds).contains(position)) {
                continue;
              }
              final d = (marker.value - position).distanceSquared;
              if (d < distance) {
                hit = marker.key;
                distance = d;
              }
            }
            if (hit != null) {
              widget.onInspectPeaks!(peaks[hit]);
              return;
            }
          }
          final fraction = ((position.dx - plot.left) / plot.width).clamp(
            0.0,
            1.0,
          );
          final nearest = marks.nearest(fraction, tap: tap ? position : null);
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
        final current = paints.selectedMark >= 0
            ? paints.selectedMark
            : marks.length - 1;
        final gap = widget.selectedGap;
        final nextMark = gap == null
            ? current + 1
            : marks.firstAfter(gap.microsecondsSinceEpoch);
        final previousMark = gap == null ? current - 1 : nextMark - 1;
        final next = nextMark < marks.length ? sample(nextMark) : null;
        final previous = previousMark >= 0 ? sample(previousMark) : null;
        final canMoveLater =
            markerAt != null && markerAt.isBefore(widget.focusAt!);
        final slider = markerAt != null
            ? Semantics(
                key: const ValueKey('chart-event-marker'),
                label: l10n.journalTime,
                slider: true,
                value: clock(markerAt),
                decreasedValue: clock(
                  markerAt.subtract(const Duration(minutes: 5)),
                ),
                increasedValue: canMoveLater
                    ? clock(markerAt.add(const Duration(minutes: 5)))
                    : null,
                onDecrease: () => stepMarker(-5),
                onIncrease: canMoveLater ? () => stepMarker(5) : null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (d) => inspect(d.localPosition),
                  onHorizontalDragUpdate: (d) => inspect(d.localPosition),
                  child: painting,
                ),
              )
            : Semantics(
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
                onDecrease: previous == null
                    ? null
                    : () => _choose(previous.reading),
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
                        onTapUp: (d) => inspect(d.localPosition, tap: true),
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
                        if (markerAt != null) {
                          if (key == LogicalKeyboardKey.arrowLeft) {
                            stepMarker(-5);
                          } else if (key == LogicalKeyboardKey.arrowRight) {
                            stepMarker(5);
                          } else {
                            return KeyEventResult.ignored;
                          }
                          return KeyEventResult.handled;
                        }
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
            if (markerX != null)
              _markerLabel(
                markerX,
                clock(markerAt!),
                height: markerHeight - 6,
                bounds: size.width,
              ),
            ..._windowLabels(windows, textStyle, labelHeight),
            ...tags,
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
                width: reviewSlot
                    ? math.min(
                        plot.right + 4,
                        math.max(0, size.width - CgmDashboardChart._reviewSize),
                      )
                    : plot.right + 4,
                height: reviewSlot ? axisHeight : null,
                bottom: 0,
                child: Center(
                  child: _axis(series, textStyle, plot.width, locale),
                ),
              ),
            if (reviewSlot && hidden != null)
              Positioned(
                right: 0,
                bottom: (axisHeight - CgmDashboardChart._reviewSize) / 2,
                width: CgmDashboardChart._reviewSize,
                height: CgmDashboardChart._reviewSize,
                child: IconButton(
                  tooltip: l10n.reviewRecentRises,
                  icon: const Icon(Icons.help_outline_rounded, size: 19),
                  color: scheme.onSurfaceVariant,
                  onPressed: () => widget.onReviewRecent!(hidden),
                ),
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

  /// A grip with the exact time. The chevrons show that it moves.
  Widget _markerLabel(
    double x,
    String time, {
    required double height,
    required double bounds,
  }) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimary;
    final style = theme.textTheme.labelLarge!.copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final width = _textWidth(time, style) + 44;
    return Positioned(
      left: (x - width / 2).clamp(0.0, math.max(0, bounds - width)),
      top: 0,
      width: width,
      height: height,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: theme.colorScheme.primary,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.chevron_left_rounded, size: 16, color: color),
                Text(time, style: style, maxLines: 1),
                Icon(Icons.chevron_right_rounded, size: 16, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _textWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  List<Widget> _windowLabels(
    List<Rect> windows,
    TextStyle style,
    double height,
  ) {
    if (windows.isEmpty) return const [];
    final text = context.l10n.fastingEatingWindow;
    final width = _textWidth(text, style) + 12;
    return [
      for (final window in windows)
        if (window.width >= width)
          Positioned(
            left: window.left + 6,
            top: window.bottom - height - 1,
            width: width,
            height: height,
            child: IgnorePointer(
              child: Text(text, style: style, maxLines: 1),
            ),
          ),
    ];
  }

  static const _peakTargetSize = 44.0;

  // Keep the entire action inside the trace, clear of the event strip.
  Rect _ringTarget(Offset ring, Size bounds) {
    const inset = _peakTargetSize / 2;
    return Rect.fromCenter(
      center: Offset(
        ring.dx.clamp(inset, math.max(inset, bounds.width - inset)),
        ring.dy.clamp(inset, math.max(inset, bounds.height - inset)),
      ),
      width: _peakTargetSize,
      height: _peakTargetSize,
    );
  }

  /// A question mark on each rise that has no answer yet, newest first. A
  /// crowded one keeps only its ring until the user zooms in.
  (List<Widget>, Set<int>) _peakTags(
    Map<int, Offset> anchors,
    List<ChartPeak> peaks, {
    required Offset endpoint,
    required Size bounds,
  }) {
    final ask = widget.askAbout;
    if (ask == null) return (const [], const <int>{});
    final labeled = <int>{};
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const radius = 12.0;
    const target = _peakTargetSize;
    const inset = target / 2;
    final right = math.max(inset, bounds.width - inset);
    final candidates = <int, Offset>{};
    final tags = <Widget>[];
    // On a day view multiple questions can cover each other or the trace.
    // Give the newest rise in a cluster the label. The others
    // keep their tap targets and remain reachable with the review arrows.
    final ordered = anchors.entries.toList().reversed;
    for (final entry in ordered) {
      if (!isNotableRise(peaks[entry.key], widget.preferences)) continue;
      final ring = entry.value;
      var center = Offset(
        ring.dx.clamp(inset, right),
        math.max(inset, ring.dy - 10 - radius),
      );
      if ((endpoint.dx - center.dx).abs() < 32 &&
          (endpoint.dy - center.dy).abs() < 32) {
        center = Offset(center.dx, math.max(inset, endpoint.dy - 34));
        if ((endpoint.dy - center.dy).abs() < 32) {
          center = Offset((endpoint.dx - 34).clamp(inset, right), center.dy);
        }
      }
      if (candidates.values.any(
        (p) =>
            (p.dx - center.dx).abs() < target &&
            (p.dy - center.dy).abs() < target,
      )) {
        continue;
      }
      candidates[entry.key] = center;
    }
    // Choose the three most recent clusters *before* checking the journal.
    // Logging a rise removes a question without surfacing another one.
    final featured = (candidates.keys.toList()..sort((a, b) => b.compareTo(a)))
        .take(3)
        .toSet();
    final placed = <Rect>[];
    for (final entry in ordered) {
      final peak = peaks[entry.key];
      final ring = entry.value;
      final value = context.localizeDecimal(
        widget.preferences.formatDisplayValue(peak.highest.value),
      );
      final label = '$value ${widget.preferences.unit.label}';
      // The painted ring handles touch. This adds its accessible action.
      Widget ringOnly(String label) => Positioned.fromRect(
        rect: _ringTarget(ring, bounds),
        child: Semantics(
          button: true,
          label: label,
          onTap: () => widget.onInspectPeaks!(peak),
          child: const SizedBox.expand(),
        ),
      );
      if (!ask(peak)) {
        tags.add(ringOnly('${context.l10n.peakTitle}, $label'));
        continue;
      }
      final at = peak.highest.reading.recordedAt!.toLocal();
      final prompt = context.l10n.peakAsk(
        '$label · ${TimeOfDay.fromDateTime(at).format(context)}',
      );
      if (!featured.contains(entry.key)) {
        tags.add(ringOnly(prompt));
        continue;
      }
      // A taller neighbour can sit under this question. Move only visible
      // badges, so an answered rise cannot displace a more recent question.
      var center = candidates[entry.key]!;
      const clearance = inset + 5; // Ring radius.
      for (final other in anchors.entries) {
        if (other.key == entry.key ||
            (other.value.dx - center.dx).abs() >= clearance) {
          continue;
        }
        center = Offset(
          center.dx,
          math.min(center.dy, other.value.dy - clearance),
        );
      }
      final rect = Rect.fromCenter(
        center: center,
        width: target,
        height: target,
      );
      if (rect.top < 0 || placed.any(rect.overlaps)) {
        tags.add(ringOnly(prompt));
        continue;
      }
      placed.add(rect);
      labeled.add(peak.highest.position);
      tags.add(
        Positioned.fromRect(
          rect: rect,
          child: Semantics(
            button: true,
            label: prompt,
            child: GestureDetector(
              key: ValueKey('chart-peak-ask-${entry.key}'),
              // Let a drag that starts here still scrub the chart below.
              behavior: HitTestBehavior.translucent,
              onTap: () => widget.onInspectPeaks!(peak),
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Center(
                    child: Container(
                      width: radius * 2 + 4,
                      height: radius * 2 + 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.onSurface,
                        border: Border.all(color: scheme.surface, width: 2),
                      ),
                      child: Icon(
                        Icons.question_mark_rounded,
                        size: 17,
                        color: scheme.surface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return (tags, labeled);
  }

  Widget _axis(
    ChartSeries series,
    TextStyle style,
    double width,
    String locale,
  ) {
    final l10n = context.l10n;
    final multiDay = series.end - series.start > Duration.microsecondsPerDay;
    final format = DateFormat.MMMd(locale);
    final maxWidth = MediaQuery.textScalerOf(context).scale(multiDay ? 76 : 70);
    final count = (width / maxWidth).floor().clamp(2, 4);
    String label(int i) {
      if (i == count - 1 &&
          widget.now != null &&
          widget.focusAt == null &&
          series.usesClock) {
        return l10n.glanceNow;
      }
      final pos =
          series.start +
          ((series.end - series.start) * i / (count - 1)).round();
      if (!series.usesClock) {
        return l10n.chartAxisMinute(pos ~/ Duration.microsecondsPerMinute);
      }
      final at = DateTime.fromMicrosecondsSinceEpoch(pos);
      return multiDay
          ? format.format(at)
          : TimeOfDay.fromDateTime(at).format(context);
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

/// Preserve the time and height of a real maximum. A candle represents
/// several readings, so only its actual wick high can carry a marker.
///
/// Anchor line and dot markers to the actual sample even if the dots were
/// thinned. A removed spike must not float over an otherwise flat trace.
Map<int, Offset> _peakAnchors(
  ChartMarks marks,
  List<ChartPeak> peaks,
  double high,
) {
  final result = <int, Offset>{};
  if (peaks.isEmpty) return result;
  final traces = marks.series.isCleaned
      ? {
          for (final sample in marks.series.samples)
            sample.reading: sample.trace,
        }
      : null;
  var next = 0;
  final candles = marks.candles;
  final count = candles?.length ?? marks.series.samples.length;
  for (var mark = 0; mark < count; mark++) {
    final index = candles?[mark].high ?? mark;
    final point = marks.series.samples[index];
    while (peaks[next].highest.position < point.position) {
      if (++next == peaks.length) return result;
    }
    final peak = peaks[next];
    // The history and display windows have different ChartSample instances.
    if (!identical(point.reading, peak.highest.reading)) continue;
    final visible = peak.sustained
        ? point.trace > (traces?[peak.before.reading] ?? peak.before.trace)
        : point.trace > high;
    if (visible) {
      final anchor = candles == null
          ? marks.points[index]
          : Offset(marks.anchor(mark).dx, marks.points[index].dy);
      result[next] = anchor;
    }
  }
  return result;
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.windows,
    required this.windowColor,
    required this.peaks,
    required this.markerX,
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
  final Iterable<Offset> peaks;
  final double? markerX;
  final List<Rect> windows;
  final Color windowColor;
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
    for (final window in windows) {
      canvas.drawRect(
        window,
        Paint()..color = windowColor.withValues(alpha: .09),
      );
    }
    for (final band in bands) {
      canvas.drawRect(
        band.rect,
        Paint()..color = band.color.withValues(alpha: .075),
      );
    }
    if (markerX case final x?) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, plot.bottom),
        Paint()
          ..color = scheme.primary
          ..strokeWidth = 2,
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
    final joined = series.connects;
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
        // Preserve every sample while reducing the weight of dense traces.
        ..strokeWidth = samples.length > plot.width ? 2.25 : 3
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
    for (final peak in peaks) {
      canvas.drawCircle(
        peak,
        5,
        paint
          ..color = muted || peak.dy >= top
              ? scheme.onSurfaceVariant
              : highColor,
      );
      canvas.drawCircle(peak, 2.8, paint..color = scheme.surface);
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
      // The marker is the only vertical line while choosing an event time.
      if (markerX == null) {
        for (var dy = plot.top; dy < plot.bottom; dy += 6) {
          canvas.drawLine(
            Offset(point.dx, dy),
            Offset(point.dx, dy + 2),
            paint,
          );
        }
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

      if (muted || marks.isProvisionalCandle(group)) {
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
      oldDelegate.markerX != markerX ||
      !listEquals(oldDelegate.windows, windows) ||
      oldDelegate.windowColor != windowColor ||
      oldDelegate.scale != scale ||
      oldDelegate.selectedMark != selectedMark ||
      oldDelegate.scheme != scheme ||
      oldDelegate.muted != muted ||
      oldDelegate.style != style ||
      oldDelegate.showRangeBand != showRangeBand ||
      oldDelegate.highColor != highColor ||
      oldDelegate.lowColor != lowColor;
}
