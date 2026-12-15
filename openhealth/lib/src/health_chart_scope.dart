import 'package:flutter/widgets.dart';

import 'health_chart.dart';

/// The dashboard, its sheets and Settings share one foreground snapshot.
class HealthChartScope extends InheritedNotifier<HealthChartController> {
  const HealthChartScope({
    required HealthChartController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static HealthChartController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HealthChartScope>()?.notifier;
}
