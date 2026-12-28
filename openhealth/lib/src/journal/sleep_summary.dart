import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../health_chart_presentation.dart';
import '../health_chart_reader.dart';

/// The chart shows one session. Its detail separates time recorded asleep
/// from gaps without turning every stage into an activity.
class SleepSummary extends StatelessWidget {
  const SleepSummary({
    required this.event,
    required this.eventColors,
    super.key,
  });

  final HealthChartEvent event;
  final bool eventColors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final color = eventColors
        ? event.kind.color(context)
        : theme.colorScheme.onSurface;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final asleep = event.sleepDuration!;
    final gaps = event.sleepGaps;

    Widget endpoint(DateTime instant, {bool end = false}) {
      final local = instant.toLocal();
      final time = TimeOfDay.fromDateTime(local).format(context);
      return Expanded(
        child: Column(
          crossAxisAlignment: end
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              time,
              semanticsLabel: '${end ? l.journalEnd : l.journalStart} · $time',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              MaterialLocalizations.of(context).formatMediumDate(local),
              textAlign: end ? TextAlign.end : TextAlign.start,
              style: muted,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              activityDurationLabel(context, asleep, compact: true),
              semanticsLabel: activityDurationLabel(context, asleep),
              style: theme.textTheme.headlineSmall,
            ),
            if (gaps > Duration.zero)
              Text(
                '${l.healthSleepGaps} · ${activityDurationLabel(context, gaps, compact: true)}',
                semanticsLabel:
                    '${l.healthSleepGaps} · ${activityDurationLabel(context, gaps)}',
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: ColoredBox(
            color: theme.colorScheme.outlineVariant,
            child: CustomPaint(
              key: const ValueKey('sleep-timeline'),
              size: const Size.fromHeight(12),
              painter: _SleepIntervals(event, color),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            endpoint(event.timestamp),
            const SizedBox(width: 8),
            endpoint(event.end, end: true),
          ],
        ),
      ],
    );
  }
}

class _SleepIntervals extends CustomPainter {
  const _SleepIntervals(this.event, this.color);

  final HealthChartEvent event;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final elapsed = event.end.difference(event.timestamp).inMicroseconds;
    if (elapsed <= 0) return;
    double x(DateTime at) =>
        size.width * (at.difference(event.timestamp).inMicroseconds / elapsed);
    final fill = Paint()..color = color;
    for (final interval in event.sleepIntervals) {
      canvas.drawRect(
        Rect.fromLTRB(x(interval.start), 0, x(interval.end), size.height),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_SleepIntervals oldDelegate) =>
      event != oldDelegate.event || color != oldDelegate.color;
}
