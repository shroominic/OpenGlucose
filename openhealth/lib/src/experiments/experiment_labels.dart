import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_localizations_extension.dart';
import '../glance_theme.dart';
import '../journal/journal_event.dart';
import '../journal/meal_glucose.dart';
import 'experiment_controller.dart';

extension ExperimentLabels on ExperimentKind {
  String title(AppLocalizations l) => switch (this) {
    ExperimentKind.order => l.expOrder,
    ExperimentKind.walk => l.expWalk,
    ExperimentKind.breakfast => l.expBreakfast,
    ExperimentKind.meditate => l.expMeditate,
    ExperimentKind.squats => l.expSquats,
  };

  String firstLabel(AppLocalizations l) => switch (this) {
    ExperimentKind.order => l.expTogether,
    ExperimentKind.breakfast => l.expBreakfastA,
    _ => l.expUsual,
  };

  String secondLabel(AppLocalizations l) => switch (this) {
    ExperimentKind.order => l.expLast,
    ExperimentKind.walk => l.expStroll,
    ExperimentKind.breakfast => l.expBreakfastB,
    ExperimentKind.meditate => l.expQuiet,
    ExperimentKind.squats => l.expReps,
  };

  String help(AppLocalizations l) => switch (this) {
    ExperimentKind.order => l.expOrderHelp,
    ExperimentKind.walk => l.expWalkHelp,
    ExperimentKind.breakfast => l.expBreakfastHelp,
    ExperimentKind.meditate => l.expMeditateHelp,
    ExperimentKind.squats => l.expSquatsHelp,
  };

  IconData get icon => switch (this) {
    ExperimentKind.order => Icons.restaurant_rounded,
    ExperimentKind.walk => Icons.directions_walk_rounded,
    ExperimentKind.breakfast => Icons.breakfast_dining_outlined,
    ExperimentKind.meditate => Icons.self_improvement_rounded,
    ExperimentKind.squats => Icons.fitness_center_rounded,
  };

  Color color(BuildContext context) =>
      hasActivity ? GlanceColors.exercise(context) : GlanceColors.food(context);
}

enum TrialStatus {
  ready,
  nextDay,
  waiting,
  expired,
  changed
  ;

  bool get unavailable => this == expired || this == changed;

  String label(AppLocalizations l, ExperimentRun run) => switch (this) {
    ready => run.next(l),
    nextDay => l.expNextDay,
    waiting => l.mealGlucoseWaiting,
    expired => l.expActivityLimit,
    changed => l.expChanged,
  };
}

extension TrialLabels on ExperimentRun {
  /// The next stored step can still be too early, too late or unavailable.
  /// Resolve it against the current journal before offering any action.
  TrialStatus status(ExperimentController controller, DateTime now) {
    if (!controller.intact(this)) return TrialStatus.changed;
    final a = controller.entry(first);
    final b = controller.entry(second);
    if (a != null &&
        b == null &&
        !ExperimentController.canFollow(a.timestamp, now)) {
      return TrialStatus.nextDay;
    }
    if (step == ExperimentStep.start || step == ExperimentStep.finish) {
      if (!controller.activityInTime(this, now)) return TrialStatus.expired;
    } else if (kind.beforeMeal && activity != null && b == null) {
      final end = journalEventEnd(controller.entry(activity)!)!;
      if (now.isBefore(end) ||
          now.difference(end) > const Duration(minutes: 30)) {
        return TrialStatus.expired;
      }
    }
    if (step == ExperimentStep.review &&
        b != null &&
        now.isBefore(b.timestamp.add(MealGlucoseData.policy.responseWindow))) {
      return TrialStatus.waiting;
    }
    return TrialStatus.ready;
  }

  String next(AppLocalizations l) => switch (step) {
    ExperimentStep.firstMeal => l.expLogA,
    ExperimentStep.secondMeal => l.expLogB,
    ExperimentStep.start => kind.secondLabel(l),
    ExperimentStep.finish => l.expFinishActivity,
    ExperimentStep.review => l.expCompare,
  };
}

class ExperimentPill extends StatelessWidget {
  const ExperimentPill({
    required this.run,
    required this.controller,
    required this.clock,
    required this.open,
    super.key,
  });
  final ExperimentRun run;
  final ExperimentController controller;
  final DateTime Function() clock;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final status = run.status(controller, clock());
    if (status.unavailable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          key: const ValueKey('experiment-pill'),
          borderRadius: BorderRadius.circular(28),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Icon(run.kind.icon, color: run.kind.color(context)),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (run.started case final start?)
                        ExperimentElapsed(
                          start: start,
                          clock: clock,
                          compact: true,
                        )
                      else
                        Text(
                          status.label(l, run),
                          style: theme.textTheme.labelLarge,
                        ),
                      Text(run.kind.title(l), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String experimentDuration(Duration duration) {
  final total = duration.isNegative ? Duration.zero : duration;
  return '${total.inMinutes.toString().padLeft(2, '0')}:${total.inSeconds.remainder(60).toString().padLeft(2, '0')}';
}

/// Only this text ticks each second. Reading the clock rather than counting
/// ticks includes elapsed time while the route or the app was suspended.
class ExperimentElapsed extends StatefulWidget {
  const ExperimentElapsed({
    required this.start,
    required this.clock,
    this.compact = false,
    super.key,
  });
  final DateTime start;
  final DateTime Function() clock;
  final bool compact;

  @override
  State<ExperimentElapsed> createState() => _ExperimentElapsedState();
}

class _ExperimentElapsedState extends State<ExperimentElapsed> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (TickerMode.valuesOf(context).enabled) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = experimentDuration(widget.clock().difference(widget.start));
    final text = Theme.of(context).textTheme;
    final style = widget.compact ? text.labelLarge : text.displayMedium;
    return Text(
      widget.compact ? '${context.l10n.expFinishActivity} · $value' : value,
      textAlign: widget.compact ? TextAlign.start : TextAlign.center,
      style: style?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
