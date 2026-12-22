import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import '../app_localizations_extension.dart';
import '../health_chart_scope.dart';
import '../health_chart.dart';
import '../health_chart_presentation.dart';
import 'journal_controller.dart';
import 'journal_event.dart';
import 'journal_event_list.dart';
import 'meal_editor.dart';
import 'meal_glucose.dart';
import 'previous_meal_button.dart';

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
          if (record != null) record.sourceLabel(context),
          time,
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

Future<HealthEvent?> showJournalQuickAdd(
  BuildContext context,
  JournalController controller, {
  DateTime? timestamp,
  DateTime? peakTime,
  bool eventColors = true,
}) async {
  var minutesBefore = 30;
  DateTime eventTime(DateTime peak) =>
      peak.toUtc().subtract(Duration(minutes: minutesBefore)).toLocal();

  final kind = await _sheet<JournalKind>(context, (context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (peakTime == null) ...[
          _SheetHeader(context.l10n.journalAddEvent),
          if (controller.isSample)
            Text(context.l10n.journalSample, style: theme.textTheme.bodySmall),
        ] else
          StatefulBuilder(
            builder: (context, setOffset) {
              final l = context.l10n;
              final at = eventTime(peakTime);
              final locale = MaterialLocalizations.of(context);
              final date = locale.formatShortDate(at);
              final time = TimeOfDay.fromDateTime(at).format(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 21),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            DateUtils.isSameDay(at, peakTime.toLocal())
                                ? time
                                : '$date · $time',
                            semanticsLabel: l.peakEventAt('$date · $time'),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                      if (controller.isSample)
                        Flexible(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(
                              l.sampleBadge,
                              semanticsLabel: l.journalSample,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      const CloseButton(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final minutes in const [0, 15, 30, 60])
                        ChoiceChip(
                          label: Text(
                            minutes == 0
                                ? l.peakAtSelection
                                : '−${l.timeframeMinutesShort(minutes)}',
                            semanticsLabel: minutes == 0
                                ? l.peakAtSelection
                                : l.peakMinutesBefore(minutes),
                          ),
                          showCheckmark: false,
                          selectedColor: theme.colorScheme.primary,
                          labelStyle: theme.textTheme.labelLarge?.copyWith(
                            color: minutesBefore == minutes
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                          ),
                          selected: minutesBefore == minutes,
                          onSelected: (_) =>
                              setOffset(() => minutesBefore = minutes),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final textSize = MediaQuery.textScalerOf(context).scale(14);
            final columns = (constraints.maxWidth / (textSize * 6.3))
                .floor()
                .clamp(1, 3);
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final kind in JournalKind.values)
                  SizedBox(
                    width:
                        (constraints.maxWidth - 10 * (columns - 1)) / columns,
                    child: Material(
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.pop(context, kind),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 4,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                kind.icon,
                                color: eventColors ? kind.color(context) : null,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                kind.label(context),
                                semanticsLabel:
                                    peakTime != null && kind.hasInterval
                                    ? '${kind.label(context)}. ${context.l10n.peakIntervalEndHint}'
                                    : null,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelLarge,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  });
  if (!context.mounted || kind == null) return null;
  final anchor = peakTime == null
      ? (timestamp ?? DateTime.now()).toLocal()
      : eventTime(peakTime);
  if (kind == JournalKind.meal) {
    return showJournalMealEditor(
      context,
      controller,
      anchor: anchor,
      eventColors: eventColors,
    );
  }
  if (peakTime != null ||
      kind.hasInterval ||
      kind.hasText ||
      anchor.isAfter(DateTime.now())) {
    return _sheet<HealthEvent>(
      context,
      (_) => _Editor(
        controller: controller,
        kind: kind,
        anchor: anchor,
        eventColors: eventColors,
      ),
    );
  }
  final event = kind.create(start: anchor);
  if (await controller.save(event)) return event;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.journalSaveError)),
    );
  }
  return null;
}

Future<HealthEvent?> showJournalMealEditor(
  BuildContext context,
  JournalController controller, {
  required DateTime anchor,
  bool eventColors = true,
  MealPayload? draft,
}) => _sheet<HealthEvent>(
  context,
  (_) => _Editor(
    controller: controller,
    kind: JournalKind.meal,
    anchor: anchor.toLocal(),
    mealDraft: draft,
    eventColors: eventColors,
  ),
);

Future<void> showJournalEvents(
  BuildContext context,
  JournalController? controller,
  List<HealthEvent> events, {
  bool eventColors = true,
  MealGlucoseData? mealGlucose,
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
          Text(
            '${end == null ? l.journalTime : l.journalStart} · ${stamp(event.timestamp)}',
          ),
          if (end != null) Text('${l.journalEnd} · ${stamp(end)}'),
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
  });

  final JournalController controller;
  final JournalKind kind;
  final DateTime anchor;
  final HealthEvent? existing;
  final Widget? mealDetails;
  final MealPayload? mealDraft;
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
    if (!mounted) return;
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
    } else {
      event = widget.kind.create(
        start: _start,
        end: _end,
        id: existing?.id,
        text: _text,
      );
    }
    setState(() => _saving = true);
    final saved = await widget.controller.save(event);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, event);
    } else {
      setState(() {
        _saving = false;
        _error = context.l10n.journalSaveError;
      });
    }
  }

  Future<void> _pick(
    DateTime value, {
    required bool date,
    required bool start,
  }) async {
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
    if (!mounted) return;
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
      setState(() {
        if (start) {
          _invalidStart = true;
        } else {
          _invalidEnd = true;
        }
      });
      return;
    }
    setState(() {
      _error = null;
      if (start) {
        _invalidStart = false;
        _start = selected;
      } else {
        _invalidEnd = false;
        _end = selected;
      }
    });
  }

  Widget _timeRow(String label, DateTime value, {required bool start}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          TextButton(
            key: ValueKey(start ? 'journalStartDate' : 'journalEndDate'),
            onPressed: () => _pick(value, date: true, start: start),
            child: Text(
              MaterialLocalizations.of(context).formatShortDate(value),
            ),
          ),
          TextButton(
            key: ValueKey(start ? 'journalStartTime' : 'journalEndTime'),
            onPressed: () => _pick(value, date: false, start: start),
            child: Text(TimeOfDay.fromDateTime(value).format(context)),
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
          kind.label(context),
          icon: Icon(
            kind.icon,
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
        _timeRow(
          end == null ? l10n.journalTime : l10n.journalStart,
          _start,
          start: true,
        ),
        if (end != null) _timeRow(l10n.journalEnd, end, start: false),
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
          Text(
            validation ?? _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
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
