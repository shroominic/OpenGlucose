import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_localizations_extension.dart';
import 'health_chart.dart';
import 'dashboard_chart_series.dart';
import 'health_chart_presentation.dart';
import 'journal/journal_event.dart';

typedef ChartEventBand = ({Rect rect, Color color});

/// Activity bands and bars use the same clock as the trace. Only badge hit
/// targets can move or group when events are close together.
class ChartEventLayout {
  ChartEventLayout({
    required ChartSeries series,
    required Rect plot,
    required double width,
    required List<HealthEvent> events,
  }) {
    double x(int time) => plot.left + series.fraction(time) * plot.width;
    for (final event in events) {
      if (!inWindow(event, series)) continue;
      final start = event.timestamp.microsecondsSinceEpoch;
      final end = journalEventEnd(event)?.microsecondsSinceEpoch ?? start;
      final left = x(math.max(start, series.start));
      final right = x(math.min(end, series.end));
      // Point events and intervals attach at the start. For an interval
      // already underway, use its visible end. Center an imported sleep
      // session on its visible band to leave room for morning activities.
      final centered =
          event is HealthChartEvent &&
          (event.kind.isHourly || event.kind == HealthChartKind.sleep);
      final anchor = centered
          ? null
          : start >= series.start
          ? start
          : end <= series.end
          ? end
          : null;
      final center = anchor == null ? (left + right) / 2 : x(anchor);
      final duration = event is! HealthChartEvent || event.kind.isPeriod;
      _spans.add(_Span(event, left, duration ? right : left, center));
    }
    _spans.sort((a, b) => a.center.compareTo(b.center));
    // Leave one tap target beside the time axis for the event list. Only
    // move badge targets. The bands and intervals retain their exact times.
    final showList = _spans.length > 1 && width >= target * 4;
    final badgeLimit = showList
        ? math.min(plot.right, width - target * 1.5)
        : plot.right;
    for (final span in _spans) {
      final center = span.center
          .clamp(
            target / 2,
            math.max(target / 2, badgeLimit),
          )
          .toDouble();
      if (_groups.isEmpty || center - _groups.keys.last >= target) {
        _groups[center] = [span];
        continue;
      }
      // Allow a small badge offset before collapsing nearby activities.
      // Keep each 44-point hit target separate and all time coordinates exact.
      final last = _groups.keys.last;
      final overlap = target - (center - last);
      final shift = overlap / 2;
      final leftLimit = _groups.length == 1
          ? target / 2
          : _groups.keys.elementAt(_groups.length - 2) + target;
      if (shift <= 9 &&
          last - shift >= leftLimit &&
          center + shift <= badgeLimit &&
          _groups.values.last.length == 1) {
        final previous = _groups.remove(last)!;
        _groups[last - shift] = previous;
        _groups[center + shift] = [span];
      } else {
        _groups.values.last.add(span);
      }
    }
    // Separate icons already open their own event. The list helps only once
    // some of them share a marker.
    _showList =
        _groups.length > 1 &&
        showList &&
        _groups.values.any((group) => group.length > 1);
  }

  static const target = 44.0;
  late final bool _showList;
  final _spans = <_Span>[];
  final _groups = <double, List<_Span>>{};

  List<ChartEventBand> bands(
    BuildContext context,
    Rect plot, {
    required bool colors,
  }) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return [
      for (final span in _spans)
        if (span.right > span.left)
          (
            rect: Rect.fromLTRB(span.left, plot.top, span.right, plot.bottom),
            color: colors
                ? journalEventColor(context, span.event) ?? muted
                : muted,
          ),
    ];
  }

  static bool inWindow(HealthEvent event, ChartSeries series) {
    final start = event.timestamp.microsecondsSinceEpoch;
    if (start > series.end) return false;
    return start >= series.start ||
        (journalEventEnd(event)?.microsecondsSinceEpoch ?? start) >
            series.start;
  }
}

/// The event strip is separate from the scrub area. Duration bars use
/// the exact time axis even when a badge needs an inset for its tap target.
class DashboardChartEvents extends StatelessWidget {
  const DashboardChartEvents({
    required this.layout,
    required this.plot,
    required this.colors,
    required this.onTap,
    super.key,
  });

