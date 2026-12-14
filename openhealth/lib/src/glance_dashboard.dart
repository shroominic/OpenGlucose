import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'health_chart_scope.dart';
import 'dashboard_chart.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'glance_readout.dart';
import 'journal/journal.dart';
import 'live_activity_payload.dart';
import 'session_presentation.dart';
import 'trends/glance_trends.dart';

enum _Tab { now, trends, log }

/// The sample route and the native dashboard share presentation only. The
/// preview supplies a fixed clock and never opens the protected journal.
class GlanceDashboard extends StatefulWidget {
  const GlanceDashboard({
    super.key,
    required this.preferences,
    required this.readings,
    required this.latest,
    required this.sample,
    this.snapshot,
    this.clock,
    this.scan,
    this.onSettings,
    this.onRefresh,
    this.loadTrendReadings,
    this.feedback,
    this.messages,
    this.onDemo,
  });

  final DisplayPreferences preferences;
  final List<CgmReading> readings;

  /// Only load earlier sensors when Trends is open. The current reading
  /// and the Now chart must always belong to the selected sensor.
  final List<CgmReading> Function()? loadTrendReadings;
  final CgmReading? latest;
  final CgmSessionSnapshot? snapshot;
  final bool sample;
  final DateTime? clock;
  final Widget? scan;

  /// Settings returns true when Connect a sensor should reveal the scan view.
  final Future<bool?> Function()? onSettings;
  final VoidCallback? onDemo;
  final RefreshCallback? onRefresh;
  final Widget? feedback;
  final Widget? messages;

  @override
  State<GlanceDashboard> createState() => _GlanceDashboardState();
}

