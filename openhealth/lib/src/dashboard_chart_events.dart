import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_localizations_extension.dart';
import 'health_chart.dart';
import 'dashboard_chart_series.dart';
import 'health_chart_presentation.dart';
import 'journal/journal_event.dart';

/// Shared by the badge hit targets and trace painter. A clustered badge
/// represents several times, so it must never imply a single glucose value.
class ChartEventLayout {
  ChartEventLayout({
    required ChartSeries series,
    required Rect plot,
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
      // already underway, only its visible end can anchor a guide.
      // An hourly quantity describes a whole bucket, never one glucose
      // reading. Center its badge without drawing a duration or dotted guide.
      final bucket = event is HealthChartEvent && event.kind.isHourly;
      final anchor = bucket
          ? null
          : start >= series.start
          ? start
          : end <= series.end
          ? end
          : null;
      final center = anchor == null ? (left + right) / 2 : x(anchor);
      final duration = event is! HealthChartEvent || event.kind.isPeriod;
      _spans.add(_Span(event, left, duration ? right : left, center, anchor));
    }
    _spans.sort((a, b) => a.center.compareTo(b.center));
    for (final span in _spans) {
      final center = span.center
          .clamp(
            target / 2,
            math.max(target / 2, plot.right),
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
          center + shift <= plot.right &&
          _groups.values.last.length == 1) {
        final previous = _groups.remove(last)!;
        _groups[last - shift] = previous;
        _groups[center + shift] = [span];
      } else {
        _groups.values.last.add(span);
      }
    }
    for (final entry in _groups.entries) {
      if (entry.value.length != 1) continue;
      final time = entry.value.single.anchor;
      if (time == null) continue;
      final index = series.eventSample(time);
      if (index == null) continue;
      guides.add((x: entry.key, index: index));
    }
  }

  static const target = 44.0;
  final _spans = <_Span>[];
  final _groups = <double, List<_Span>>{};
  final guides = <({double x, int index})>[];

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

  static const height = 56.0;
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
      final lane = lanes[0] <= span.left || lanes[0] <= lanes[1] ? 0 : 1;
      lanes[lane] = span.right;
      final color = colors ? journalEventColor(context, span.event) : null;
      tracks.add(
        Positioned(
          key: ValueKey(('chart-period', span.event.id)),
          top: _target + 1 + lane * 6,
          left: span.left,
          width: span.right - span.left,
          height: 3,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: (color ?? scheme.onSurfaceVariant).withValues(
                alpha: .75,
              ),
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
            top: 0,
            width: _target,
            height: _target,
            child: _marker(context, entry.value),
          ),
      ],
    );
  }

  Widget _marker(BuildContext context, List<_Span> group) {
    final scheme = Theme.of(context).colorScheme;
    final first = group.first;
    final color = colors && group.length == 1
        ? journalEventColor(context, first.event)
        : null;
    final event = first.event;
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
        radius: 16,
        foregroundColor: color ?? scheme.onSurfaceVariant,
        backgroundColor:
            color?.withValues(alpha: .14) ?? scheme.surfaceContainer,
        child: Icon(
          group.length == 1 ? journalEventIcon(event) : Icons.layers_outlined,
          size: 18,
        ),
      ),
    );
  }
}

class _Span {
  const _Span(this.event, this.left, this.right, this.center, this.anchor);

  final HealthEvent event;
  final double left;
  final double right;
  final double center;
  final int? anchor;
}
