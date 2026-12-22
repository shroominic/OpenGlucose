import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'chart_peaks.dart';
import 'dashboard_chart.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'health_chart_presentation.dart';
import 'health_chart_reader.dart';
import 'journal/journal.dart';

/// A historical view of the selected session. Only the chart window changes
/// when zooming. The peak and the event editor keep the actual sample time.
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
    required this.onAdd,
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
  final VoidCallback onAdd;
  final Widget? feedback;
  final Widget? messages;

  @override
  State<ChartPeakInspector> createState() => _ChartPeakInspectorState();
}

class _ChartPeakInspectorState extends State<ChartPeakInspector> {
  static const _hours = [1, 3, 6, 12];
  int _zoom = 1;
  int _startZoom = 1;
  bool _showDetails = false;

  void _setZoom(int index) {
    if (index < 0 || index >= _hours.length || index == _zoom) return;
    setState(() => _zoom = index);
  }

  List<HealthEvent> _nearbyEvents(DateTime at) {
    final start = at.subtract(const Duration(hours: 2));
    return widget.events.where((event) {
      // An hourly aggregate cannot be attributed to a particular instant.
      if (event is HealthChartEvent && event.kind.isHourly) return false;
      if (event.timestamp.isAfter(at)) return false;
      final end = journalEventEnd(event) ?? event.timestamp;
      return !end.isBefore(start);
    }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final peak = widget.peaks[widget.index];
    final at = peak.highest.reading.recordedAt!.toLocal();
    final before = peak.before.reading.recordedAt!.toLocal();
    final elapsed = widget.now.difference(at);
    final design = widget.design;
    final prefs = widget.preferences;
    final unit = prefs.unit.label;
    final nearby = design.showEvents
        ? _nearbyEvents(at)
        : const <HealthEvent>[];
    final age = [
      if (elapsed.inDays > 0) l.timeframeDaysShort(elapsed.inDays),
      if (elapsed.inHours % 24 > 0) l.timeframeHoursShort(elapsed.inHours % 24),
      if (elapsed.inMinutes % 60 > 0 || elapsed.inHours == 0)
        l.timeframeMinutesShort(elapsed.inMinutes % 60),
    ].join(' ');
    String stamp(DateTime local) => [
      if (local == at || !DateUtils.isSameDay(at, local))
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
    final limit = context.localizeDecimal(prefs.targetHighLabel);
    final multiple = widget.peaks.length > 1;
    final change = l.peakChange(
      '$gain $unit',
      '${format(peak.before.value)} $unit',
      stamp(before),
    );
    final time = DateUtils.isSameDay(at, widget.now.toLocal())
        ? TimeOfDay.fromDateTime(at).format(context)
        : stamp(at);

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
                        key: const ValueKey('peak-details'),
                        tooltip: l.trendsDetails,
                        isSelected: _showDetails,
                        onPressed: () =>
                            setState(() => _showDetails = !_showDetails),
                        icon: const Icon(Icons.info_outline_rounded),
                        selectedIcon: const Icon(Icons.info_rounded),
                      ),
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
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: format(peak.highest.value),
                          children: [
                            TextSpan(
                              text: ' $unit',
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.7,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            gain,
                            semanticsLabel: _showDetails
                                ? '$gain $unit'
                                : change,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    time,
                    semanticsLabel: stamp(at),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              if (prefs.adjusted || widget.sync != null)
                Text(
                  [
                    if (prefs.adjusted) l.glanceAdjusted,
                    if (widget.sync != null) l.glanceSyncing,
                  ].join(' · '),
                  style: muted,
                ),
              if (_showDetails) ...[
                const SizedBox(height: 8),
                Text(change),
                Text(l.peakSince(age), style: muted),
                const SizedBox(height: 8),
                Text(
                  '${l.peakDefinition('$limit $unit')} ${l.mealGlucoseCaveat}',
                  style: muted,
                ),
              ],
              ?widget.feedback,
              const SizedBox(height: 16),
              SizedBox(
                height: (MediaQuery.sizeOf(context).height * .43).clamp(
                  220.0,
                  460.0,
                ),
                child: GestureDetector(
                  onScaleStart: (_) => _startZoom = _zoom,
                  onScaleUpdate: (details) {
                    if (details.pointerCount < 2) return;
                    if (details.scale > 1.25) _setZoom(_startZoom - 1);
                    if (details.scale < .8) _setZoom(_startZoom + 1);
                  },
                  child: CgmDashboardChart(
                    compact: true,
                    focusAt: at,
                    now: widget.now,
                    initialHours: _hours[_zoom],
                    readings: widget.readings,
                    preferences: prefs.copyWith(chartStyle: ChartStyle.line),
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
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l.peakZoomOut,
                        onPressed: _zoom == _hours.length - 1
                            ? null
                            : () => _setZoom(_zoom + 1),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Text(
                        l.timeframeHoursShort(_hours[_zoom]),
                        style: theme.textTheme.titleSmall,
                      ),
                      IconButton(
                        tooltip: l.peakZoomIn,
                        onPressed: _zoom == 0
                            ? null
                            : () => _setZoom(_zoom - 1),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    key: const ValueKey('peak-add-context'),
                    onPressed: widget.onAdd,
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: Text(l.peakAddContext, textAlign: TextAlign.center),
                  ),
                ],
              ),
              if (nearby.isNotEmpty) ...[
                const Divider(height: 28),
                ListTile(
                  key: const ValueKey('peak-events'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    l.peakPriorEvents,
                    style: theme.textTheme.titleSmall,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final event in nearby.take(
                        nearby.length > 3 ? 2 : 3,
                      ))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: Icon(
                            journalEventIcon(event),
                            size: 20,
                            semanticLabel: journalEventLabel(context, event),
                            color: design.eventColors
                                ? journalEventColor(context, event)
                                : null,
                          ),
                        ),
                      if (nearby.length > 3)
                        Text(
                          '+${nearby.length - 2}',
                          semanticsLabel: l.chartEventGroup(nearby.length),
                          style: theme.textTheme.labelLarge,
                        ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => widget.onEventTap(nearby),
                ),
              ],
              ?widget.messages,
            ],
          ),
        ),
      ),
    );
  }
}
