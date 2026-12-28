import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../glance_theme.dart';
import '../health_chart_scope.dart';
import '../health_chart.dart';
import '../health_chart_presentation.dart';
import 'journal_controller.dart';
import 'journal_event.dart';
import 'journal_event_list.dart';
import 'meal_editor.dart';
import 'meal_glucose.dart';
import 'previous_meal_button.dart';
import 'sleep_summary.dart';

class JournalView extends StatelessWidget {
  const JournalView({
    super.key,
    required this.controller,
    this.eventColors = true,
    this.mealGlucose,
  });

  final JournalController controller;
  final bool eventColors;
  final MealGlucoseData? mealGlucose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.loadFailed) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.journalLoadError),
                TextButton(
                  onPressed: controller.load,
                  child: Text(l10n.tryAgain),
                ),
              ],
            ),
          );
        }
        if (!controller.ready) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        return JournalEventList(
          key: ObjectKey(controller),
          entries: controller.events,
          row: (event) => JournalEventRow(
            event: event,
            eventColors: eventColors,
            onTap: () => showJournalEvents(
              context,
              controller,
              [event],
              eventColors: eventColors,
              mealGlucose: mealGlucose,
            ),
          ),
        );
      },
    );
  }
}

class JournalEventRow extends StatelessWidget {
  const JournalEventRow({
    super.key,
    required this.event,
    required this.eventColors,
    required this.onTap,
    this.showDate = false,
  });

  final HealthEvent event;
  final bool eventColors;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final start = event.timestamp.toLocal();
    final end = journalEventEnd(event)?.toLocal();
    final localizations = MaterialLocalizations.of(context);
    String format(DateTime time, {bool date = false}) {
      final hour = TimeOfDay.fromDateTime(time).format(context);
      return date ? '${localizations.formatShortDate(time)} · $hour' : hour;
    }

    final tint = eventColors ? journalEventColor(context, event) : null;
    final time = [
      format(start, date: showDate),
      if (end != null) format(end, date: !DateUtils.isSameDay(start, end)),
    ].join(' – ');
    final record = event is HealthChartEvent ? event as HealthChartEvent : null;
    final meal =
        event.source == DataSource.manual &&
            JournalKind.of(event) == JournalKind.meal &&
            event.payload is MealPayload
        ? event.payload! as MealPayload
        : null;
    final name = meal?.description?.trim();
    final nutrition = meal == null ? '' : mealNutritionSummary(context, meal);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color:
              tint?.withValues(alpha: .14) ??
              Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(journalEventIcon(event), color: tint, size: 21),
      ),
      title: Text(
        name != null && name.isNotEmpty
            ? name
            : journalEventLabel(context, event),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          if (record != null && record.samples.isNotEmpty)
            record.preview(context),
          if (record?.sleepDuration case final duration?)
            activityDurationLabel(context, duration),
          if (record != null) record.sourceLabel(context),
          time,
          if (event.source == DataSource.manual && end != null)
            activityDurationLabel(context, end.difference(start)),
          if (nutrition.isNotEmpty) nutrition,
        ].join(' · '),
      ),
      trailing: meal != null && event.tags.contains(favoriteMealTag)
          ? Icon(Icons.star_rounded, semanticLabel: context.l10n.mealFavorite)
          : const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}

Future<T?> _sheet<T>(
  BuildContext context,
  WidgetBuilder builder,
) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: builder(context),
    ),
  ),
);

class _SheetHeader extends StatelessWidget {
  const _SheetHeader(this.title, {this.icon});

  final String title;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 12)],
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const CloseButton(),
      ],
    );
  }
}

/// The six event types as large touch targets. A [compact] picker uses a
/// single row when the labels fit, so it can sit below a chart.
class JournalKindPicker extends StatelessWidget {
  const JournalKindPicker({
    super.key,
    required this.onSelected,
    this.eventColors = true,
    this.compact = false,
    this.intervalHint,
  });

  final ValueChanged<JournalKind> onSelected;
  final bool eventColors;
  final bool compact;

