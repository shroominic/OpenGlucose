import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_localizations_extension.dart';
import 'dashboard_chart_series.dart';
import 'journal/journal_event.dart';

/// Lays out events on the same absolute time axis as the glucose trace.
/// Duration tracks are clipped independently of the 44-point tap targets.
class DashboardChartEvents extends StatelessWidget {
  const DashboardChartEvents({
    required this.series,
    required this.events,
    required this.plot,
    required this.colors,
    required this.onTap,
    super.key,
  });

  final ChartSeries series;
  final List<HealthEvent> events;
  final Rect plot;
  final bool colors;
  final ValueChanged<List<HealthEvent>> onTap;

  static const height = 56.0;
  static const _target = 44.0;

  static bool inWindow(HealthEvent event, ChartSeries series) {
    final start = event.timestamp.microsecondsSinceEpoch;
    if (start > series.end) return false;
    return start >= series.start ||
        (journalEventEnd(event)?.microsecondsSinceEpoch ?? start) >
            series.start;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spans = <_Span>[];
    double x(int t) => plot.left + series.fraction(t) * plot.width;
    for (final event in events) {
      if (!inWindow(event, series)) continue;
      final start = event.timestamp.microsecondsSinceEpoch;
      final end = journalEventEnd(event)?.microsecondsSinceEpoch ?? start;
      spans.add(
        _Span(
          event,
          x(math.max(start, series.start)),
          x(math.min(end, series.end)),
          colors ? journalEventColor(context, event) : null,
        ),
      );
    }
    spans.sort((a, b) => a.center.compareTo(b.center));
    final groups = <double, List<_Span>>{};
    for (final span in spans) {
      final center = span.center
          .clamp(_target / 2, math.max(_target / 2, plot.right))
          .toDouble();
      if (groups.isNotEmpty && center - groups.keys.last < _target) {
        groups.values.last.add(span);
      } else {
        groups[center] = [span];
      }
    }

    final lanes = <double>[double.negativeInfinity, double.negativeInfinity];
    final tracks = <Widget>[];
    for (final span
        in spans.where((s) => s.right > s.left).toList()
          ..sort((a, b) => a.left.compareTo(b.left))) {
      final lane = lanes[0] <= span.left || lanes[0] <= lanes[1] ? 0 : 1;
      lanes[lane] = span.right;
      tracks.add(
        Positioned(
          key: ValueKey(('chart-period', span.event.id)),
          top: 1 + lane * 6,
          left: span.left,
          width: span.right - span.left,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: (span.color ?? scheme.onSurfaceVariant).withValues(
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
        if (tracks.isNotEmpty)
          Positioned.fill(
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final x = details.localPosition.dx;
                final hits = spans.where((s) => s.left <= x && x <= s.right);
                if (hits.isNotEmpty) {
                  onTap([for (final span in hits) span.event]);
                }
              },
            ),
          ),
        for (final entry in groups.entries)
          Positioned(
            left: entry.key - _target / 2,
            bottom: 0,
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
    final color = group.every((s) => s.color == first.color)
        ? first.color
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
            time.format(event.timestamp.toLocal()),
            if (end != null) '– ${time.format(end.toLocal())}',
          ].join(' ');
    return IconButton(
      tooltip: label,
      onPressed: () => onTap([for (final span in group) span.event]),
      padding: EdgeInsets.zero,
      icon: CircleAvatar(
        radius: 15,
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
  const _Span(this.event, this.left, this.right, this.color);

  final HealthEvent event;
  final double left;
  final double right;
  final Color? color;

  double get center => (left + right) / 2;
}