  final ChartEventLayout layout;
  final Rect plot;
  final bool colors;
  final ValueChanged<List<HealthEvent>> onTap;

  static const height = 52.0;
  static const double _target = ChartEventLayout.target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spans = layout._spans;
    final groups = layout._groups;
    final lanes = <double>[double.negativeInfinity, double.negativeInfinity];
    final tracks = <Widget>[];
    for (final span
        in spans.where((s) => s.right > s.left).toList()
          ..sort((a, b) => a.left.compareTo(b.left))) {
      final preferred = span.event.type == HealthEventType.exercise ? 1 : 0;
      final lane =
          lanes[preferred] <= span.left ||
              lanes[preferred] <= lanes[1 - preferred]
          ? preferred
          : 1 - preferred;
      lanes[lane] = span.right;
      final color = colors ? journalEventColor(context, span.event) : null;
      tracks.add(
        Positioned(
          key: ValueKey(('chart-period', span.event.id)),
          top: lane * 4.0,
          left: span.left,
          width: span.right - span.left,
          height: 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color ?? scheme.onSurfaceVariant,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      );
    }
    return Stack(
      children: [
        ...tracks,
        // A tap between activities must never select a glucose reading.
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final x = details.localPosition.dx;
              final hits = spans.where(
                (s) => s.left < s.right && s.left <= x && x <= s.right,
              );
              if (hits.isNotEmpty) {
                onTap([for (final span in hits) span.event]);
              }
            },
          ),
        ),
        for (final entry in groups.entries)
          Positioned(
            left: entry.key - _target / 2,
            top: height - _target,
            width: _target,
            height: _target,
            child: _marker(context, entry.value),
          ),
        if (layout._showList)
          Positioned(
            right: 0,
            top: height - _target,
            width: _target,
            height: _target,
            child: IconButton(
              key: const ValueKey('chart-window-events'),
              tooltip: context.l10n.chartWindowEvents,
              color: scheme.onSurfaceVariant,
              icon: const Icon(Icons.format_list_bulleted_rounded, size: 19),
              onPressed: () => onTap([
                for (final span in spans) span.event,
              ]),
            ),
          ),
      ],
    );
  }

  Widget _marker(BuildContext context, List<_Span> group) {
    final scheme = Theme.of(context).colorScheme;
    final first = group.first;
    final event = first.event;
    final food = event.type == HealthEventType.meal;
    final color = colors && group.length == 1 && !food
        ? journalEventColor(context, event)
        : null;
    final neutral = Color.lerp(scheme.onSurfaceVariant, scheme.onSurface, .42)!;
    final time = DateFormat.MMMd(
      Localizations.localeOf(context).languageCode,
    ).add_Hm();
    final end = journalEventEnd(event);
    final label = group.length > 1
        ? context.l10n.chartEventGroup(group.length)
        : [
            journalEventLabel(context, event),
            if (event is HealthChartEvent) ...[
              event.sourceLabel(context),
              if (event.sleepDuration case final duration?)
                activityDurationLabel(context, duration),
              if (event.samples.isNotEmpty) event.preview(context),
            ],
            time.format(event.timestamp.toLocal()),
            if (end != null) '– ${time.format(end.toLocal())}',
          ].join(' ');
    return IconButton(
      tooltip: label,
      onPressed: () => onTap([for (final span in group) span.event]),
      padding: EdgeInsets.zero,
      icon: CircleAvatar(
        radius: 15,
        foregroundColor: color ?? neutral,
        backgroundColor: (color ?? scheme.onSurface).withValues(
          alpha: color == null ? .09 : .11,
        ),
        child: Icon(
          group.length == 1 ? journalEventIcon(event) : Icons.layers_outlined,
          size: 17,
        ),
      ),
    );
  }
}

class _Span {
  const _Span(this.event, this.left, this.right, this.center);

  final HealthEvent event;
  final double left;
  final double right;
  final double center;
}
