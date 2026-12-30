import 'dart:async';
import 'dart:math' as math;

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import 'app_localizations_extension.dart';
import 'chart_peak_inspector.dart';
import 'chart_peaks.dart';
import 'dashboard_chart_series.dart';
import 'health_chart_scope.dart';
import 'dashboard_chart.dart';
import 'design_preferences.dart';
import 'display_preferences.dart';
import 'experiments/experiment_controller.dart';
import 'experiments/experiment_labels.dart';
import 'experiments/experiment_preferences.dart';
import 'experiments/experiments_page.dart';
import 'fasting/fasting.dart';
import 'fasting/fasting_controller.dart';
import 'fasting/fasting_view.dart';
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
    this.sampleEvents,
    this.journal,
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

  /// Initial journal entries for an in-memory preview. A live journal never
  /// reads this list.
  final List<HealthEvent>? sampleEvents;
  final JournalController? journal;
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
  late final bool _ownsJournal;
  late final ExperimentController _experiments;
  bool _guided = false;
  final _sampleElapsed = Stopwatch();
  GlanceTab _tab = GlanceTab.now;
  CgmReading? _selected;
  DateTime? _gap;
  DateTime? _peakAt;
  int? _riseStart;
  bool _reviewingRecent = false;

  /// Where the marker sits on the peak chart. New events get this time.
  DateTime? _eventAt;

  void _inspect(ChartPeak? peak, {bool recent = false}) => setState(() {
    _select(null);
    _reviewingRecent = recent && peak != null;
    _peakAt = peak?.highest.reading.recordedAt;
    _riseStart = peak != null && isNotableRise(peak, widget.preferences)
        ? peak.before.position
        : null;
    _eventAt = _peakAt?.subtract(const Duration(minutes: 30));
    if (peak != null && _eventAt!.isBefore(answersFrom(peak))) {
      _eventAt = _peakAt;
    }
  });

  void _select(CgmReading? reading, {DateTime? gap}) {
    _selected = reading;
    _gap = gap;
  }

  Timer? _timer;

  /// Tells an open fasting sheet that the time or the data changed.
  final ValueNotifier<int> _updates = ValueNotifier(0);

  void _notifySheet() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _updates.value++;
  });

  int? _initialHours;
  int? _nowHours;
  AnalyticsTimeframe _trendPeriod = AnalyticsTimeframe.last14d;

  @override
  void initState() {
    super.initState();
    _journal = widget.sample
        ? JournalController.sample(
            now: widget.clock,
            events: widget.sampleEvents,
          )
        : widget.journal ?? JournalController();
    _ownsJournal = !identical(_journal, widget.journal);
    _experiments = ExperimentController(_journal);
    _experiments.addListener(_scheduleTick);
    _journal.addListener(_loadExperiments);
    if (widget.clock != null) _sampleElapsed.start();
    if (!widget.sample && !_journal.ready) unawaited(_journal.load());
    WidgetsBinding.instance.addObserver(this);
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    if ((widget.clock != null || widget.scan != null) &&
        (!_guided || _experiments.current == null)) {
      return;
    }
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
      _notifySheet();
      _scheduleTick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _notifySheet();
      _scheduleTick();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final guided = ExperimentScope.maybeOf(context)?.value ?? false;
    if (guided != _guided) {
      _guided = guided;
      _scheduleTick();
    }
    _loadExperiments();
    _notifySheet();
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
    _notifySheet();
    final oldSensor = oldWidget.snapshot?.sensor;
    final sensor = widget.snapshot?.sensor;
    final sourceChanged =
        oldSensor?.driverId != sensor?.driverId ||
        oldSensor?.storageKey != sensor?.storageKey;
    final preferencesChanged = !mapEquals(
      oldWidget.preferences.toJson(),
      widget.preferences.toJson(),
    );
    if (sourceChanged || preferencesChanged || widget.scan != null) {
      _peakAt = null;
    }
    if ((_selected != null && !widget.readings.contains(_selected)) ||
        (_gap != null && !identical(oldWidget.readings, widget.readings)) ||
        sourceChanged ||
        oldWidget.snapshot?.stage != widget.snapshot?.stage ||
        oldWidget.latest?.recordedAt != widget.latest?.recordedAt ||
        preferencesChanged) {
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
    _journal.removeListener(_loadExperiments);
    _experiments.removeListener(_scheduleTick);
    _experiments.dispose();
    if (_ownsJournal) _journal.dispose();
    _updates.dispose();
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
      onAdd: _tab == GlanceTab.now && _peakAt != null
          ? null
          : () => _addEvent(design),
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
                        onExperiments: _guided ? _openExperiments : null,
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

  void _loadExperiments() {
    if (_guided &&
        _journal.ready &&
        !_experiments.ready &&
        !_experiments.failed) {
      unawaited(_experiments.load());
    }
  }

  DateTime get _trialClock =>
      widget.clock?.add(_sampleElapsed.elapsed) ?? DateTime.now();

  MealGlucoseData _trialData() {
    final now = _trialClock;
    final session = widget.snapshot;
    final unavailable =
        !widget.sample &&
        (session == null ||
            computeSensorLifecycle(
              session,
              latestReading: widget.latest,
              now: now,
            ).isWarmingUp);
    return MealGlucoseData(
      now: now,
      preferences: widget.preferences,
      readings: unavailable ? const [] : widget.readings,
    );
  }

  // A trace can contain restored data or a partial backfill. Use the
  // controller's verified latest reading, never the last point on the chart.
  bool _showLiveContext(DateTime now) {
    final latest = widget.latest;
    final session = widget.snapshot;
    if (latest == null || widget.scan != null) return false;
    if (session == null) {
      final at = latest.recordedAt;
      return at != null &&
          !at.isAfter(now) &&
          now.difference(at) < liveReadingFreshness &&
          isConfirmedGlucose(latest) &&
          latest.isChartReading(widget.preferences);
    }
    return activeDashboardSync(session, now) == null &&
        currentReadingDeadline(
              snapshot: session,
              reading: latest,
              preferences: widget.preferences,
              now: now,
            ) !=
            null;
  }

  /// Keep the activity timer in view when Now cannot show a live marker.
  bool _canShowTrialChart() =>
      mounted &&
      DesignScope.of(context).showEvents &&
      widget.readings.isNotEmpty &&
      _showLiveContext(_trialClock);

  // While waiting, start with a window that actually contains history.
  // Never shift the time axis to make an old point look current.
  int? _waitingWindow(DateTime now, int preferredHours) {
    if (!widget.readings.any((r) => r.recordedAt != null)) {
      final timed = widget.readings.any(
        (r) => r.sensorMinute != null && r.isChartReading(widget.preferences),
      );
      return timed ? preferredHours : null;
    }
    final start = now.subtract(Duration(hours: preferredHours));
    // A late page must not move a selected historical point off screen.
    final selectedAt = _selected?.recordedAt ?? _gap;
    if (selectedAt != null && !selectedAt.isAfter(now)) {
      return _windowContaining(now.difference(selectedAt), preferredHours);
    }
    DateTime? nearest;
    for (final reading in widget.readings.reversed) {
      final at = reading.recordedAt;
      if (at == null || at.isAfter(now)) continue;
      if (nearest != null && !at.isAfter(nearest)) continue;
      if (!reading.isChartReading(widget.preferences)) continue;
      if (!at.isBefore(start)) return preferredHours;
      nearest = at;
    }
    if (nearest == null) return null;
    return _windowContaining(now.difference(nearest), preferredHours);
  }

  int _windowContaining(Duration age, int preferredHours) {
    if (age <= Duration(hours: preferredHours)) return preferredHours;
    for (final hours in DesignPreferences.windows) {
      if (age <= Duration(hours: hours)) return hours;
    }
    return 0; // All
  }

  Future<void> _openExperiments({bool active = false}) async {
    if (!_guided) return;
    final showNow = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ExperimentsPage(
          controller: _experiments,
          updates: _updates,
          data: _trialData,
          canShowChart: _canShowTrialChart,
          openActive: active,
        ),
      ),
    );
    if (mounted && showNow == true) _showTab(GlanceTab.now);
  }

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
    final event = await showJournalQuickAdd(
      context,
      _journal,
      timestamp:
          _selected?.recordedAt?.toLocal() ?? _gap?.toLocal() ?? widget.clock,
      eventColors: design.eventColors,
    );
    if (mounted && event != null) _showTab(GlanceTab.log);
  }

  /// Return to Now, where the question mark has turned into the new entry.
  void _confirmPeakEvent(HealthEvent event, {bool noMeal = false}) {
    _inspect(null);
    final l = context.l10n;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(noMeal ? l.peakNotFoodNote : l.peakEventSaved),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        persist: false,
        action: SnackBarAction(
          label: l.peakUndo,
          onPressed: () {
            if (mounted) unawaited(_undo(event));
          },
        ),
      ),
    );
  }

  Future<void> _undo(HealthEvent event) async {
    if (await _journal.delete(event) || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.journalDeleteError)),
    );
  }

  /// The peak screen already asks what happened and when. Save an entry that
  /// has nothing else to fill in, and review the others.
  Future<void> _addPeakEvent(
    DesignPreferences design,
    JournalKind kind,
    ChartPeak peak,
  ) async {
    final at = _eventAt;
    if (!_journal.ready || at == null) {
      _showTab(GlanceTab.log);
      return;
    }
    final message = context.l10n.peakMatchTime;
    if (kind != JournalKind.meal && at.isBefore(nonFoodAnswersFrom(peak))) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (kind == JournalKind.coffee) {
      return _savePeakEvent(kind.create(start: at));
    }
    final event = await showJournalEditor(
      context,
      _journal,
      kind,
      anchor: at,
      validate: (event) => answersFor(peak, [event]).isEmpty ? message : null,
      eventColors: design.eventColors,
    );
    if (mounted && event != null) _confirmPeakEvent(event);
  }

  Future<void> _savePeakEvent(HealthEvent event, {bool noMeal = false}) async {
    if (!_journal.ready) {
      _showTab(GlanceTab.log);
      return;
    }
    final saved = await _journal.save(event);
    if (!mounted) return;
    if (saved) {
      _confirmPeakEvent(event, noMeal: noMeal);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.journalSaveError)),
      );
    }
  }

  /// Ask while the answer is easy to remember. Older rings still open.
  bool _asks(ChartPeak peak, List<HealthEvent> events, DateTime now) =>
      // Without the log, an answered rise would look open.
      _journal.ready &&
      now.difference(peak.highest.reading.recordedAt!) <=
          const Duration(hours: 24) &&
      needsAnswer(peak, events, widget.preferences);

  FastingStatus _fastingStatus(
    FastingPlan plan,
    List<HealthEvent> events,
    DateTime now,
  ) {
    // A provisional point can suppress an estimate, but cannot overrule
    // a confirmed below-range reading that is still on the dashboard.
    bool belowRange(CgmReading? reading) =>
        reading != null &&
        widget.preferences.calibrate(reading.valueMgdl) <
            widget.preferences.targetLowMgdl;
    CgmReading? newest;
    for (final reading in [...widget.readings, ?widget.latest]) {
      final at = reading.recordedAt;
      if (at == null || at.isAfter(now)) continue;
      if (newest == null || !at.isBefore(newest.recordedAt!)) newest = reading;
    }
    return FastingStatus.from(
      plan: plan,
      readings: widget.readings,
      events: events,
      preferences: widget.preferences,
      now: now,
      belowRange: belowRange(widget.latest) || belowRange(newest),
    );
  }

  Future<void> _logMeal(DesignPreferences design, DateTime now) async {
    if (!_journal.ready) {
      _showTab(GlanceTab.log);
      return;
    }
    await showJournalEditor(
      context,
      _journal,
      JournalKind.meal,
      anchor: now,
      eventColors: design.eventColors,
    );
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

    Widget sampleLabel(BuildContext context, BoxConstraints box) {
      final warning = preview ? l.sampleDataNotSensor : l.demoDataWarning;
      final style = theme.textTheme.labelMedium?.copyWith(
        color: colors.onSurfaceVariant,
      );
      var label = warning;
      if (phone) {
        // Keep space for the expiration and navigation at large text sizes.
        final text = TextPainter(
          text: TextSpan(text: warning, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        if (text.height > MediaQuery.sizeOf(context).height / 3) {
          label = l.glanceSample;
        }
        text.dispose();
      }
      return Text(label, semanticsLabel: warning, style: style);
    }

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
                      child: ConstrainedBox(
                        constraints: widget.onDemo == null
                            ? const BoxConstraints()
                            : const BoxConstraints(minWidth: 44, minHeight: 44),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: LayoutBuilder(builder: sampleLabel),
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
    final showContext = _showLiveContext(now);
    final chart = widget.sample ? null : HealthChartScope.maybeOf(context);
    final periods = [
      if (showContext && chart != null && design.showEvents)
        for (final record in chart.events)
          if (!record.kind.hasQuantity) record,
    ];
    final window = showContext || warmup
        ? design.hours
        : _waitingWindow(now, design.hours);
    final showChart = !warmup && widget.readings.isNotEmpty && window != null;
    final hours = _nowHours ?? window ?? design.hours;
    List<HealthEvent> events() => [
      ..._journal.events,
      if (_guided) ?_experiments.marker(_trialClock),
      if (design.showEvents && chart != null) ...chart.events,
    ];
    // The schedule needs recorded food even while its chart icon is hidden.
    List<HealthEvent> logged() => [..._journal.events, ...?chart?.events];
    final fastingController = FastingScope.maybeOf(context);
    final fasting = fastingController?.value ?? const FastingPlan();
    void openEvents(List<HealthEvent> events) => showJournalEvents(
      context,
      _journal,
      events,
      onLiveActivity: () => _openExperiments(active: true),
      eventColors: design.eventColors,
      mealGlucose: _mealGlucose(now),
    );

    // Detect before cropping. The start of a visible climb can be off
    // screen, and a gap or a still-rising endpoint can already affect fasting.
    List<ChartPeak> within(int minutes) => showChart
        ? chartPeaks(
            ChartSeries(
              readings: widget.readings,
              preferences: widget.preferences,
              forDisplay: false,
              minutes: minutes,
              now: now,
            ),
            widget.preferences,
            includeUnfinished: true,
          )
        : const [];
    late final history = within(FastingStatus.lookback.inMinutes);
    final cutoff = now.subtract(Duration(hours: hours));
    final reviewStart = now.subtract(FastingStatus.lookback);
    late final visible = [
      if (hours == 0 || cutoff.isBefore(reviewStart))
        for (final peak in within(hours * 60))
          if (peak.highest.reading.recordedAt!.isBefore(reviewStart)) peak,
      for (final peak in history)
        if (hours == 0 || !peak.highest.reading.recordedAt!.isBefore(cutoff))
          peak,
    ];

    // Review uses the same history and journal as the question marks, even
    // when the current chart window is shorter than a day.
    List<ChartPeak> recentRises() {
      if (!showContext || !_journal.ready) return const [];
      final entries = logged();
      return [
        for (final peak in history)
          if (isConfirmedGlucose(peak.highest.reading) &&
              _asks(peak, entries, now))
            peak,
      ];
    }

    // A live maximum can move. Follow it only if the observed onset is
    // unchanged and the original top still occurs inside this climb.
    final peakAt = _peakAt;
    if (peakAt != null && showContext) {
      int find(List<ChartPeak> peaks) {
        final time = peakAt.microsecondsSinceEpoch;
        final exact = peaks.indexWhere((p) => p.highest.position == time);
        if (_riseStart == null ||
            (exact >= 0 && isNotableRise(peaks[exact], widget.preferences))) {
          return exact;
        }
        // The old maximum may still be a minor ring after a brief dip.
        // Keep the review action on the developing rise in that case.
        final continued = peaks.indexWhere(
          (p) =>
              p.before.position == _riseStart &&
              p.highest.position > time &&
              isNotableRise(p, widget.preferences),
        );
        return continued >= 0 ? continued : exact;
      }

      var peaks = _reviewingRecent ? recentRises() : visible;
      var index = find(peaks);
      if (index < 0 && !_reviewingRecent) {
        // The fasting details can open a rise from before the chart window.
        peaks = history;
        index = find(peaks);
      }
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
              events: events(),
              onEventTap: openEvents,
              onSelect: (peak) => _inspect(peak, recent: _reviewingRecent),
              eventAt: _eventAt!,
              onEventAtChanged: (at) => setState(() {
                // An earlier entry would not answer this rise.
                final first = answersFrom(peaks[index]);
                _eventAt = at.isBefore(first) ? first : at;
              }),
              onAdd: (kind) => _addPeakEvent(design, kind, peaks[index]),
              answers: answersFor(peaks[index], logged()),
              onNoFood:
                  history.contains(peaks[index]) &&
                      needsAnswer(
                        peaks[index],
                        logged(),
                        widget.preferences,
                      )
                  ? () => _savePeakEvent(
                      JournalKind.note.create(
                        start: peaks[index].highest.reading.recordedAt!,
                        text: context.l10n.peakNotFoodNote,
                      ),
                      noMeal: true,
                    )
                  : null,
              feedback: widget.feedback,
              messages: widget.messages,
            ),
          ),
        );
      }
    }
    if (peakAt != null) {
      // A rise can disappear during backfill, or the current reading can
      // lose verification. Do not reopen the inspector after recovery.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _peakAt == peakAt) _inspect(null);
      });
    }
    final view = LayoutBuilder(
      builder: (context, box) {
        // Reserve the complete time selector and bottom inset. If text or
        // feedback needs more room the whole pane can still scroll.
        const bottom = 20.0;
        final available = box.maxHeight - bottom - (periods.isEmpty ? 0 : 48);
        final inset = box.maxWidth < 350 ? 12.0 : 24.0;
        final chartHeight = math.max<double>(
          CgmDashboardChart.minimumNowHeight(
            context,
            widget.preferences,
            box.maxWidth - inset * 2,
          ),
          math.min(available * (phone ? .54 : .61), phone ? 396 : 560),
        );
        final readoutHeight = showChart
            ? math.max<double>(172, available - chartHeight)
            : available.clamp(0, 720).toDouble() * .86;
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: readoutHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GlanceReadout(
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
                    if (showContext &&
                        _guided &&
                        _selected == null &&
                        _gap == null)
                      ListenableBuilder(
                        listenable: Listenable.merge([_journal, _experiments]),
                        builder: (context, _) {
                          final run = _experiments.current;
                          if (run == null) return const SizedBox.shrink();
                          return ExperimentPill(
                            run: run,
                            controller: _experiments,
                            clock: () => _trialClock,
                            open: () => _openExperiments(active: true),
                          );
                        },
                      ),
                    if (showContext &&
                        fasting.enabled &&
                        _selected == null &&
                        _gap == null)
                      ListenableBuilder(
                        listenable: _journal,
                        builder: (context, _) {
                          // Logged meals are unknown until the log opens.
                          if (!_journal.ready) return const SizedBox.shrink();
                          final status = _fastingStatus(fasting, logged(), now);
                          if (!status.relevant) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: FastingPill(
                              status: status,
                              onTap: () => showFastingSheet(
                                context,
                                controller: fastingController!,
                                updates: Listenable.merge([_updates, _journal]),
                                status: (plan) {
                                  if (!mounted || !_journal.ready) return null;
                                  final at = widget.clock ?? DateTime.now();
                                  if (!_showLiveContext(at)) return null;
                                  return _fastingStatus(plan, logged(), at);
                                },
                                limit:
                                    '${context.localizeDecimal(widget.preferences.targetHighLabel)} ${widget.preferences.unit.label}',
                                onReview: _inspect,
                                onLogMeal: () => _logMeal(
                                  design,
                                  widget.clock ?? DateTime.now(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              if (widget.feedback != null) widget.feedback!,
              if (periods.isNotEmpty)
                TextButton.icon(
                  key: const ValueKey('healthActivities'),
                  onPressed: () => openEvents(periods),
                  icon: const Icon(Icons.timeline_rounded, size: 20),
                  label: Text(
                    '${context.l10n.healthActivities} · ${periods.length}',
                  ),
                ),
              if (showChart)
                SizedBox(
                  key: const ValueKey('dashboardHistorySection'),
                  height: chartHeight,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([_journal, _experiments]),
                    builder: (context, _) => CgmDashboardChart(
                      compact: true,
                      muted: !showContext,
                      readings: widget.readings,
                      preferences: widget.preferences,
                      historySync:
                          snapshot?.historySync ?? const CgmHistorySyncState(),
                      now: _guided && _experiments.current != null
                          ? _trialClock
                          : now,
                      initialHours: hours,
                      reviewPeaks: showContext ? visible : null,
                      onInspectPeaks: showContext ? _inspect : null,
                      recentRises: recentRises(),
                      onReviewRecent: (peak) => _inspect(peak, recent: true),
                      askAbout: showContext
                          ? (peak) => _asks(peak, logged(), now)
                          : null,
                      fasting: showContext ? fasting : null,
                      onHoursChanged: (hours) =>
                          setState(() => _nowHours = hours),
                      showRangeBand: design.showRangeBand,
                      showRangeColors: design.showRangeColors,
                      showEvents: showContext && design.showEvents,
                      eventColors: design.eventColors,
                      events: showContext ? events() : const [],
                      selectedReading: _selected,
                      selectedGap: _gap,
                      onGapSelected: (gap) =>
                          setState(() => _select(null, gap: gap)),
                      onReadingSelected: (reading) =>
                          setState(() => _select(reading)),
                      onEventTap: showContext ? openEvents : null,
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
