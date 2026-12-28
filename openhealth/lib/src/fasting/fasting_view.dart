import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../chart_peaks.dart';
import '../glance_settings.dart';
import '../glance_theme.dart';
import 'fasting.dart';
import 'fasting_controller.dart';

String fastingDuration(BuildContext context, Duration value) {
  final l = context.l10n;
  return [
    if (value.inHours > 0) l.timeframeHoursShort(value.inHours),
    if (value.inMinutes % 60 > 0 || value.inHours == 0)
      l.timeframeMinutesShort(value.inMinutes % 60),
  ].join(' ');
}

String _clock(BuildContext context, DateTime time) =>
    TimeOfDay.fromDateTime(time.toLocal()).format(context);

String _title(BuildContext context, FastingStatus status) {
  final l = context.l10n;
  final elapsed = status.elapsed;
  if (status.belowRange) return l.fastingLow;
  if (elapsed == null) return l.fastingUnknown;
  if (status.eating) {
    return status.estimated
        ? '${l.fastingPossibleMeal} · ${_clock(context, status.foodAt!.toLocal())}'
        : l.fastingEatingWindow;
  }
  final time = fastingDuration(context, elapsed);
  return status.missingReadings
      ? l.fastingUpTo(time)
      : status.estimated
      ? l.fastingAbout(time)
      : l.fastingElapsed(time);
}

String _schedule(BuildContext context, FastingStatus status) {
  final l = context.l10n;
  final open = status.openWindow;
  return open == null
      ? l.fastingOpens(_clock(context, status.nextWindow.start))
      : l.fastingCloses(_clock(context, open.end));
}

/// One line below the current reading. Tap it for details and settings.
class FastingPill extends StatelessWidget {
  const FastingPill({required this.status, required this.onTap, super.key});

  final FastingStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final timed = !status.eating && status.elapsed != null;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        key: const ValueKey('fasting-pill'),
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 30,
                child: timed
                    ? _Ring(status: status, stroke: 3.5)
                    : Icon(
                        status.eating
                            ? Icons.restaurant_rounded
                            : Icons.schedule_rounded,
                        size: 21,
                      ),
              ),
              const SizedBox(width: 11),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title(context, status),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      _schedule(context, status),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.status, required this.stroke, this.child});

  final FastingStatus status;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      excluding: child == null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: CircularProgressIndicator(
              value: status.progress,
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              color: status.reachedGoal
                  ? GlanceColors.good(context)
                  : colors.primary,
              backgroundColor: colors.outlineVariant,
            ),
          ),
          if (child != null) Center(child: child),
          if (child == null && status.reachedGoal)
            Icon(
              Icons.check_rounded,
              size: 17,
              color: GlanceColors.good(context),
            ),
        ],
      ),
    );
  }
}

/// [status] is recalculated when the plan or [updates] change, so an open
/// sheet never shows an old duration or hides a low reading.
Future<void> showFastingSheet(
  BuildContext context, {
  required FastingController controller,
  required Listenable updates,
  required FastingStatus Function(FastingPlan plan) status,
  required String limit,
  required ValueChanged<ChartPeak> onReview,
  required VoidCallback onLogMeal,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => ListenableBuilder(
    listenable: Listenable.merge([controller, updates]),
    builder: (context, _) {
      final plan = controller.value;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        context.l10n.fastingTitle,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              if (plan.enabled)
                _Details(
                  status: status(plan),
                  onReview: (peak) {
                    Navigator.pop(context);
                    onReview(peak);
                  },
                  onLogMeal: () {
                    Navigator.pop(context);
                    onLogMeal();
                  },
                ),
              _PlanSection(
                plan: plan,
                limit: limit,
                onChanged: (next) => saveFastingPlan(context, controller, next),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

Future<void> saveFastingPlan(
  BuildContext context,
  FastingController controller,
  FastingPlan next,
) async {
  if (await controller.save(next) || !context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(context.l10n.glanceSaveError)));
}

/// The schedule as one line. Its controls appear on request.
class _PlanSection extends StatefulWidget {
  const _PlanSection({
    required this.plan,
    required this.limit,
    required this.onChanged,
  });

  final FastingPlan plan;
  final String limit;
  final ValueChanged<FastingPlan> onChanged;

  @override
  State<_PlanSection> createState() => _PlanSectionState();
}

class _PlanSectionState extends State<_PlanSection> {
  late bool _editing = !widget.plan.enabled;

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return FastingPlanEditor(
        plan: widget.plan,
        limit: widget.limit,
        onChanged: widget.onChanged,
      );
    }
    return ListTile(
      key: const ValueKey('fasting-edit'),
      contentPadding: EdgeInsets.zero,
      title: Text(context.l10n.fastingEatingWindow),
      subtitle: Text(_hours(context, widget.plan)),
      trailing: const Icon(Icons.expand_more_rounded),
      onTap: () => setState(() => _editing = true),
    );
  }
}

String _hours(BuildContext context, FastingPlan plan) {
  String clock(int minutes) => TimeOfDay(
    hour: minutes ~/ 60 % 24,
    minute: minutes % 60,
  ).format(context);
  return '${clock(plan.opens)} – ${clock(plan.opens + plan.hours * 60)}';
}

class _Details extends StatelessWidget {
  const _Details({
    required this.status,
    required this.onReview,
    required this.onLogMeal,
  });

  final FastingStatus status;
  final ValueChanged<ChartPeak> onReview;
  final VoidCallback onLogMeal;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final elapsed = status.elapsed;
    final food = status.foodAt?.toLocal();
    final fat = status.fatBurning;
    if (status.belowRange ||
        (status.eating && !status.estimated) ||
        elapsed == null ||
        food == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Text(
              _title(context, status),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              status.belowRange
                  ? l.fastingLowDetail
                  : _schedule(context, status),
              textAlign: TextAlign.center,
              style: muted,
            ),
            if (!status.belowRange && !status.eating) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onLogMeal,
                icon: const Icon(Icons.restaurant_rounded, size: 19),
                label: Text(l.journalMeal),
              ),
            ],
          ],
        ),
      );
    }
    final since = [
      if (!DateUtils.isSameDay(food, status.now.toLocal()))
        MaterialLocalizations.of(context).formatShortDate(food),
      _clock(context, food),
    ].join(' · ');
    final prefix = status.estimated || status.missingReadings ? '~' : '';
    return Column(
      children: [
        const SizedBox(height: 10),
        SizedBox.square(
          dimension: MediaQuery.textScalerOf(
            context,
          ).scale(188).clamp(188.0, 270.0),
          child: _Ring(
            status: status,
            stroke: 12,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$prefix${fastingDuration(context, elapsed)}',
                      semanticsLabel: _title(context, status),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.8,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      l.fastingGoal(fastingDuration(context, status.plan.goal)),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          status.estimated
              ? '${l.fastingPossibleMeal} · $since'
              : l.fastingSince(since),
          style: theme.textTheme.titleMedium,
        ),
        if (status.estimated) Text(l.fastingGuess, style: muted),
        if (status.rise case final rise?)
          TextButton(
            key: const ValueKey('fasting-review'),
            onPressed: () => onReview(rise),
            child: Text(l.fastingReview),
          ),
        if (status.missingReadings)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l.fastingGap,
              textAlign: TextAlign.center,
              style: muted,
            ),
          ),
        if (fat != null && fat != FatBurning.low) ...[
          const SizedBox(height: 18),
          _FatBurningBar(fat),
        ],
        const Divider(height: 36),
      ],
    );
  }
}

