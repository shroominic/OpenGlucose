import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dashboard_chart_series.dart';
import 'display_preferences.dart';

/// The two limits stay visible when the optional neutral shading is off.
void paintChartReferenceRange(
  Canvas canvas,
  Rect band, {
  required ColorScheme scheme,
  required bool showBand,
}) {
  if (showBand) {
    final dark = scheme.brightness == Brightness.dark;
    canvas.drawRect(
      band,
      Paint()..color = scheme.onSurface.withValues(alpha: dark ? .055 : .04),
    );
  }
  final line = Paint()
    ..color = scheme.outlineVariant
    ..strokeWidth = 1;
  canvas.drawLine(band.topLeft, band.topRight, line);
  canvas.drawLine(band.bottomLeft, band.bottomRight, line);
}

typedef ChartTick = ({double value, double labelY});

/// A single linear scale for the trace, reference band, and axis labels.
/// Changing units must not move the trace or the reference lines.
class DashboardChartScale {
  DashboardChartScale({
    required this.plot,
    required List<ChartSample> samples,
    required DisplayPreferences preferences,
    required double labelHeight,
  }) : low = preferences.unit.convertFromMgdl(preferences.targetLowMgdl),
       high = preferences.unit.convertFromMgdl(preferences.targetHighMgdl) {
    var min = low;
    var max = high;
    for (final sample in samples) {
      // Include the originals, so optional cleanup never moves the axis for
      // a removed spike and a selected value stays within the scale.
      min = math.min(min, math.min(sample.value, sample.trace));
      max = math.max(max, math.max(sample.value, sample.trace));
    }
    below = min < low;
    above = max > high;
    // Leave context outside both limits, even for a very flat history.
    final padding = (max - min) * .15;
    _upper = max + padding;
    _span = _upper - math.max(0, min - padding);

    // For a narrow range or a large excursion, move only the text. The
    // horizontal lines and threshold crossings stay at the true values.
    final gap = math.min(plot.height, labelHeight + 3);
    final middle = (y(high) + y(low)) / 2;
    final top = math
        .min(y(high), middle - gap / 2)
        .clamp(
          plot.top,
          math.max(plot.top, plot.bottom - gap),
        )
        .toDouble();
    ticks = [
      (value: high, labelY: top),
      (value: low, labelY: math.max(y(low), top + gap)),
    ];
  }

  final Rect plot;
  final double low;
  final double high;
  late final bool below;
  late final bool above;
  late final double _upper;
  late final double _span;
  late final List<ChartTick> ticks;

  double y(double value) => plot.top + plot.height * (_upper - value) / _span;
}
