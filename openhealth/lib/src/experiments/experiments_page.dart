import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../glance_theme.dart';
import '../journal/journal.dart';
import '../journal/meal_glucose.dart';
import 'experiment_controller.dart';
import 'experiment_labels.dart';
import 'experiment_results.dart';

class ExperimentsPage extends StatefulWidget {
  const ExperimentsPage({
    required this.controller,
    required this.data,
    required this.updates,
    this.canShowChart,
    this.openActive = false,
    super.key,
  });

  final ExperimentController controller;
  final MealGlucoseData Function() data;
  final Listenable updates;
  final bool Function()? canShowChart;
  final bool openActive;

  @override
  State<ExperimentsPage> createState() => _ExperimentsPageState();
}

enum _Page { library, plan, current, past, sleep }

class _ExperimentsPageState extends State<ExperimentsPage> {
  ExperimentController get controller => widget.controller;
  JournalController get journal => controller.journal;
  DateTime get now => widget.data().now;
  late _Page _page = widget.openActive ? _Page.current : _Page.library;
  late ExperimentKind _selection;
  HealthEvent? _baseline;
  ExperimentRun? _past;
  bool _confirmed = false;
  bool _remind = false;
  bool _working = false;

  void _go(_Page page) => setState(() {
    _page = page;
    _confirmed = false;
    _remind = false;
  });

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );

  Future<void> _save(
    Future<bool> Function() write, {
    _Page next = _Page.current,
    bool toChart = false,
    bool cancelReminder = false,
  }) async {
    if (_working || journal.busy) return;
    setState(() => _working = true);
    try {
      if (cancelReminder && !await controller.cancelReminder() && mounted) {
        _notice(context.l10n.expReminderCancelFailed);
      }
      if (!mounted) return;
      final ok = await write();
      if (!mounted) return;
      if (!ok) {
        _notice(context.l10n.journalSaveError);
      } else if (toChart && (widget.canShowChart?.call() ?? false)) {
        Navigator.of(context).pop(true);
      } else {
        _go(next);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _remove(ExperimentRun run) async {
    final l = context.l10n;
    final past = run == _past;
    final label = past ? l.expForget : l.expStop;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text(l.expKeepLog),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    await _save(
      past ? () => controller.forget(run) : controller.stop,
      next: _Page.library,
      cancelReminder: !past && run.kind.afterMeal && run.second != null,
    );
  }

  Future<void> _chooseMeal() async {
    final data = widget.data();
    final meals = controller.mealsBefore(data.now);
    final selected = await showModalBottomSheet<HealthEvent>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          itemCount: meals.length,
          itemBuilder: (context, index) => JournalEventRow(
            event: meals[index],
            eventColors: true,
            showDate: true,
            onTap: () {
              if (!controller.sufficient(meals[index], data)) {
                Navigator.pop(context);
                _notice(this.context.l10n.mealGlucoseInsufficient);
                return;
              }
              Navigator.pop(context, meals[index]);
            },
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _baseline = selected;
      _confirmed = false;
    });
  }

  Future<void> _log(ExperimentRun run) async {
    final l = context.l10n;
    final copy = run.first != null && run.kind != ExperimentKind.breakfast;
    final payload = copy ? controller.entry(run.first)?.payload : null;
    final meal = await showJournalMealEditor(
      context,
      journal,
      anchor: now,
      draft: payload is MealPayload ? payload : null,
      validate: (e) => switch (controller.checkMeal(e, now)) {
        null => null,
        MealIssue.time => l.journalFuture,
        MealIssue.differentDay => l.trialSeparateDays,
        MealIssue.mismatch => l.expMealMismatch,
        MealIssue.activity => l.expActivityLimit,
      },
      onSave: (event) => controller.saveMeal(
        event,
        now,
        reminderBody: _remind ? l.experimentReminderBody : null,
      ),
    );
    if (!mounted || meal == null) return;
    if (controller.reminderFailed) {
      _notice(l.expReminderFailed);
      controller.reminderFailed = false;
    }
    _go(_Page.current);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final title = switch (_page) {
      _Page.library => l.experimentsTitle,
      _Page.plan => _selection.title(l),
      _Page.sleep => l.expMorning,
      _Page.current => controller.current?.kind.title(l) ?? l.experimentsTitle,
      _Page.past => _past!.kind.title(l),
    };
    final nested =
        _page != _Page.library &&
        !(_page == _Page.current && widget.openActive);
    return PopScope<bool>(
      canPop: !nested && !_working,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && !_working) _go(_Page.library);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            title,
            maxLines: 2,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  controller,
                  journal,
                  widget.updates,
                ]),
                builder: (context, _) {
                  final data = widget.data();
                  final run = controller.current;
                  return AbsorbPointer(
                    absorbing: _working || journal.busy,
                    child: ListView(
                      key: ValueKey((_page, run?.step)),
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                      children: [
                        if (journal.isSample)
                          Text(
                            l.sampleDataNotSensor,
                            style: Theme.of(context).textTheme.labelMedium,
                            textAlign: TextAlign.center,
                          ),
                        if (!journal.ready || !controller.ready)
                          if (journal.loadFailed || controller.failed)
                            Column(
                              children: [
                                Text(l.journalLoadError),
                                TextButton(
                                  onPressed: () async {
                                    if (!journal.ready) await journal.load();
                                    await controller.load();
                                  },
                                  child: Text(l.tryAgain),
                                ),
                              ],
                            )
                          else
                            const Center(
                              child: CircularProgressIndicator.adaptive(),
                            )
                        else
                          ...switch (_page) {
                            _Page.library => _library(data),
                            _Page.plan => _plan(_selection),
                            _Page.current =>
                              run == null ? _library(data) : _active(run, data),
                            _Page.past => _result(_past!, data, past: true),
                            _Page.sleep => [
                              MorningReview(
                                data: data,
                                journal: journal.events,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.bedtime_outlined),
                                onPressed: () => showJournalEditor(
                                  context,
                                  journal,
                                  JournalKind.sleep,
                                  anchor: now,
                                ),
                                label: Text(l.journalSleep),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => showJournalEditor(
                                  context,
                                  journal,
                                  JournalKind.note,
                                  anchor: now,
                                ),
                                label: Text(l.journalNote),
                              ),
                            ],
                          },
                      ].expand((w) => [w, const SizedBox(height: 16)]).toList(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(List<Widget> children) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: children,
      ),
    ),
  );

  Widget _row(
    IconData icon,
    Color color,
    String title,
    String? subtitle,
    VoidCallback tap, {
    Key? key,
  }) => ListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    leading: DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Icon(icon, color: color),
      ),
    ),
    title: Text(title, style: Theme.of(context).textTheme.titleMedium),
    subtitle: subtitle == null
        ? null
        : Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: tap,
  );

  void _choose(ExperimentKind kind, {HealthEvent? meal}) {
    _selection = kind;
    _baseline = meal;
    _go(_Page.plan);
  }

  List<Widget> _library(MealGlucoseData data) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final current = controller.current;
    final status = current?.status(controller, data.now);
    final repeated = current == null
        ? controller.repeatedMeal(data.now, data: data)
        : null;
    final morning = MorningReview.hasPattern(
      data: data,
      journal: journal.events,
    );
    final suggested = repeated == null
        ? ExperimentKind.order
        : ExperimentKind.walk;
    final tint = suggested.color(context);
    final sleep = _row(
      Icons.bedtime_outlined,
      GlanceColors.sleep(context),
      l.expMorning,
      morning ? l.sleepReviewRepeated : l.journalSleep,
      () => _go(_Page.sleep),
      key: const ValueKey('experiment-sleep'),
    );
    return [
      if (current != null)
        _panel([
          if (!status!.unavailable)
            Text(l.expActive, style: theme.textTheme.labelLarge),
          Text(current.kind.title(l), style: theme.textTheme.headlineSmall),
          if (status != TrialStatus.ready) Text(status.label(l, current)),
          FilledButton(
            key: const ValueKey('experiment-resume'),
            onPressed: () => _go(_Page.current),
            child: Text(
              status == TrialStatus.ready ? current.next(l) : l.trendsDetails,
            ),
          ),
        ]),
      if (morning) sleep,
      if (current == null) ...[
        _panel([
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      l.expSuggested,
                      style: theme.textTheme.labelLarge?.copyWith(color: tint),
                    ),
                    Text(suggested.title(l), style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(
                radius: 32,
                backgroundColor: tint.withValues(alpha: .12),
                child: Icon(suggested.icon, color: tint, size: 36),
              ),
            ],
          ),
          if (repeated != null) ...[
            Text(
              mealName(repeated),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
            Text(l.expRepeatHint),
          ] else
            Text(suggested.help(l)),
          FilledButton(
            key: ValueKey('experiment-${suggested.name}'),
            onPressed: () => _choose(suggested, meal: repeated),
            child: Text(l.expSeePlan),
          ),
        ]),
        Text(l.expMore, style: theme.textTheme.titleMedium),
        Column(
          children: [
            for (final kind in ExperimentKind.values.where(
              (kind) => kind != suggested,
            ))
              _row(
                kind.icon,
                kind.color(context),
                kind.title(l),
                kind.secondLabel(l),
                () => _choose(kind),
                key: ValueKey('experiment-${kind.name}'),
              ),
          ],
        ),
      ],
      if (!morning) sleep,
      if (controller.history.isNotEmpty) ...[
        const Divider(),
        Text(l.expResults, style: theme.textTheme.titleMedium),
        for (final run in controller.history)
          _row(
            run.kind.icon,
            run.kind.color(context),
            run.kind.title(l),
            _stamp(controller.entry(run.second)),
            () {
              _past = run;
              _go(_Page.past);
            },
          ),
      ],
    ];
  }

  String _stamp(HealthEvent? entry) {
    if (entry == null) return context.l10n.trialUnavailable;
    final at = entry.timestamp.toLocal();
    return [
      if (mealName(entry).isNotEmpty) mealName(entry),
      MaterialLocalizations.of(context).formatMediumDate(at),
      TimeOfDay.fromDateTime(at).format(context),
    ].join(' · ');
  }

  Widget _arms(ExperimentKind kind, {HealthEvent? a, HealthEvent? b}) {
    final l = context.l10n;
    Widget arm(String letter, String title, HealthEvent? meal) => Row(
      spacing: 12,
      children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: Theme.of(context).colorScheme.surface,
          child: Text(letter, style: Theme.of(context).textTheme.titleMedium),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (meal != null)
                Text(
                  _stamp(meal),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
    return _panel([
      arm('A', kind.firstLabel(l), a),
      const Divider(height: 1),
      arm('B', kind.secondLabel(l), b),
    ]);
  }

  List<Widget> _plan(ExperimentKind kind) {
    final l = context.l10n;
    final previous = _baseline;
    return [
      _arms(kind, a: previous),
      Text(kind.help(l), style: Theme.of(context).textTheme.bodyLarge),
      Text(l.expTiming),
      if (controller.mealsBefore(now).isNotEmpty)
        OutlinedButton.icon(
          key: const ValueKey('experiment-previous'),
          onPressed: _chooseMeal,
          icon: const Icon(Icons.history),
          label: Text(l.expUseMeal),
        ),
      if (previous != null)
        CheckboxListTile.adaptive(
          key: const ValueKey('experiment-confirm'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(kind.hasActivity ? l.expNoActivity : l.expConfirmA),
          value: _confirmed,
          onChanged: (selected) =>
              setState(() => _confirmed = selected ?? false),
        ),
      FilledButton(
        key: const ValueKey('experiment-begin'),
        onPressed: previous != null && !_confirmed
            ? null
            : () =>
                  _save(() => controller.begin(kind, now, previous: previous)),
        child: Text(l.expPlanStart),
      ),
      if (previous != null)
        TextButton(
          onPressed: () => _save(() => controller.begin(kind, now)),
          child: Text(l.expLogA),
        ),
    ];
  }

  List<Widget> _active(ExperimentRun run, MealGlucoseData data) {
    final l = context.l10n;
    final kind = run.kind;
    final step = run.step;
    if (step == ExperimentStep.review) return _result(run, data, past: false);
    final a = controller.entry(run.first);
    final b = controller.entry(run.second);
    final first = step == ExperimentStep.firstMeal;
    final status = run.status(controller, data.now);
    final activity =
        step == ExperimentStep.start || step == ExperimentStep.finish;
    final running = step == ExperimentStep.finish;
    return [
      _arms(kind, a: a, b: b),
      if (status == TrialStatus.changed) ...[
        Text(l.expChanged),
        if (a != null && controller.sufficient(a, data))
          FilledButton(
            onPressed: () =>
                _save(controller.retrySecond, cancelReminder: true),
            child: Text(l.expRetryB),
          ),
      ] else if (status == TrialStatus.nextDay) ...[
        Text(l.expNextDay, style: Theme.of(context).textTheme.titleMedium),
        Text(kind.help(l)),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.expPause),
        ),
      ] else if (status == TrialStatus.expired) ...[
        Text(l.expActivityLimit),
        FilledButton(
          onPressed: () =>
              _save(controller.retrySecond, cancelReminder: kind.afterMeal),
          child: Text(l.expRetryB),
        ),
      ] else if (activity) ...[
        _panel([
          Icon(kind.icon, size: 44, color: kind.color(context)),
          Text(
            kind.secondLabel(l),
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (running)
            ExperimentElapsed(start: run.started!, clock: () => now)
          else
            Text(kind.help(l)),
        ]),
        FilledButton.icon(
          key: const ValueKey('experiment-activity'),
          icon: Icon(running ? Icons.check_rounded : Icons.play_arrow_rounded),
          onPressed: () => _save(
            () => running ? controller.finish(now) : controller.start(now),
            toChart: !running,
            cancelReminder: !running && kind.afterMeal,
          ),
          label: Text(running ? l.expFinishActivity : l.expStartActivity),
        ),
        if (!running && kind.afterMeal)
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.expPause),
          ),
      ] else ...[
        Text(
          first ? kind.firstLabel(l) : kind.secondLabel(l),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(kind.help(l)),
        Text(l.expFirstHint),
        if (!first && kind.afterMeal && controller.supportsReminder)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _remind,
            title: Text(l.expReminder),
            subtitle: Text(l.experimentReminderBody),
            onChanged: (value) => setState(() => _remind = value),
          ),
        FilledButton.icon(
          key: const ValueKey('experiment-log'),
          onPressed: () => _log(run),
          icon: const Icon(Icons.restaurant_rounded),
          label: Text(run.next(l)),
        ),
      ],
      TextButton(onPressed: () => _remove(run), child: Text(l.expStop)),
    ];
  }

  List<Widget> _result(
    ExperimentRun run,
    MealGlucoseData data, {
    required bool past,
  }) {
    final l = context.l10n;
    final a = controller.entry(run.first);
    final b = controller.entry(run.second);
    final activity = controller.entry(run.activity);
    final status = run.status(controller, data.now);
    final intact = status != TrialStatus.changed;
    final first = intact ? data.observe(a!, journal.events) : null;
    final waiting = status == TrialStatus.waiting;
    final eligible =
        intact &&
        !waiting &&
        ExperimentResults.canCompare(
          data: data,
          journal: journal.events,
          pair: run.pair,
        );
    final breakfast = run.kind == ExperimentKind.breakfast;
    final secondLabel = intact && activity != null
        ? '${journalEventLabel(context, activity)} · ${experimentDuration(journalEventEnd(activity)!.difference(activity.timestamp))}'
        : breakfast && mealName(b).isNotEmpty
        ? mealName(b)
        : run.kind.secondLabel(l);
    return [
      if (!intact) ...[
        Text(l.expChanged),
        if (!past && a != null && controller.sufficient(a, data))
          FilledButton(
            onPressed: () =>
                _save(controller.retrySecond, cancelReminder: true),
            child: Text(l.expRetryB),
          ),
      ] else ...[
        if (!breakfast && mealName(a).isNotEmpty)
          Text(mealName(a), style: Theme.of(context).textTheme.titleLarge),
        ExperimentResults(
          data: data,
          journal: journal.events,
          pairs: controller.pairsFor(run),
          firstLabel: breakfast && mealName(a).isNotEmpty
              ? mealName(a)
              : run.kind.firstLabel(l),
          secondLabel: secondLabel,
        ),
        if (!past) ...[
          if (waiting) _arms(run.kind, a: a, b: b),
          FilledButton(
            key: const ValueKey('experiment-done'),
            onPressed: waiting
                ? () => Navigator.of(context).pop(true)
                : () => _save(controller.archive, next: _Page.library),
            child: Text(waiting ? l.expPause : l.done),
          ),
          if (!waiting)
            OutlinedButton(
              onPressed: () => _save(() => controller.archive(repeat: true)),
              child: Text(l.expRepeat),
            ),
          if (!waiting &&
              !eligible &&
              first != null &&
              !first.overlap &&
              first.response.isSufficient)
            TextButton(
              onPressed: () => _save(controller.retrySecond),
              child: Text(l.expRetryB),
            ),
        ],
        if (past && controller.current == null)
          FilledButton(
            onPressed: () => _save(() => controller.begin(run.kind, now)),
            child: Text(l.expRepeat),
          ),
      ],
      TextButton(
        onPressed: () => _remove(run),
        child: Text(past ? l.expForget : l.expStop),
      ),
    ];
  }
}