class _GlanceDashboardState extends State<GlanceDashboard>
    with WidgetsBindingObserver {
  late final JournalController _journal;
  _Tab _tab = _Tab.now;
  CgmReading? _selected;
  DateTime? _gap;
  void _select(CgmReading? reading, {DateTime? gap}) {
    _selected = reading;
    _gap = gap;
  }

  Timer? _timer;
  int? _initialHours;

  @override
  void initState() {
    super.initState();
    _journal = widget.sample
        ? JournalController.sample(now: widget.clock)
        : JournalController();
    if (!widget.sample) unawaited(_journal.load());
    WidgetsBinding.instance.addObserver(this);
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    if (widget.clock != null || widget.scan != null) return;
    // Redraw age without waiting for a BLE packet, including the first moment
    // a reading is too old to show as current.
    final now = DateTime.now();
    var after = const Duration(seconds: 30);
    final snapshot = widget.snapshot;
    final latest = widget.latest;
    final deadline = snapshot == null || latest == null
        ? latest?.recordedAt?.add(liveReadingFreshness)
        : currentReadingDeadline(
            snapshot: snapshot,
            reading: latest,
            preferences: widget.preferences,
            now: now,
          );
    if (deadline != null) {
      final remaining = deadline.difference(now);
      if (remaining > Duration.zero && remaining < after) after = remaining;
    }
    _timer = Timer(after, () {
      setState(() {});
      _scheduleTick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleTick();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hours = DesignScope.of(context).hours;
    if (_initialHours != hours) _select(null);
    _initialHours = hours;
  }

  @override
  void didUpdateWidget(GlanceDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSensor = oldWidget.snapshot?.sensor;
    final sensor = widget.snapshot?.sensor;
    final sourceChanged =
        oldSensor?.driverId != sensor?.driverId ||
        oldSensor?.storageKey != sensor?.storageKey;
    if ((_selected != null && !widget.readings.contains(_selected)) ||
        (_gap != null && !identical(oldWidget.readings, widget.readings)) ||
        sourceChanged ||
        oldWidget.snapshot?.stage != widget.snapshot?.stage ||
        oldWidget.latest?.recordedAt != widget.latest?.recordedAt ||
        oldWidget.preferences != widget.preferences) {
      _select(null);
      if (sourceChanged) {
        _tab = _Tab.now;
      }
      _scheduleTick();
    } else if (oldWidget.snapshot?.sessionInfo !=
        widget.snapshot?.sessionInfo) {
      _scheduleTick();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _journal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.clock ?? DateTime.now();
    final snapshot = widget.snapshot;
    final warmup =
        snapshot != null &&
        computeSensorLifecycle(
          snapshot,
          latestReading: widget.latest,
          now: now,
        ).isWarmingUp;
    final design = DesignScope.of(context);
    final canShowTrends =
        widget.loadTrendReadings != null ||
        (!warmup && (widget.scan == null || widget.readings.isNotEmpty));
    final tab = _tab == _Tab.trends && !canShowTrends ? _Tab.now : _tab;
    final scanning = tab == _Tab.now && widget.scan != null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Column(
          children: [
            if (!scanning) _header(context, now),
            Expanded(
              child: switch (tab) {
                _Tab.now => widget.scan ?? _now(context, now, warmup, design),
                _Tab.trends => GlanceTrends(
                  readings: widget.loadTrendReadings?.call() ?? widget.readings,
                  preferences: widget.preferences,
                  now: now,
                  isSampleData: widget.sample,
                  showRangeColors: design.showRangeColors,
                ),
                _Tab.log => JournalView(
                  controller: _journal,
                  eventColors: design.eventColors,
                ),
              },
            ),
            _navigation(context, tab, canShowTrends, design),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, DateTime now) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = widget.snapshot;
    final preview = widget.clock != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 16, 4),
      child: Row(
        children: [
          if (preview) const BackButton() else const GlanceMark(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.sample)
                  Semantics(
                    button: widget.onDemo != null,
                    child: InkWell(
                      onTap: widget.onDemo,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              preview
                                  ? l.sampleDataNotSensor
                                  : l.demoDataWarning,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (widget.onDemo != null)
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                            ),
                        ],
                      ),
                    ),
                  ),
                if (session != null)
                  Text(
                    sensorLifeText(
                      session,
                      now: now,
                      language: context.appLanguage,
                    ),
                    key: const ValueKey('sensorExpiryIndicator'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (widget.onSettings != null)
            IconButton(
              tooltip: l.settings,
              onPressed: () async {
                final connect = await widget.onSettings!();
                if (connect == true && mounted) {
                  setState(() {
                    _tab = _Tab.now;
                    _select(null);
                  });
                }
              },
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
    );
  }

  Widget _now(
    BuildContext context,
    DateTime now,
    bool warmup,
    DesignPreferences design,
  ) {
    final snapshot = widget.snapshot;
    final chart = widget.sample ? null : HealthChartScope.maybeOf(context);
    final syncing =
        snapshot != null &&
        snapshot.historySync.inProgress &&
        snapshot.stage != CgmSyncStage.error &&
        snapshot.stage != CgmSyncStage.disconnected;
    final view = LayoutBuilder(
      builder: (context, box) {
        final chartHeight = (box.maxHeight * .54).clamp(277.0, 396.0);
        final readoutHeight = warmup
            ? box.maxHeight * .62
            : math.max<double>(208, box.maxHeight - chartHeight - 24);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: readoutHeight),
                child: Center(
                  child: GlanceReadout(
                    readings: widget.readings,
                    latest: widget.latest,
                    selected: _selected,
                    gap: _gap,
                    preferences: widget.preferences,
                    snapshot: snapshot,
                    now: now,
                    onReturn: () => setState(() => _select(null)),
                    showRangeColors: design.showRangeColors,
                  ),
                ),
              ),
              if (widget.feedback != null) widget.feedback!,
              if (!warmup && widget.readings.isEmpty)
                Padding(
                  key: const ValueKey('dashboardHistorySection'),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      if (syncing) ...[
                        const ExcludeSemantics(
                          child: LinearProgressIndicator(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        syncing
                            ? context.l10n.syncingSensorHistory
                            : context.l10n.noPostWarmupHistory,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                )
              else if (!warmup)
                SizedBox(
                  key: const ValueKey('dashboardHistorySection'),
                  height: chartHeight,
                  child: ListenableBuilder(
                    listenable: _journal,
                    builder: (context, _) => CgmDashboardChart(
                      compact: true,
                      muted:
                          snapshot != null &&
                          (widget.latest == null ||
                              currentReadingDeadline(
                                    snapshot: snapshot,
                                    reading: widget.latest!,
                                    preferences: widget.preferences,
                                    now: now,
                                  ) ==
                                  null),
                      readings: widget.readings,
                      preferences: widget.preferences,
                      historySync:
                          snapshot?.historySync ?? const CgmHistorySyncState(),
                      now: now,
                      initialHours: design.hours,
                      showRangeBand: design.showRangeBand,
                      showRangeColors: design.showRangeColors,
                      showEvents: design.showEvents,
                      eventColors: design.eventColors,
                      events: [
                        ..._journal.events,
                        if (design.showEvents && chart != null) ...chart.events,
                      ],
                      selectedReading: _selected,
                      selectedGap: _gap,
                      onGapSelected: (gap) =>
                          setState(() => _select(null, gap: gap)),
                      onReadingSelected: (reading) =>
                          setState(() => _select(reading)),
                      onEventTap: (events) => showJournalEvents(
                        context,
                        _journal,
                        events,
                        eventColors: design.eventColors,
                      ),
                    ),
                  ),
                ),
              if (widget.messages != null) widget.messages!,
            ],
          ),
        );
      },
    );
    return widget.onRefresh == null
        ? view
        : RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                widget.onRefresh!(),
                if (chart != null) chart.refresh(),
              ]);
            },
            child: view,
          );
  }

  Widget _navigation(
    BuildContext context,
    _Tab tab,
    bool trends,
    DesignPreferences design,
  ) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget destination(_Tab target, IconData icon, String title) {
      final selected = tab == target;
      final enabled = target != _Tab.trends || trends;
      final color = !enabled
          ? theme.disabledColor
          : selected
          ? colors.onSurface
          : colors.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          enabled: enabled,
          child: InkWell(
            key: ValueKey('glance-${target.name}'),
            borderRadius: BorderRadius.circular(16),
            onTap: !enabled
                ? null
                : () => setState(() {
                    _tab = target;
                    _select(null);
                  }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 25, color: color),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 22, 6),
      child: Row(
        children: [
          destination(_Tab.now, Icons.monitor_heart_outlined, l.glanceNow),
          destination(_Tab.trends, Icons.bar_chart_rounded, l.glanceTrends),
          destination(_Tab.log, Icons.assignment_outlined, l.glanceLog),
          const SizedBox(width: 12),
          IconButton.filled(
            key: const ValueKey('glance-add'),
            tooltip: l.journalAddEvent,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.add_rounded, size: 27),
            onPressed: () async {
              if (!_journal.ready) {
                setState(() {
                  _tab = _Tab.log;
                  _select(null);
                });
                return;
              }
              final event = await showJournalQuickAdd(
                context,
                _journal,
                timestamp:
                    _selected?.recordedAt?.toLocal() ??
                    _gap?.toLocal() ??
                    widget.clock,
                eventColors: design.eventColors,
              );
              if (mounted && event != null) {
                setState(() {
                  _select(null);
                  _tab = _Tab.log;
                });
              }
            },
          ),
        ],
      ),
    );
  }
}

/// The square is inset at three quarters of the original circular mark.
class GlanceMark extends StatelessWidget {
  const GlanceMark({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: context.l10n.appTitle,
      child: Container(
        height: 32,
        width: 32,
        alignment: const Alignment(.65, 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.primary,
        ),
        child: Container(
          height: 7,
          width: 7,
          decoration: BoxDecoration(
            color: colors.onPrimary,
            borderRadius: BorderRadius.circular(1.3),
          ),
        ),
      ),
    );
  }
}
