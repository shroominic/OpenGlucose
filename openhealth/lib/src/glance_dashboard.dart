import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'chart_peak_inspector.dart';
import 'chart_peaks.dart';
import 'dashboard_chart_series.dart';
import 'health_chart_scope.dart';
import 'dashboard_chart.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'glance_navigation.dart';
import 'glance_readout.dart';
import 'journal/journal.dart';
import 'journal/meal_glucose.dart';
import 'live_activity_payload.dart';
import 'session_presentation.dart';
import 'trends/glance_trends.dart';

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
    this.onEditRange,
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
  final Widget Function(GlanceLayout layout)? scan;

  /// Settings returns true when Connect a sensor should reveal the scan view.
  final Future<bool?> Function()? onSettings;
  final VoidCallback? onDemo;
  final VoidCallback? onEditRange;
  final RefreshCallback? onRefresh;
  final Widget? feedback;
  final Widget? messages;

  @override
  State<GlanceDashboard> createState() => _GlanceDashboardState();
}

class _GlanceDashboardState extends State<GlanceDashboard>
    with WidgetsBindingObserver {
  late final JournalController _journal;
  GlanceTab _tab = GlanceTab.now;
  CgmReading? _selected;
  DateTime? _gap;
  DateTime? _peakAt;

  void _inspect(ChartPeak? peak) => setState(() {
    _select(null);
    _peakAt = peak?.highest.reading.recordedAt;
  });

  void _select(CgmReading? reading, {DateTime? gap}) {
    _selected = reading;
    _gap = gap;
  }

  Timer? _timer;
  int? _initialHours;
  int? _nowHours;
  AnalyticsTimeframe _trendPeriod = AnalyticsTimeframe.last14d;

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
    if (_initialHours != hours) {
      _peakAt = null;
      _select(null);
      _nowHours = null;
    }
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
    if (sourceChanged ||
        oldWidget.preferences != widget.preferences ||
        oldWidget.snapshot?.stage != widget.snapshot?.stage ||
        widget.scan != null) {
      _peakAt = null;
    }
    if ((_selected != null && !widget.readings.contains(_selected)) ||
        (_gap != null && !identical(oldWidget.readings, widget.readings)) ||
        sourceChanged ||
        oldWidget.snapshot?.stage != widget.snapshot?.stage ||
        oldWidget.latest?.recordedAt != widget.latest?.recordedAt ||
        oldWidget.preferences != widget.preferences) {
      _select(null);
      if (sourceChanged) {
        _tab = GlanceTab.now;
        _nowHours = null;
        _trendPeriod = AnalyticsTimeframe.last14d;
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        _dashboard(context, GlanceLayout.forSize(context, box.biggest)),
  );

  Widget _dashboard(BuildContext context, GlanceLayout layout) {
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
    final scanning = _tab == GlanceTab.now && widget.scan != null;
    final phone = layout == GlanceLayout.phone;
    final navigation = GlanceNavigation(
      layout: layout,
      current: _tab,
      onSelect: _showTab,
      onAdd: () => _addEvent(design),
      onSettings: widget.onSettings == null ? null : _openSettings,
    );
    final maxWidth = phone
        ? 700.0
        : scanning || _tab == GlanceTab.log
        ? 840.0
        : 1200.0;
    return Row(
      children: [
        if (!phone) navigation,
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                children: [
                  if (!scanning) _header(context, now, _tab, layout),
                  Expanded(
                    child: switch (_tab) {
                      GlanceTab.now =>
                        widget.scan?.call(layout) ??
                            _now(context, now, warmup, design, phone: phone),
                      GlanceTab.trends => GlanceTrends(
                        initialTimeframe: _trendPeriod,
                        onTimeframeChanged: (value) => _trendPeriod = value,
                        // During warmup only the archive loader can supply
                        // eligible readings from earlier sessions.
                        readings:
                            widget.loadTrendReadings?.call() ??
                            (warmup ? const <CgmReading>[] : widget.readings),
                        preferences: widget.preferences,
                        now: now,
                        isSampleData: widget.sample,
                        showRangeColors: design.showRangeColors,
                        showRangeBand: design.showRangeBand,
                        onEditRange: widget.onEditRange,
                      ),
                      GlanceTab.log => JournalView(
                        controller: _journal,
                        eventColors: design.eventColors,
                        mealGlucose: warmup ? null : _mealGlucose(now),
                      ),
                    },
                  ),
                  if (phone) navigation,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  MealGlucoseData _mealGlucose(DateTime now) => MealGlucoseData(
    readings: widget.readings,
    preferences: widget.preferences,
    now: now,
  );

  void _showTab(GlanceTab tab) {
    setState(() {
      _tab = tab;
      _peakAt = null;
      _select(null);
    });
  }

  Future<void> _openSettings() async {
    final connect = await widget.onSettings!();
    if (connect == true && mounted) _showTab(GlanceTab.now);
  }

  Future<void> _addEvent(DesignPreferences design) async {
    if (!_journal.ready) {
      _showTab(GlanceTab.log);
      return;
    }
    final peak = _peakAt;
    final event = await showJournalQuickAdd(
      context,
      _journal,
      peakTime: peak,
      timestamp:
          _selected?.recordedAt?.toLocal() ?? _gap?.toLocal() ?? widget.clock,
      eventColors: design.eventColors,
    );
    if (!mounted || event == null) return;
    if (peak == null) {
      _showTab(GlanceTab.log);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.peakEventSaved)),
      );
    }
  }

  Widget _header(
    BuildContext context,
    DateTime now,
    GlanceTab tab,
    GlanceLayout layout,
  ) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = widget.snapshot;
    final preview = widget.clock != null;
    final phone = layout == GlanceLayout.phone;
    final showTitle = layout == GlanceLayout.sidebar;
    final showRange =
        tab == GlanceTab.now &&
        widget.readings.isNotEmpty &&
        widget.onEditRange != null;
    final range =
        '${context.localizeDecimal(widget.preferences.targetLabel)} ${widget.preferences.unit.label}';
    final color = colors.onSurfaceVariant;
    final rangeButton = Tooltip(
      message: l.referenceRange,
      child: TextButton(
        key: const ValueKey('editReferenceRange'),
        onPressed: widget.onEditRange,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: const Size(44, 44),
          foregroundColor: colors.onSurface,
          textStyle: theme.textTheme.labelMedium,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.expand_rounded, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(child: Text(range)),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(20, 6, 16, 4)
          : EdgeInsets.fromLTRB(preview ? 10 : 24, 10, 24, 6),
      child: Row(
        children: [
          if (preview) const BackButton() else if (phone) const GlanceMark(),
          if (showTitle)
            Semantics(
              header: true,
              child: Text(
                tab.title(context),
                style: theme.textTheme.titleLarge,
              ),
            ),
          if (showRange && showTitle) ...[
            const SizedBox(width: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: rangeButton,
            ),
          ],
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: showTitle
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (widget.sample)
                  Semantics(
                    button: widget.onDemo != null,
                    child: InkWell(
                      onTap: widget.onDemo,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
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
                if (showRange && !showTitle) rangeButton,
              ],
            ),
          ),
          if (phone && widget.onSettings != null)
            IconButton(
              tooltip: l.settings,
              onPressed: _openSettings,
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
    DesignPreferences design, {
    required bool phone,
  }) {
    final snapshot = widget.snapshot;
    final chart = widget.sample ? null : HealthChartScope.maybeOf(context);
    final showChart = !warmup && widget.readings.isNotEmpty;
    final hours = _nowHours ?? design.hours;
    List<HealthEvent> events() => [
      ..._journal.events,
      if (design.showEvents && chart != null) ...chart.events,
    ];
    void openEvents(List<HealthEvent> events) => showJournalEvents(
      context,
      _journal,
      events,
      eventColors: design.eventColors,
      mealGlucose: _mealGlucose(now),
    );

    // Keep only the selected instant between updates. Backfill can change
    // the maximum, split a run, or disqualify it altogether.
    final peakAt = _peakAt;
    if (peakAt != null) {
      final peaks = showChart
          ? chartPeaks(
              ChartSeries(
                readings: widget.readings,
                preferences: widget.preferences,
                minutes: hours * 60,
                now: now,
              ),
              widget.preferences,
            )
          : const <ChartPeak>[];
      final index = peaks.indexWhere(
        (p) => p.highest.position == peakAt.microsecondsSinceEpoch,
      );
      if (index >= 0) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _inspect(null);
          },
          child: ListenableBuilder(
            listenable: _journal,
            builder: (context, _) => ChartPeakInspector(
              peaks: peaks,
              index: index,
              readings: widget.readings,
              preferences: widget.preferences,
              design: design,
              now: now,
              sync: activeDashboardSync(snapshot, now),
              events: events(),
              onEventTap: openEvents,
              onSelect: _inspect,
              onAdd: () => _addEvent(design),
              feedback: widget.feedback,
              messages: widget.messages,
            ),
          ),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _peakAt == peakAt) _inspect(null);
      });
    }
    final view = LayoutBuilder(
      builder: (context, box) {
        // Reserve the complete time selector and bottom inset. If text or
        // feedback needs more room the whole pane can still scroll.
        const bottom = 20.0;
        final available = box.maxHeight - bottom;
        final chartHeight = (available * (phone ? .54 : .61)).clamp(
          246.0,
          phone ? 396.0 : 560.0,
        );
        final readoutHeight = showChart
            ? math.max<double>(172, available - chartHeight)
            : available.clamp(0, 720).toDouble() * .86;
        final inset = box.maxWidth < 350 ? 12.0 : 24.0;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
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
              if (showChart)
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
                      initialHours: hours,
                      onInspectPeaks: _inspect,
                      onHoursChanged: (hours) =>
                          setState(() => _nowHours = hours),
                      showRangeBand: design.showRangeBand,
                      showRangeColors: design.showRangeColors,
                      showEvents: design.showEvents,
                      eventColors: design.eventColors,
                      events: events(),
                      selectedReading: _selected,
                      selectedGap: _gap,
                      onGapSelected: (gap) =>
                          setState(() => _select(null, gap: gap)),
                      onReadingSelected: (reading) =>
                          setState(() => _select(reading)),
                      onEventTap: openEvents,
                    ),
                  ),
                ),
              if (widget.messages != null) widget.messages!,
            ],
          ),
        );
      },
    );
    final refresh = widget.onRefresh;
    if (refresh == null) return view;
    Future<void> refreshAll() async {
      await Future.wait([refresh(), if (chart != null) chart.refresh()]);
    }

    // Preserve the gesture and pending Future when the readout takes over.
    final hasProgress =
        _selected == null &&
        _gap == null &&
        widget.latest == null &&
        activeDashboardSync(snapshot, now) != null;
    return hasProgress
        ? RefreshIndicator.noSpinner(onRefresh: refreshAll, child: view)
        : RefreshIndicator(onRefresh: refreshAll, child: view);
  }
}
