import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_localizations_extension.dart';
import 'health_chart_reader.dart';
import 'glance_theme.dart';

String activityDurationLabel(
  BuildContext context,
  Duration duration, {
  bool compact = false,
}) {
  final l = context.l10n;
  final hoursLabel = compact ? l.timeframeHoursShort : l.durationHours;
  final minutesLabel = compact
      ? l.timeframeMinutesShort
      : l.trendsCoverageMinutes;
  final minutes = duration.inMinutes % Duration.minutesPerHour;
  if (duration.inMinutes == 0) return '< ${minutesLabel(1)}';
  return [
    if (duration.inHours > 0) hoursLabel(duration.inHours),
    if (minutes > 0) minutesLabel(minutes),
  ].join(' ');
}

extension ChartCategoryPresentation on HealthChartKind {
  String label(BuildContext context, DataSource source) {
    final l = context.l10n;
    final android = source == DataSource.healthConnect;
    return switch (this) {
      HealthChartKind.sleep => l.healthChartSleep,
      HealthChartKind.workout => l.healthChartWorkout,
      HealthChartKind.nutrition => l.healthChartFood,
      HealthChartKind.water => l.healthChartWater,
      HealthChartKind.caffeine => l.healthChartCaffeine,
      HealthChartKind.activeEnergy => l.healthChartActiveEnergy,
      HealthChartKind.basalEnergy => l.healthChartBasalEnergy,
      HealthChartKind.steps => l.healthChartSteps,
      HealthChartKind.distance =>
        android ? l.healthChartDistance : l.healthChartWalkingRunning,
      HealthChartKind.exerciseTime => l.healthChartExerciseTime,
      HealthChartKind.flights => l.healthChartFlights,
      HealthChartKind.heartRate => l.healthChartHeartRate,
      HealthChartKind.restingHeartRate => l.healthChartRestingHeartRate,
      HealthChartKind.heartRateVariability =>
        '${l.healthChartHrv} (${android ? 'RMSSD' : 'SDNN'})',
      HealthChartKind.respiratoryRate => l.healthChartRespiratoryRate,
      HealthChartKind.oxygenSaturation => l.healthChartOxygen,
      HealthChartKind.weight => l.healthChartWeight,
      HealthChartKind.bodyFat => l.healthChartBodyFat,
      HealthChartKind.mindful => l.healthChartMindful,
    };
  }

  IconData get icon => switch (this) {
    HealthChartKind.sleep => Icons.bedtime_outlined,
    HealthChartKind.workout => Icons.directions_run_rounded,
    HealthChartKind.nutrition => Icons.restaurant_rounded,
    HealthChartKind.water => Icons.water_drop_outlined,
    HealthChartKind.caffeine => Icons.coffee_outlined,
    HealthChartKind.activeEnergy => Icons.local_fire_department_outlined,
    HealthChartKind.basalEnergy => Icons.spa_outlined,
    HealthChartKind.steps => Icons.directions_walk_rounded,
    HealthChartKind.distance => Icons.route_outlined,
    HealthChartKind.exerciseTime => Icons.timer_outlined,
    HealthChartKind.flights => Icons.stairs_outlined,
    HealthChartKind.heartRate => Icons.favorite_outline_rounded,
    HealthChartKind.restingHeartRate => Icons.favorite_rounded,
    HealthChartKind.heartRateVariability => Icons.monitor_heart_outlined,
    HealthChartKind.respiratoryRate => Icons.air_rounded,
    HealthChartKind.oxygenSaturation => Icons.bloodtype_outlined,
    HealthChartKind.weight => Icons.scale_outlined,
    HealthChartKind.bodyFat => Icons.percent_rounded,
    HealthChartKind.mindful => Icons.self_improvement_rounded,
  };

  Color color(BuildContext context) => switch (this) {
    HealthChartKind.sleep ||
    HealthChartKind.water ||
    HealthChartKind.mindful => GlanceColors.sleep(context),
    HealthChartKind.nutrition ||
    HealthChartKind.caffeine => GlanceColors.food(context),
    HealthChartKind.activeEnergy ||
    HealthChartKind.basalEnergy ||
    HealthChartKind.steps ||
    HealthChartKind.distance ||
    HealthChartKind.exerciseTime ||
    HealthChartKind.flights ||
    HealthChartKind.workout => GlanceColors.exercise(context),
    _ => Theme.of(context).colorScheme.onSurfaceVariant,
  };