  /// Read after types that have a start and an end.
  final String? intervalHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final style = compact
        ? theme.textTheme.labelMedium!
        : theme.textTheme.labelLarge!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        var columns = (width / (scaler.scale(14) * 6.3)).floor().clamp(1, 3);
        var gap = 10.0;
        if (compact) {
          final labels = TextPainter(
            text: TextSpan(
              text: [
                for (final kind in JournalKind.values) kind.label(context),
              ].join('\n'),
              style: style,
            ),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          final count = JournalKind.values.length;
          if (width / count >= labels.width.ceil() + 4) {
            columns = count;
            gap = 0;
          }
          labels.dispose();
        }
        return Wrap(
          spacing: gap,
          runSpacing: 10,
          children: [
            for (final kind in JournalKind.values)
              SizedBox(
                // Rounding down keeps the last column on its row.
                width:
                    ((width - gap * (columns - 1)) / columns * 100)
                        .floorToDouble() /
                    100,
                child: compact
                    ? _compact(context, kind, style)
                    : _tile(context, kind, style),
              ),
          ],
        );
      },
    );
  }

  Widget _icon(BuildContext context, JournalKind kind) =>
      Icon(kind.icon, color: eventColors ? kind.color(context) : null);

  Widget _label(BuildContext context, JournalKind kind, TextStyle style) =>
      Text(
        kind.label(context),
        semanticsLabel: intervalHint != null && kind.hasInterval
            ? '${kind.label(context)}. $intervalHint'
            : null,
        textAlign: TextAlign.center,
        style: style,
      );

  Widget _compact(BuildContext context, JournalKind kind, TextStyle style) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('journal-kind-${kind.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => onSelected(kind),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Ink(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      (eventColors ? kind.color(context) : null)?.withValues(
                        alpha: .12,
                      ) ??
                      colors.surfaceContainerHigh,
                ),
                child: _icon(context, kind),
              ),
              const SizedBox(height: 6),
              _label(context, kind, style),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, JournalKind kind, TextStyle style) =>
      Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onSelected(kind),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
            child: Column(
              children: [
                _icon(context, kind),
                const SizedBox(height: 8),
                _label(context, kind, style),
              ],
            ),
          ),
        ),
      );
}

Future<HealthEvent?> showJournalQuickAdd(
  BuildContext context,
  JournalController controller, {
  DateTime? timestamp,
  bool eventColors = true,
}) => _sheet<HealthEvent>(
  context,
  (_) => _QuickAdd(
    controller: controller,
    anchor: (timestamp ?? DateTime.now()).toLocal(),
    eventColors: eventColors,
  ),
);

/// Show the chosen time even for one-tap entries. Keep the editor in the
/// same sheet so selecting an activity doesn't dismiss and reopen the sheet.
class _QuickAdd extends StatefulWidget {
  const _QuickAdd({
    required this.controller,
    required this.anchor,
    required this.eventColors,
  });

  final JournalController controller;
  final DateTime anchor;
  final bool eventColors;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  late DateTime _anchor = widget.anchor;
  JournalKind? _kind;
  bool _saving = false;
  bool _invalid = false;
  bool _failed = false;

  Future<void> _select(JournalKind kind) async {
    if (_saving || _invalid || _kind != null) return;
    if (kind != JournalKind.coffee || _anchor.isAfter(DateTime.now())) {
      setState(() => _kind = kind);
      return;
    }
    setState(() => _saving = true);
    final event = kind.create(start: _anchor);
    final saved = await widget.controller.save(event);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (saved) {
      Navigator.pop(context, event);
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    if (kind != null) {
      return _Editor(
        controller: widget.controller,
        kind: kind,
        anchor: _anchor,
        eventColors: widget.eventColors,
      );
    }
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHeader(l.journalAddEvent),
        if (widget.controller.isSample)
          Text(l.journalSample, style: Theme.of(context).textTheme.bodySmall),
        _TimeRow(
          label: l.journalTime,
          name: 'journalQuick',
          value: _anchor,
          enabled: !_saving,
          onChanged: (value) => setState(() {
            _invalid = value == null;
            _anchor = value ?? _anchor;
            _failed = false;
          }),
        ),
        if (_invalid || _failed)
          Semantics(
            liveRegion: true,
            child: Text(
              _invalid ? l.journalInvalidTime : l.journalSaveError,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 12),
        AbsorbPointer(
          absorbing: _saving || _invalid,
          child: JournalKindPicker(
            eventColors: widget.eventColors,
            intervalHint: l.peakIntervalEndHint,
            onSelected: _select,
          ),
        ),
      ],
    );
  }
}

/// Review a new event before saving. [anchor] is the time of a point event
/// and the end of an interval.
Future<HealthEvent?> showJournalEditor(
  BuildContext context,
  JournalController controller,
  JournalKind kind, {
  required DateTime anchor,
  bool eventColors = true,
  String? Function(HealthEvent)? validate,
}) => _sheet<HealthEvent>(
  context,
  (_) => _Editor(
    controller: controller,
    kind: kind,
    anchor: anchor.toLocal(),
    validate: validate,
    eventColors: eventColors,
  ),
);

