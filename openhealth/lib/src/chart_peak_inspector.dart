import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:cgm_signal/cgm_signal.dart' show SignalCleanup;
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'chart_peaks.dart';
import 'dashboard_chart.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'fasting/fasting.dart';
import 'journal/journal.dart';

/// A rise that has an answer shows its entries. Without one, the chart is the
/// time picker: move its marker to a moment, then choose what happened. The
/// chart widens to keep the marker in view. The peak keeps its sample time.
class ChartPeakInspector extends StatefulWidget {
  const ChartPeakInspector({
    required this.peaks,
    required this.index,
    required this.readings,
    required this.preferences,
    required this.design,
    required this.now,
    required this.sync,
    required this.events,
    required this.onEventTap,
    required this.onSelect,
    required this.eventAt,
    required this.onEventAtChanged,
    required this.onAdd,
    this.answers = const [],
    this.onNoFood,
    this.feedback,
    this.messages,
    super.key,
  });

  final List<ChartPeak> peaks;
  final int index;
  final List<CgmReading> readings;
  final DisplayPreferences preferences;
  final DesignPreferences design;
  final DateTime now;
  final CgmHistorySyncState? sync;
  final List<HealthEvent> events;
  final ValueChanged<List<HealthEvent>> onEventTap;
  final ValueChanged<ChartPeak?> onSelect;

  /// Time for the next event, never later than the selected peak.
  final DateTime eventAt;
  final ValueChanged<DateTime> onEventAtChanged;
  final ValueChanged<JournalKind> onAdd;

  /// Entries that already answer this rise, newest first.
  final List<HealthEvent> answers;

  /// Offered only while the rise has no answer.
  final VoidCallback? onNoFood;
  final Widget? feedback;
  final Widget? messages;

  @override
  State<ChartPeakInspector> createState() => _ChartPeakInspectorState();
}

class _ChartPeakInspectorState extends State<ChartPeakInspector> {
  static const List<int> _hours = DesignPreferences.windows;
  int _zoom = 0;
  bool _addMore = false;
  bool _showAllKinds = false;
  final GlobalKey _lastChoice = GlobalKey();

  bool get _adding => _addMore || widget.answers.isEmpty;

  /// A pinch can widen the chart further, but never hides the marker.
  int get _shown {
    if (_held case final held?) return held;
    if (!_adding) return _zoom;
    final lead = widget.peaks[widget.index].highest.reading.recordedAt!
        .difference(widget.eventAt);
    final fits = _hours.indexWhere(
      (hours) => lead.inMinutes <= hours * 30 - hours * 2,
    );
    final least = fits < 0 ? _hours.length - 1 : fits;
    return least > _zoom ? least : _zoom;
  }

  @override
  void didUpdateWidget(ChartPeakInspector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.peaks[oldWidget.index];
    final current = widget.peaks[widget.index];
    if (old.highest.position != current.highest.position &&
        old.before.position != current.before.position) {
      _addMore = false;
      _showAllKinds = false;
      _zoom = 0;
    }
  }