class _FatBurningBar extends StatelessWidget {
  const _FatBurningBar(this.level);

  final FatBurning level;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      key: const ValueKey('fat-burning'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l.fastingFat, style: theme.textTheme.titleMedium),
            ),
            Text(
              switch (level) {
                FatBurning.low => l.fastingFatLow,
                FatBurning.rising => l.fastingFatRising,
                FatBurning.higher => l.fastingFatHigher,
              },
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final step in FatBurning.values) ...[
                if (step.index > 0) const SizedBox(width: 4),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: step.index <= level.index
                          ? GlanceColors.high(context)
                          : colors.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const SizedBox(height: 8),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l.fastingFatNote,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class FastingPlanEditor extends StatelessWidget {
  const FastingPlanEditor({
    required this.plan,
    required this.limit,
    required this.onChanged,
    super.key,
  });

  final FastingPlan plan;
  final String limit;
  final ValueChanged<FastingPlan> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final opens = TimeOfDay(hour: plan.opens ~/ 60, minute: plan.opens % 60);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          key: const ValueKey('fasting-enabled'),
          contentPadding: EdgeInsets.zero,
          activeTrackColor: theme.colorScheme.onSurfaceVariant,
          title: Text(
            l.fastingEatingWindow,
            style: theme.textTheme.titleMedium,
          ),
          subtitle: plan.enabled ? Text(_hours(context, plan)) : null,
          value: plan.enabled,
          onChanged: (value) => onChanged(plan.copyWith(enabled: value)),
        ),
        if (plan.enabled) ...[
          const SizedBox(height: 8),
          GlanceSegments<int>(
            values: {
              for (final hours in FastingPlan.choices)
                hours: '${24 - hours}:$hours',
            },
            selected: plan.hours,
            onChanged: (hours) => onChanged(plan.copyWith(hours: hours)),
          ),
          ListTile(
            key: const ValueKey('fasting-opens'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.fastingStarts),
            trailing: Text(
              opens.format(context),
              style: theme.textTheme.titleMedium,
            ),
            onTap: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: opens,
              );
              if (time != null) {
                onChanged(
                  plan.copyWith(opens: time.hour * 60 + time.minute),
                );
              }
            },
          ),
          const SizedBox(height: 4),
          Text(l.fastingDetect(limit), style: muted),
          const SizedBox(height: 10),
        ],
        Text(l.fastingSafety, style: muted),
      ],
    );
  }
}

/// Shared by the app's settings and the sample's.
Widget fastingSettingsRow(BuildContext context, {required String limit}) {
  final l = context.l10n;
  final plan = FastingScope.maybeOf(context)?.value ?? const FastingPlan();
  return GlanceSettingsRow(
    key: const ValueKey('settings-fasting'),
    icon: Icons.timelapse_rounded,
    title: l.fastingTitle,
    value: plan.enabled ? '${24 - plan.hours}:${plan.hours}' : l.fastingOff,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => GlanceSettingsPage(
          title: context.l10n.fastingTitle,
          child: FastingSettingsPane(limit: limit),
        ),
      ),
    ),
  );
}

/// The same controls from Settings, without a sensor or any readings.
class FastingSettingsPane extends StatelessWidget {
  const FastingSettingsPane({required this.limit, super.key});

  final String limit;

  @override
  Widget build(BuildContext context) {
    final controller = FastingScope.maybeOf(context)!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        FastingPlanEditor(
          plan: controller.value,
          limit: limit,
          onChanged: (next) => saveFastingPlan(context, controller, next),
        ),
      ],
    );
  }
}