Future<HealthEvent?> showJournalMealEditor(
  BuildContext context,
  JournalController controller, {
  required DateTime anchor,
  bool eventColors = true,
  MealPayload? draft,
  Future<bool> Function(HealthEvent)? onSave,
  String? Function(HealthEvent)? validate,
}) => _sheet<HealthEvent>(
  context,
  (_) => _Editor(
    controller: controller,
    kind: JournalKind.meal,
    anchor: anchor.toLocal(),
    mealDraft: draft,
    onSave: onSave,
    validate: validate,
    eventColors: eventColors,
  ),
);

Future<void> showJournalEvents(
  BuildContext context,
  JournalController? controller,
  List<HealthEvent> events, {
  bool eventColors = true,
  MealGlucoseData? mealGlucose,
  void Function()? onLiveActivity,
}) async {
  if (events.isEmpty) return;
  final event = events.length == 1
      ? events.single
      : await _eventList(
          context,
          events,
          eventColors,
        );
  if (!context.mounted || event == null) return;
  if (event.id == 'experiment-live' && onLiveActivity != null) {
    onLiveActivity();
    return;
  }
  final kind = JournalKind.of(event);
  if (event is HealthChartEvent) {
    await _sheet<void>(context, (context) {
      final l = context.l10n;
      final theme = Theme.of(context);
      if (!_stillVisible(context, event)) {
        return _SheetHeader(l.healthChartEmpty);
      }
      final localizations = MaterialLocalizations.of(context);
      String stamp(DateTime instant) {
        final local = instant.toLocal();
        return '${localizations.formatMediumDate(local)} · '
            '${TimeOfDay.fromDateTime(local).format(context)}';
      }

      final end = journalEventEnd(event);
      final explanation = event.explanation(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetHeader(
            '${event.label(context)} · ${event.sourceLabel(context)}',
            icon: Icon(
              event.kind.icon,
              color: eventColors ? event.kind.color(context) : null,
            ),
          ),
          const SizedBox(height: 12),
          if (event.sleepDuration != null)
            SleepSummary(event: event, eventColors: eventColors)
          else ...[
            Text(
              '${end == null ? l.journalTime : l.journalStart} · ${stamp(event.timestamp)}',
            ),
            if (end != null) Text('${l.journalEnd} · ${stamp(end)}'),
          ],
          const SizedBox(height: 12),
          for (final sample in event.samples)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(event.metricLabel(context, sample)),
                    Text(
                      event.amount(context, sample),
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          if (explanation != null) Text(explanation),
          const SizedBox(height: 8),
          Text(
            event.source == DataSource.healthConnect
                ? l.healthConnectReadOnly
                : l.healthChartReadOnly,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    });
    return;
  }
  if (controller == null || kind == null || event.source != DataSource.manual) {
    return;
  }
  final details = mealGlucose?.detailsFor(event, controller.events);
  await _sheet<HealthEvent>(
    context,
    (_) => _Editor(
      controller: controller,
      kind: kind,
      anchor: event.timestamp.toLocal(),
      existing: event,
      mealDetails: details,
      eventColors: eventColors,
    ),
  );
}

// Keep the list lazy even when many metrics share a time on the chart.
Future<HealthEvent?> _eventList(
  BuildContext context,
  List<HealthEvent> events,
  bool eventColors,
) => showModalBottomSheet<HealthEvent>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) {
    final visible = events.where((e) => _stillVisible(context, e)).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SheetHeader(
              visible.isEmpty
                  ? context.l10n.healthChartEmpty
                  : context.l10n.journalEvents,
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: visible.length,
                itemBuilder: (context, index) => JournalEventRow(
                  event: visible[index],
                  showDate: true,
                  eventColors: eventColors,
                  onTap: () => Navigator.pop(context, visible[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  },
);

// A permission change, correction or deletion can invalidate an open sheet.
bool _stillVisible(BuildContext context, HealthEvent event) {
  if (!isHealthChartEvent(event)) return true;
  return HealthChartScope.maybeOf(context)?.eventById(event.id) != null;
}

class _Editor extends StatefulWidget {
  const _Editor({
    required this.controller,
    required this.kind,
    required this.anchor,
    required this.eventColors,
    this.existing,
    this.mealDetails,
    this.mealDraft,
    this.onSave,
    this.validate,
  });

  final JournalController controller;
  final JournalKind kind;
  final DateTime anchor;
  final HealthEvent? existing;
  final Widget? mealDetails;
  final MealPayload? mealDraft;
  final Future<bool> Function(HealthEvent)? onSave;
  final String? Function(HealthEvent)? validate;
  final bool eventColors;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  MealDraft? _meal;
  late DateTime _start;
  DateTime? _end;
  late String _text;
  bool _saving = false;
  bool _invalidStart = false;
  bool _invalidEnd = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final payload = existing?.payload;
    _text = payload is NotePayload ? payload.text : '';
    _start = widget.anchor;
    if (widget.kind.hasInterval) {
      if (existing != null) {
        _end = journalEventEnd(existing)?.toLocal() ?? _start;
      } else {
        _end = widget.anchor;
        _start = widget.anchor.subtract(
          widget.kind == JournalKind.sleep
              ? const Duration(hours: 8)
              : const Duration(minutes: 30),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.kind != JournalKind.meal || _meal != null) return;
    final payload = widget.existing?.payload;
    _meal = MealDraft(
      context.appLanguage,
      payload is MealPayload ? payload : widget.mealDraft,
      favorite: widget.existing?.tags.contains(favoriteMealTag) ?? false,
    );
  }

  @override
  void dispose() {
    _meal?.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.journalDeleteQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.journalDelete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _saving = true);
    final success = await widget.controller.delete(widget.existing!);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _showReminderError();
    if (success) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _error = l10n.journalDeleteError;
      });
    }
  }

  Future<void> _save() async {
    final existing = widget.existing;
    final meal = _meal;
    if (_saving || meal?.valid == false) return;
    final HealthEvent event;
    if (meal != null) {
      final original = existing ?? JournalKind.meal.create(start: _start);
      final payload = meal.payload;
      event = original.copyWith(
        timestamp: _start.toUtc(),
        payload: payload,
        clearPayload: payload == null,
        tags: [
          ...original.tags.where((tag) => tag != favoriteMealTag),
          if (meal.favorite && payload != null) favoriteMealTag,
        ],
      );
    } else if (existing != null && widget.kind == JournalKind.exercise) {
      final original = existing.payload;
      final activity = original is ExercisePayload ? original : null;
      event = existing.copyWith(
        timestamp: _start.toUtc(),
        payload: ExercisePayload(
          activity: activity?.activity,
          duration: _end!.difference(_start),
          intensity: activity?.intensity,
          energyKcal: activity?.energyKcal,
        ),
      );
    } else {
      event = widget.kind.create(
        start: _start,
        end: _end,
        id: existing?.id,
        text: _text,
      );
    }
    final error = widget.validate?.call(event);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _saving = true);
    final saved = await (widget.onSave ?? widget.controller.save)(event);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _showReminderError();
    if (saved) {
      Navigator.pop(context, event);
    } else {
      setState(() {
        _saving = false;
        _error = context.l10n.journalSaveError;
      });
    }
  }

  void _showReminderError() {
    if (!widget.controller.reminderCancelFailed) return;
    widget.controller.reminderCancelFailed = false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.expReminderCancelFailed)),
    );
  }

  void _setTime(DateTime? value, {required bool start}) {
    setState(() {
      _error = null;
      if (start) {
        _invalidStart = value == null;
        _start = value ?? _start;
      } else {
        _invalidEnd = value == null;
        _end = value ?? _end;
      }
    });
  }

  Widget _presets(DateTime end) {
    final l = context.l10n;
    final minutes = widget.kind == JournalKind.sleep
        ? const [30, 360, 420, 480, 540]
        : const [15, 30, 45, 60];
    final elapsed = _invalidStart || _invalidEnd || !end.isAfter(_start)
        ? Duration.zero
        : end.difference(_start);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                l.journalDuration,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (elapsed > Duration.zero)
                Semantics(
                  liveRegion: true,
                  child: Text(activityDurationLabel(context, elapsed)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AbsorbPointer(
            absorbing: _saving || _invalidEnd,
            child: GlanceSegments<Duration>(
              key: const ValueKey('journalDuration'),
              values: {
                for (final n in minutes)
                  Duration(minutes: n): n % 60 == 0
                      ? l.timeframeHoursShort(n ~/ 60)
                      : l.timeframeMinutesShort(n),
              },
              selected: elapsed,
              describe: (duration) => activityDurationLabel(context, duration),
              overflowLabel: l.journalDuration,
              // The chart cursor or quick-add time is always the end.
              onChanged: (duration) {
                if (!_saving && !_invalidEnd) {
                  _setTime(end.subtract(duration), start: true);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kind = widget.kind;
    final end = _end;
    final validation = _invalidStart || _invalidEnd
        ? l10n.journalInvalidTime
        : end != null && !end.isAfter(_start)
        ? l10n.journalInvalidRange
        : (end ?? _start).isAfter(DateTime.now())
        ? l10n.journalFuture
        : null;
    final canSave =
        !_saving &&
        validation == null &&
        (_meal?.valid ?? true) &&
        (!kind.hasText || _text.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHeader(
          widget.existing == null
              ? kind.label(context)
              : journalEventLabel(context, widget.existing!),
          icon: Icon(
            widget.existing == null
                ? kind.icon
                : journalEventIcon(widget.existing!),
            color: widget.eventColors ? kind.color(context) : null,
          ),
        ),
        if (widget.controller.isSample)
          Text(
            l10n.journalSample,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (kind.hasText)
          TextFormField(
            autofocus: widget.existing == null,
            initialValue: _text,
            minLines: 1,
            maxLines: 4,
            maxLength: 500,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: kind == JournalKind.mood
                  ? l10n.journalMoodPrompt
                  : l10n.journalNotePrompt,
            ),
            onChanged: (text) => setState(() => _text = text),
          ),
        _TimeRow(
          label: end == null ? l10n.journalTime : l10n.journalStart,
          name: 'journalStart',
          value: _start,
          enabled: !_saving,
          onChanged: (value) => _setTime(value, start: true),
        ),
        if (end != null) ...[
          _TimeRow(
            label: l10n.journalEnd,
            name: 'journalEnd',
            value: end,
            enabled: !_saving,
            onChanged: (value) => _setTime(value, start: false),
          ),
          _presets(end),
        ],
        if (_start.isAtSameMomentAs(widget.anchor) && !_invalidStart)
          ?widget.mealDetails,
        if (_meal case final meal?) ...[
          const SizedBox(height: 12),
          AbsorbPointer(
            absorbing: _saving,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.existing == null)
                  PreviousMealButton(
                    controller: widget.controller,
                    onSelected: (payload) => setState(() {
                      meal.replace(payload);
                      _error = null;
                    }),
                  ),
                MealEditorFields(
                  draft: meal,
                  onChanged: () => setState(() => _error = null),
                ),
              ],
            ),
          ),
        ],
        if (validation != null || _error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              validation ?? _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: canSave ? _save : null,
          child: Text(l10n.save),
        ),
        if (widget.existing != null)
          TextButton(
            onPressed: _saving ? null : _delete,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.journalDelete),
          ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.name,
    required this.value,
    required this.onChanged,
    required this.enabled,
  });

  final String label;
  final String name;
  final DateTime value;
  final ValueChanged<DateTime?> onChanged;
  final bool enabled;

  Future<void> _pick(BuildContext context, {required bool date}) async {
    var day = value;
    var time = TimeOfDay.fromDateTime(value);
    if (date) {
      final now = DateTime.now();
      final selected = await showDatePicker(
        context: context,
        initialDate: value,
        firstDate: DateTime(value.year < 1900 ? value.year : 1900),
        lastDate: value.isAfter(now) ? value : now,
      );
      if (selected == null) return;
      day = selected;
    } else {
      final selected = await showTimePicker(
        context: context,
        initialTime: time,
      );
      if (selected == null) return;
      time = selected;
    }
    if (!context.mounted) return;
    final selected = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    // A local clock can skip an hour during a daylight-saving transition.
    if (!DateUtils.isSameDay(selected, day) ||
        TimeOfDay.fromDateTime(selected) != time) {
      onChanged(null);
      return;
    }
    onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateUtils.isSameDay(value, DateTime.now())
        ? context.l10n.journalToday
        : MaterialLocalizations.of(context).formatShortDate(value);
    final time = TimeOfDay.fromDateTime(value).format(context);
    final style = TextButton.styleFrom(
      backgroundColor: theme.colorScheme.surfaceContainerHigh,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(label, style: theme.textTheme.titleSmall),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              TextButton(
                key: ValueKey('${name}Date'),
                style: style,
                onPressed: enabled ? () => _pick(context, date: true) : null,
                child: Text(date, semanticsLabel: '$label, $date'),
              ),
              TextButton(
                key: ValueKey('${name}Time'),
                style: style,
                onPressed: enabled ? () => _pick(context, date: false) : null,
                child: Text(time, semanticsLabel: '$label, $time'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