  void _toggleKinds() {
    setState(() => _showAllKinds = !_showAllKinds);
    if (!_showAllKinds) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final last = _lastChoice.currentContext;
      if (last == null) return;
      unawaited(
        Scrollable.ensureVisible(
          last,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: MediaQuery.disableAnimationsOf(last)
              ? Duration.zero
              : const Duration(milliseconds: 180),
        ),
      );
    });
  }

  final _touches = <int, Offset>{};
  double _pinchSpan = 0;

  /// The chart keeps its scale under a finger and widens on release.
  int? _held;
  int _startZoom = 0;

  void _setZoom(int index) {
    final zoom = index.clamp(0, _hours.length - 1);
    if (zoom == _zoom && _held == null) return;
    setState(() {
      _zoom = zoom;
      _held = null;
    });
  }

  // Raw pointers leave one-finger drags to the marker and the page. A gesture
  // recognizer would compete with both for the first finger of a pinch.
  void _pinch(double scale) {
    if (scale > 1.25) _setZoom(_startZoom - 1);
    if (scale < .8) _setZoom(_startZoom + 1);
  }

  double get _span =>
      (_touches.values.first - _touches.values.elementAt(1)).distance;

  void _touch(PointerDownEvent event) {
    if (_touches.isEmpty) _held = _shown;
    _touches[event.pointer] = event.position;
    if (_touches.length != 2) return;
    _startZoom = _shown;
    _pinchSpan = _span;
  }

  void _moveTouch(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    if (_touches.length == 2 && _pinchSpan > 0) _pinch(_span / _pinchSpan);
  }

  void _release(PointerEvent event) {
    _touches.remove(event.pointer);
    if (_touches.isEmpty && _held != null) setState(() => _held = null);
  }

  String _duration(Duration value) {
    final l = context.l10n;
    return [
      if (value.inDays > 0) l.timeframeDaysShort(value.inDays),
      if (value.inHours % 24 > 0) l.timeframeHoursShort(value.inHours % 24),
      if (value.inMinutes % 60 > 0 || value.inHours == 0)
        l.timeframeMinutesShort(value.inMinutes % 60),
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    // Reserve space for the event row, time axis and movable marker
    // without squeezing the trace away when text is enlarged.
    final scaler = MediaQuery.textScalerOf(context);
    final tickHeight =
        scaler.scale(theme.textTheme.labelMedium!.fontSize!) * 1.5;
    final chartHeight = math.max(
      176 + tickHeight * 2.5,
      math.min<double>(MediaQuery.sizeOf(context).height * .30, 400),
    );
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final peak = widget.peaks[widget.index];
    final at = peak.highest.reading.recordedAt!.toLocal();
    final before = peak.before.reading.recordedAt!.toLocal();
    final design = widget.design;
    final prefs = widget.preferences;
    final unit = prefs.unit.label;
    String stamp(DateTime local) => [
      if (!DateUtils.isSameDay(at, local))
        MaterialLocalizations.of(context).formatShortDate(local),
      TimeOfDay.fromDateTime(local).format(context),
    ].join(' · ');
    String format(double value) => context.localizeDecimal(
      prefs.formatDisplayValue(value),
    );
    final delta = peak.highest.value - peak.before.value;
    final rounded = prefs.formatDisplayValue(delta);
    final gain = double.parse(rounded) == 0
        ? '<${format(prefs.unit == GlucoseUnit.mgdl ? 1 : 0.1)}'
        : '+${context.localizeDecimal(rounded)}';
    final eventAt = widget.eventAt.toLocal();
    final lead = at.difference(eventAt);
    final multiple = widget.peaks.length > 1;
    final change = l.peakChange(
      '$gain $unit',
      '${format(peak.before.value)} $unit',
      stamp(before),
    );
    final time = DateUtils.isSameDay(at, widget.now.toLocal())
        ? TimeOfDay.fromDateTime(at).format(context)
        : [
            MaterialLocalizations.of(context).formatShortDate(at),
            stamp(at),
          ].join(' · ');

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (multiple)
                        IconButton(
                          tooltip: l.peakPrevious,
                          onPressed: widget.index == 0
                              ? null
                              : () => widget.onSelect(
                                  widget.peaks[widget.index - 1],
                                ),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                      Flexible(
                        child: Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            multiple
                                ? l.peakPosition(
                                    widget.index + 1,
                                    widget.peaks.length,
                                  )
                                : l.peakTitle,
                            textAlign: multiple
                                ? TextAlign.center
                                : TextAlign.start,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                      if (multiple)
                        IconButton(
                          tooltip: l.peakNext,
                          onPressed: widget.index + 1 == widget.peaks.length
                              ? null
                              : () => widget.onSelect(
                                  widget.peaks[widget.index + 1],
                                ),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: const ValueKey('peak-close'),
                        tooltip: l.glanceReturn,
                        onPressed: () => widget.onSelect(null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 14,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: format(peak.highest.value),
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.2,
                          ),
                        ),
                        TextSpan(
                          text: ' $unit',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      time,
                      semanticsLabel:
                          '${MaterialLocalizations.of(context).formatShortDate(at)} · ${stamp(at)}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              Text(
                l.peakRise(gain, _duration(at.difference(before))),
                semanticsLabel: widget.onNoFood == null
                    ? change
                    : '${l.peakUnlabeledRise}. $change',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (prefs.adjusted || widget.sync != null)
                Text(
                  [
                    if (prefs.adjusted) l.glanceAdjusted,
                    if (widget.sync != null) l.glanceSyncing,
                  ].join(' · '),
                  style: muted,
                ),
              ?widget.feedback,
              const SizedBox(height: 8),
              SizedBox(
                height: chartHeight,
                child: Listener(
                  onPointerDown: _touch,
                  onPointerMove: _moveTouch,
                  onPointerUp: _release,
                  onPointerCancel: _release,
                  onPointerPanZoomStart: (_) => _startZoom = _shown,
                  onPointerPanZoomUpdate: (event) => _pinch(event.scale),
                  child: CgmDashboardChart(
                    compact: true,
                    focusAt: at,
                    markerAt: _adding ? widget.eventAt : null,
                    onMarkerMoved: (time) {
                      if (_touches.length < 2) widget.onEventAtChanged(time);
                    },
                    now: widget.now,
                    initialHours: _hours[_shown],
                    readings: widget.readings,
                    // Show the readings behind the peak, not a cleaned line.
                    preferences: prefs.copyWith(
                      chartStyle: ChartStyle.line,
                      signalCleanup: SignalCleanup.off,
                    ),
                    historySync: widget.sync ?? const CgmHistorySyncState(),
                    events: widget.events,
                    onEventTap: widget.onEventTap,
                    showEvents: design.showEvents,
                    eventColors: design.eventColors,
                    showRangeBand: design.showRangeBand,
                    showRangeColors: design.showRangeColors,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (!_adding) ...[
                for (final event in widget.answers)
                  JournalEventRow(
                    event: event,
                    eventColors: design.eventColors,
                    onTap: () => widget.onEventTap([event]),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('peak-add-more'),
                    onPressed: () => setState(() => _addMore = true),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: Text(l.journalAddEvent),
                  ),
                ),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      key: const ValueKey('peak-earlier'),
                      tooltip: l.peakEarlier,
                      onPressed: widget.eventAt.isAfter(answersFrom(peak))
                          ? () => widget.onEventAtChanged(
                              widget.eventAt.subtract(
                                const Duration(minutes: 5),
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        // The marker already shows the clock time.
                        child: Text(
                          [
                            if (!DateUtils.isSameDay(at, eventAt))
                              MaterialLocalizations.of(
                                context,
                              ).formatShortDate(eventAt),
                            if (lead == Duration.zero)
                              l.peakAtSelection
                            else
                              l.peakTimeBefore(_duration(lead)),
                          ].join(' · '),
                          key: const ValueKey('peak-event-time'),
                          semanticsLabel: l.peakEventAt(stamp(eventAt)),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      key: const ValueKey('peak-later'),
                      tooltip: l.peakLater,
                      onPressed: lead <= Duration.zero
                          ? null
                          : () => widget.onEventAtChanged(
                              lead < const Duration(minutes: 5)
                                  ? at
                                  : widget.eventAt.add(
                                      const Duration(minutes: 5),
                                    ),
                            ),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (widget.onNoFood case final onNoFood?)
                  _riseChoices(onNoFood)
                else
                  JournalKindPicker(
                    compact: true,
                    eventColors: design.eventColors,
                    intervalHint: l.peakIntervalEndHint,
                    onSelected: widget.onAdd,
                  ),
              ],
              ?widget.messages,
            ],
          ),
        ),
      ),
    );
  }

  /// Give the two meal answers equal weight. Keep the common activity
  /// visible too. Secondary choices expand in place without losing the time.
  Widget _riseChoices(VoidCallback onNoFood) {
    final l = context.l10n;
    final colors = Theme.of(context).colorScheme;
    Widget choice(
      Key key,
      IconData icon,
      String label,
      VoidCallback action, {
      Color? tint,
      bool interval = false,
    }) => FilledButton.tonalIcon(
      key: key,
      onPressed: action,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        backgroundColor:
            tint?.withValues(alpha: .12) ?? colors.surfaceContainer,
        foregroundColor: colors.onSurface,
      ),
      icon: Icon(icon, color: tint ?? colors.onSurfaceVariant, size: 20),
      label: Text(
        label,
        textAlign: TextAlign.center,
        semanticsLabel: interval ? '$label. ${l.peakIntervalEndHint}' : null,
      ),
    );
    Widget kind(JournalKind type) => choice(
      ValueKey('journal-kind-${type.name}'),
      type.icon,
      type.label(context),
      () => widget.onAdd(type),
      tint: widget.design.eventColors ? type.color(context) : null,
      interval: type.hasInterval,
    );
    final items = [
      kind(JournalKind.meal),
      choice(
        const ValueKey('peak-no-food'),
        Icons.no_meals_outlined,
        l.peakNotFood,
        onNoFood,
      ),
      kind(JournalKind.exercise),
      Semantics(
        expanded: _showAllKinds,
        child: choice(
          const ValueKey('peak-more'),
          _showAllKinds ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          _showAllKinds ? l.peakLess : l.peakMore,
          _toggleKinds,
        ),
      ),
      if (_showAllKinds) ...[
        kind(JournalKind.coffee),
        kind(JournalKind.sleep),
        kind(JournalKind.mood),
        KeyedSubtree(key: _lastChoice, child: kind(JournalKind.note)),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= MediaQuery.textScalerOf(context).scale(14) * 20
            ? (width >= 640 ? 4 : 2)
            : 1;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in items)
              SizedBox(
                width: (width - 8 * (columns - 1)) / columns,
                child: item,
              ),
          ],
        );
      },
    );
  }
}