  bool get isPeriod => switch (this) {
    HealthChartKind.sleep ||
    HealthChartKind.workout ||
    HealthChartKind.mindful => true,
    _ => false,
  };

  bool get isHourly => switch (this) {
    HealthChartKind.activeEnergy ||
    HealthChartKind.basalEnergy ||
    HealthChartKind.steps ||
    HealthChartKind.distance ||
    HealthChartKind.exerciseTime ||
    HealthChartKind.flights ||
    HealthChartKind.heartRate ||
    HealthChartKind.respiratoryRate => true,
    _ => false,
  };
}

extension ChartRecordPresentation on HealthChartEvent {
  String sourceLabel(BuildContext context) => source == DataSource.healthConnect
      ? context.l10n.healthConnect
      : context.l10n.appleHealth;

  String label(BuildContext context) => switch (kind) {
    HealthChartKind.workout => context.l10n.journalExercise,
    HealthChartKind.nutrition => food ?? context.l10n.healthChartFood,
    _ => kind.label(context, source),
  };

  String preview(BuildContext context) {
    final first = samples.first;
    final quantity = amount(context, first);
    return kind == HealthChartKind.nutrition
        ? '${metricLabel(context, first)} $quantity'
        : quantity;
  }

  String metricLabel(BuildContext context, HealthChartSample sample) {
    final l = context.l10n;
    return switch (sample.metric) {
      'calories' => l.healthChartCalories,
      'carbs' => l.healthChartCarbs,
      'protein' => l.healthChartProtein,
      'fat' => l.healthChartFat,
      'sugar' => l.healthChartSugar,
      'fiber' => l.healthChartFiber,
      _ => kind.label(context, source),
    };
  }

  String amount(BuildContext context, HealthChartSample sample) {
    final l = context.l10n;
    final unit = switch (kind) {
      HealthChartKind.nutrition => sample.metric == 'calories' ? 'kcal' : 'g',
      HealthChartKind.activeEnergy || HealthChartKind.basalEnergy => 'kcal',
      HealthChartKind.caffeine => 'mg',
      HealthChartKind.water => 'mL',
      HealthChartKind.steps => l.healthChartStepUnit,
      HealthChartKind.flights => l.healthChartFlightUnit,
      HealthChartKind.distance => 'km',
      HealthChartKind.weight => 'kg',
      HealthChartKind.exerciseTime => l.healthChartMinuteUnit,
      HealthChartKind.heartRate ||
      HealthChartKind.restingHeartRate => l.healthChartBeatUnit,
      HealthChartKind.heartRateVariability => 'ms',
      HealthChartKind.respiratoryRate => l.healthChartBreathsUnit,
      HealthChartKind.oxygenSaturation || HealthChartKind.bodyFat => '%',
      _ => throw StateError('An interval has no quantity.'),
    };
    final locale = Localizations.localeOf(context).languageCode;
    final value = sample.value!;
    final number = NumberFormat('#,##0.##', locale);
    final text = value > 0 && value < .01
        ? '<${number.format(.01)}'
        : number.format(value);
    return unit == '%' ? '$text%' : '$text $unit';
  }

  String? explanation(BuildContext context) {
    final l = context.l10n;
    final android = source == DataSource.healthConnect;
    return switch (kind) {
      HealthChartKind.sleep =>
        android ? l.healthConnectSleepDetail : l.healthChartSleepDetail,
      HealthChartKind.workout => l.healthChartWorkoutDetail,
      HealthChartKind.heartRate ||
      HealthChartKind.respiratoryRate => l.healthChartHourlyAverage,
      HealthChartKind.basalEnergy when android =>
        '${l.healthChartHourlyTotal} ${l.healthChartBasalEstimate}',
      _ => kind.isHourly ? l.healthChartHourlyTotal : null,
    };
  }
}
