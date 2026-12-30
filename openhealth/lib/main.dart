import 'dart:async';
import 'dart:ui';

import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/ai/ai_settings_pane.dart';
import 'package:openglucose/src/ai/ai_settings_store.dart';
import 'package:openglucose/src/ai/ai_summary_readings.dart';
import 'package:openglucose/src/app_language_controller.dart';
import 'package:openglucose/src/app_localizations_extension.dart';
import 'package:openglucose/src/app_controller.dart';
import 'package:openglucose/src/android_updates.dart';
import 'package:openglucose/src/beta_sensor_card.dart';
import 'package:openglucose/src/connection_diagnostics.dart';
import 'package:openglucose/src/health_chart_scope.dart';
import 'package:openglucose/src/health_chart.dart';
import 'package:openglucose/src/archived_sensor_export_diagnostics.dart';
import 'package:openglucose/src/dashboard_chart.dart';
import 'package:openglucose/src/display_preferences.dart';
import 'package:openglucose/src/driver_factory.dart';
import 'package:openglucose/src/experiments/experiment_preferences.dart';
import 'package:openglucose/src/healthkit_export.dart';
import 'package:openglucose/src/health_state_store.dart';
import 'package:openglucose/src/health_state_store_factory.dart';
import 'package:openglucose/src/integrations_settings_pane.dart';
import 'package:openglucose/src/ios_export_share.dart';
import 'package:openglucose/src/journal/journal_controller.dart';
import 'package:openglucose/src/local_erase.dart';
import 'package:openglucose/src/macos_preview_notice.dart';
import 'package:openglucose/src/fasting/fasting_controller.dart';
import 'package:openglucose/src/fasting/fasting_view.dart';
import 'package:openglucose/src/glance_dashboard.dart';
import 'package:openglucose/src/glance_display_settings.dart';
import 'package:openglucose/src/glance_settings.dart';
import 'package:openglucose/src/glance_navigation.dart';
import 'package:openglucose/src/glance_theme.dart';
import 'package:openglucose/src/design_preferences.dart';
import 'package:openglucose/src/messaging/message_catalog.dart';
import 'package:openglucose/src/messaging/message_context_builder.dart';
import 'package:openglucose/src/messaging/message_controller.dart';
import 'package:openglucose/src/messaging/message_host.dart';
import 'package:openglucose/src/mock_scenarios.dart';
import 'package:openglucose/src/nearby_sensor_card.dart';
import 'package:openglucose/src/onboarding/onboarding_flow.dart';
import 'package:openglucose/src/onboarding/onboarding_store.dart';
import 'package:openglucose/src/sensor_lifecycle_card.dart';
import 'package:openglucose/src/sensor_handoff.dart';
import 'package:openglucose/src/sensor_setup_tools.dart';
import 'package:openglucose/src/sensor_compatibility.dart';
import 'package:openglucose/src/sensor_archive.dart';
import 'package:openglucose/src/sensor_activity_export.dart';
import 'package:openglucose/src/sensor_archive_export.dart';
import 'package:openglucose/src/sensor_archive_share_file.dart';
import 'package:openglucose/src/sample_dashboard_screen.dart';
import 'package:openglucose/src/session_presentation.dart';
import 'package:openglucose/src/trends/daily_profile.dart';
import 'package:openglucose/src/wear_glucose.dart';
import 'package:openglucose/src/weekly_recap/weekly_recap_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configurePlatformPrivacyDefaults();

  FlutterError.onError = (details) {
    if (kDebugMode) {
      debugPrint('FlutterError (${details.exception.runtimeType})');
    }
  };

  PlatformDispatcher.instance.onError = (error, _) {
    if (kDebugMode) {
      debugPrint('Unhandled error (${error.runtimeType})');
    }
    return true;
  };

  runApp(const OpenGlucoseBootstrap());
}

Future<OpenGlucoseStartup> _bootstrap(ValueChanged<Locale> onLocale) async {
  // On a locked launch, even loading preferences can cache missing values.
  // Start the Flutter stores only after iOS verifies the shared directory.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    const privacyStorage = MethodChannel('com.openglucose.app/privacy_storage');
    if (await privacyStorage.invokeMethod<bool>('prepareStartup') != true) {
      throw StateError('Protected storage is unavailable.');
    }
  }
  try {
    if (await finishPendingLocalErase() &&
        defaultTargetPlatform == TargetPlatform.iOS) {
      // The iOS monitor waits until no erase intent remains on disk.
      const storage = MethodChannel('com.openglucose.app/privacy_storage');
      if (await storage.invokeMethod<bool>('prepareStartup') != true) {
        throw const LocalEraseIncomplete();
      }
    }
  } catch (_) {
    throw const LocalEraseIncomplete();
  }
  try {
    await clearStaleArchivedSensorShareFiles();
  } catch (_) {
    // Share-cache cleanup is privacy hygiene, never a reason to block launch.
  }
  final preferences = await SharedPreferences.getInstance();
  final languageController = AppLanguageController(preferences: preferences);
  final initialLanguage = languageController.resolvedLanguage;
  onLocale(initialLanguage.locale);
  languageController.dispose();
  final healthStateStore = createHealthStateStore(preferences);
  final controller = CgmAppController(
    preferences: preferences,
    driver: buildDefaultDriver(),
    initialAppLanguage: initialLanguage,
    healthStateStore: healthStateStore,
  );
  late final HealthExportController healthExport;
  late final MessageController messages;
  try {
    await controller.initialize();
    healthExport = HealthExportController(
      preferences: preferences,
      healthStateStore: healthStateStore,
      writesAllowed: !controller.isMockDriver,
    )..initialize();
    messages = MessageController(
      preferences: preferences,
      messages: defaultMessageCatalog,
    );
  } catch (_) {
    controller.dispose();
    rethrow;
  }
  return (
    controller: controller,
    preferences: preferences,
    healthExport: healthExport,
    messages: messages,
  );
}

typedef OpenGlucoseStartup = ({
  CgmAppController controller,
  HealthExportController healthExport,
  MessageController messages,
  SharedPreferences preferences,
});

/// Scans with the demo driver and connects to the first discovered sensor so
/// OG_DEMO builds open straight onto the populated dashboard.
Future<void> _autoConnectDemoSensor(CgmAppController controller) async {
  if (controller.snapshot != null) {
    // A persisted session is already (re)connecting; don't interfere.
    return;
  }
  await controller.scan();
  final sensors = controller.sensors;
  if (sensors.isEmpty) {
    return;
  }
  await controller.connect(sensors.first);
}

class OpenGlucoseBootstrap extends StatefulWidget {
  const OpenGlucoseBootstrap({super.key, this.start});

  /// The root owns the sensor controller returned by this factory.
  final Future<OpenGlucoseStartup> Function()? start;

  @override
  State<OpenGlucoseBootstrap> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<OpenGlucoseBootstrap> {
  Locale? _locale;
  Future<OpenGlucoseStartup>? _future;
  CgmAppController? _ownedController;

  Future<OpenGlucoseStartup> _start() async {
    final result =
        await (widget.start?.call() ??
            _bootstrap((locale) => _locale = locale));
    final controller = result.controller;
    if (!mounted) {
      controller.dispose();
      return result;
    }
    _ownedController = controller;
    if (controller.isMockDriver) {
      unawaited(_autoConnectDemoSensor(controller));
    }
    return result;
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OpenGlucoseStartup>(
      // Attach the listener in the same frame, even if a retry fails before
      // the next frame would have run.
      future: _future ??= _start(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const StartupSplash();
        }
        if (snapshot.hasError) {
          return StartupSplash(
            locale: _locale,
            error: snapshot.error,
            onRetry: () => setState(() => _future = null),
          );
        }
        final result = snapshot.data!;
        return OpenGlucoseApp(
          controller: result.controller,
          healthExport: result.healthExport,
          preferences: result.preferences,
          messageController: result.messages,
        );
      },
    );
  }
}

class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key, this.error, this.locale, this.onRetry});

  final Object? error;
  final Locale? locale;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale:
          locale ??
          AppLanguageController.resolveDeviceLocales(
            WidgetsBinding.instance.platformDispatcher.locales,
          ).locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      debugShowCheckedModeBanner: false,
      theme: glanceTheme(Brightness.light),
      darkTheme: glanceTheme(Brightness.dark),
      home: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: Center(
              child: error == null
                  ? const _SpinningLogo()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.shield_outlined, size: 44),
                          const SizedBox(height: 24),
                          Text(
                            switch (error) {
                              SensorHistoryRecoveryRequired() =>
                                context.l10n.sensorHistoryRecovery,
                              LocalEraseIncomplete() =>
                                context.l10n.eraseIncomplete,
                              _ => context.l10n.failedToStart,
                            },
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          if (onRetry != null) ...[
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: onRetry,
                              child: Text(context.l10n.tryAgain),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinningLogo extends StatefulWidget {
  const _SpinningLogo();

  @override
  State<_SpinningLogo> createState() => _SpinningLogoState();
}

class _SpinningLogoState extends State<_SpinningLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: const SizedBox.square(
        dimension: 105,
        child: FittedBox(child: GlanceMark()),
      ),
    );
  }
}

/// Provides the [HealthExportController] to descendant widgets (notably the
/// settings sheet's Integrations tab) without threading it through every
/// constructor.
class HealthExportScope extends InheritedNotifier<HealthExportController> {
  const HealthExportScope({
    super.key,
    required HealthExportController controller,
    required super.child,
  }) : super(notifier: controller);

  static HealthExportController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<HealthExportScope>();
    assert(scope != null, 'No HealthExportScope found in context');
    return scope!.notifier!;
  }
}

/// Shares one prepared sensor file through the platform share sheet.
///
/// The callback is injectable so tests can verify the exact native payload.
typedef ArchivedSensorShareAction = Future<void> Function(ShareParams params);

class _ArchivedSensorShareScope extends InheritedWidget {
  const _ArchivedSensorShareScope({
    required this.share,
    required this.journal,
    required super.child,
  });

  final ArchivedSensorShareAction share;
  final JournalController? journal;

  static _ArchivedSensorShareScope of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_ArchivedSensorShareScope>();
    assert(scope != null, 'No archived-sensor share scope found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(_ArchivedSensorShareScope oldWidget) =>
      share != oldWidget.share || journal != oldWidget.journal;
}

Future<void> _shareArchivedSensorFile(ShareParams params) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    final files = params.files;
    final subject = params.subject ?? params.title;
    if (files == null || files.length != 1 || files.single.path.isEmpty) {
      throw ArgumentError(
        'iOS sensor export requires one prepared file.',
      );
    }
    if (subject == null || subject.isEmpty) {
      throw ArgumentError('iOS sensor export requires a share title.');
    }
    await const IosExportShare().shareFile(
      filePath: files.single.path,
      subject: subject,
      sharePositionOrigin: params.sharePositionOrigin,
    );
    return;
  }
  await SharePlus.instance.share(params);
}

/// Builds a one-attachment native share request.
///
/// In particular, this intentionally omits `text`: share_plus represents that
/// as a second iOS activity item, which Files can save as an extra text file.
ShareParams buildArchivedSensorShareParams({
  required XFile file,
  required String filename,
  required String localizedTitle,
  Rect? sharePositionOrigin,
}) => ShareParams(
  title: localizedTitle,
  subject: localizedTitle,
  files: <XFile>[file],
  fileNameOverrides: <String>[filename],
  mailToFallbackEnabled: false,
  sharePositionOrigin: sharePositionOrigin,
);

class OpenGlucoseApp extends StatefulWidget {
  const OpenGlucoseApp({
    super.key,
    required this.controller,
    required this.healthExport,
    required this.preferences,
    this.languageController,
    this.messageController,
    this.archivedSensorShareAction,
    this.chartReader,
    this.journal,
  });

  final CgmAppController controller;
  final HealthExportController healthExport;
  final SharedPreferences preferences;
  final AppLanguageController? languageController;
  final HealthChartReader? chartReader;
  final JournalController? journal;

  /// Optional contextual-messaging engine. When null (e.g. in some tests) the
  /// dashboard simply renders no message host.
  final MessageController? messageController;

  /// Optional share-sheet seam used by export integration tests.
  final ArchivedSensorShareAction? archivedSensorShareAction;

  @override
  State<OpenGlucoseApp> createState() => _OpenGlucoseAppState();
}

class _OpenGlucoseAppState extends State<OpenGlucoseApp> {
  late final AppLanguageController _languageController =
      widget.languageController ??
      AppLanguageController(preferences: widget.preferences);
  late final _design = DesignController(widget.preferences);
  late final _experiments = ExperimentPreferences(widget.preferences);
  // Settings and the dashboard use one live journal. Demo data stays local
  // to the sample dashboard and cannot appear in a real export.
  late final JournalController? _journal;
  late final bool _ownsJournal;
  late final FastingController _fasting = FastingController(widget.preferences);
  // The Mac menu bar outlives the window. A temporary key belongs to this
  // app session, never to a route, static variable or preferences file.
  late final _aiStore =
      shouldDisableMacosSecureStorage(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
      )
      ? AiSettingsStore.session(preferences: widget.preferences)
      : AiSettingsStore(preferences: widget.preferences);
  late final _healthChart = HealthChartController(
    preferences: widget.preferences,
    readsAllowed: !widget.controller.isMockDriver,
    reader: widget.chartReader,
  );
  late final _watch = WearGlucoseController(
    preferences: widget.preferences,
    controller: widget.controller,
    chart: _healthChart,
  );
  late final bool _ownsLanguageController = widget.languageController == null;

  @override
  void initState() {
    super.initState();
    _ownsJournal = widget.journal == null;
    _journal = widget.controller.isMockDriver
        ? null
        : widget.journal ?? JournalController();
    _healthChart.initialize();
    _watch.initialize();
    _languageController.addListener(_syncLiveSurfaceLanguage);
    _syncLiveSurfaceLanguage();
  }

  void _syncLiveSurfaceLanguage() {
    unawaited(
      widget.controller.updateAppLanguage(_languageController.resolvedLanguage),
    );
  }

  @override
  void dispose() {
    _aiStore.dispose();
    _watch.dispose();
    _healthChart.dispose();
    if (_ownsJournal) _journal?.dispose();
    _design.dispose();
    _experiments.dispose();
    _fasting.dispose();
    _languageController.removeListener(_syncLiveSurfaceLanguage);
    if (_ownsLanguageController) {
      _languageController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FastingScope(
      controller: _fasting,
      child: DesignScope(
        controller: _design,
        child: AnimatedBuilder(
          animation: Listenable.merge([_languageController, _design]),
          builder: (context, _) => AppLanguageScope(
            controller: _languageController,
            child: _ArchivedSensorShareScope(
              journal: _journal,
              share:
                  widget.archivedSensorShareAction ?? _shareArchivedSensorFile,
              child: HealthExportScope(
                controller: widget.healthExport,
                child: MaterialApp(
                  title: 'OpenGlucose',
                  locale: _languageController.resolvedLocale,
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  debugShowCheckedModeBanner: false,
                  theme: glanceTheme(Brightness.light),
                  darkTheme: glanceTheme(Brightness.dark),
                  themeMode: _design.value.mode,
                  builder: (context, child) {
                    final media = MediaQuery.of(context);
                    return MediaQuery(
                      data: media.copyWith(
                        textScaler: DesignTextScaler(
                          media.textScaler,
                          _design.value.size,
                        ),
                      ),
                      child: HealthChartScope(
                        controller: _healthChart,
                        child: ExperimentScope(
                          controller: _experiments,
                          child: WearGlucoseScope(
                            controller: _watch,
                            child: child!,
                          ),
                        ),
                      ),
                    );
                  },
                  // --- TASK-007 onboarding gate ---
                  // First-run only: show the skippable onboarding flow, then hand
                  // off to the existing scan/connect home. Persisted via
                  // OnboardingStore; once completed/skipped the gate falls straight
                  // through on later launches.
                  home: _OnboardingGate(
                    store: OnboardingStore(widget.preferences),
                    controller: widget.controller,
                    unit: widget.controller.displayPreferences.unit,
                    home: AndroidUpdatePrompt(
                      preferences: widget.preferences,
                      child: CgmHomePage(
                        controller: widget.controller,
                        aiStore: _aiStore,
                        messageController: widget.messageController,
                      ),
                    ),
                  ),
                  // --- end TASK-007 onboarding gate ---
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- TASK-007 onboarding gate ---
/// Chooses between first-run onboarding and the main app. Kept deliberately
/// small and self-contained so it merges cleanly with other `main.dart` edits.
class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate({
    required this.store,
    required this.controller,
    required this.unit,
    required this.home,
  });

  final OnboardingStore store;
  final CgmAppController controller;
  final GlucoseUnit unit;
  final Widget home;

  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  late bool _showOnboarding = !widget.store.isCompleted;
  bool _saving = false;

  Future<void> _continueOnMac() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.store.complete();
      if (mounted) {
        setState(() => _showOnboarding = false);
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.macosWelcomeSaveFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_showOnboarding) {
      return widget.home;
    }
    if (shouldShowMacosPreviewNotice(
      platform: defaultTargetPlatform,
      isWeb: kIsWeb,
    )) {
      return MacosPreviewWelcome(
        onExploreSample: _saving
            ? null
            : () => _openSampleDashboard(
                context,
                widget.controller.displayPreferences,
              ),
        onContinue: _saving ? null : _continueOnMac,
      );
    }
    return OnboardingFlow(
      store: widget.store,
      unit: widget.unit,
      onFinished: () {
        widget.controller.reloadDisplayPreferences();
        setState(() => _showOnboarding = false);
      },
    );
  }
}
// --- end TASK-007 onboarding gate ---

Future<void> _openSampleDashboard(
  BuildContext context,
  DisplayPreferences preferences,
) async {
  // The real dashboard stays mounted under the sample route.
  final chart = HealthChartScope.maybeOf(context);
  chart?.setSampleMode(sample: true);
  try {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SampleDashboardScreen(preferences: preferences),
      ),
    );
  } finally {
    chart?.setSampleMode(sample: false);
  }
}

class CgmHomePage extends StatefulWidget {
  const CgmHomePage({
    super.key,
    required this.controller,
    required this.aiStore,
    this.messageController,
  });

  final CgmAppController controller;
  final AiSettingsStore aiStore;
  final MessageController? messageController;

  @override
  State<CgmHomePage> createState() => _CgmHomePageState();
}

class _CgmHomePageState extends State<CgmHomePage> with WidgetsBindingObserver {
  static const _foregroundFreshnessInterval = Duration(seconds: 45);

  Timer? _freshnessTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateFreshnessTimer(WidgetsBinding.instance.lifecycleState);
  }

  void _updateFreshnessTimer(AppLifecycleState? state) {
    // A hidden Mac window still serves the menu bar. A transient inactive
    // state (e.g. a permission sheet) leaves the current timer unchanged.
    if (state == AppLifecycleState.inactive) return;
    final menuBar = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
    if (state == AppLifecycleState.detached ||
        state == AppLifecycleState.paused ||
        (state == AppLifecycleState.hidden && !menuBar)) {
      _freshnessTimer?.cancel();
      _freshnessTimer = null;
      return;
    }
    _freshnessTimer ??= Timer.periodic(_foregroundFreshnessInterval, (_) {
      unawaited(widget.controller.ensureFreshData());
    });
  }

  @override
  void dispose() {
    _freshnessTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _updateFreshnessTimer(state);
    if (state != AppLifecycleState.resumed) {
      return;
    }
    unawaited(widget.controller.ensureFreshData(force: true));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final snapshot = widget.controller.snapshot;
        // Contextual-messaging bridge: recompute which messages are relevant
        // from the latest app state on every controller change. Deferred to
        // post-frame so it never triggers a rebuild during this build pass.
        final messageController = widget.messageController;
        if (messageController != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            messageController.updateContext(
              buildMessageContext(widget.controller),
            );
          });
        }
        final controller = widget.controller;
        final history = snapshot == null
            ? controller.allHistoricalReadings
            : controller.visibleHistory;
        return Scaffold(
          body: SafeArea(
            child: GlanceDashboard(
              sample: controller.isMockDriver,
              journal: context
                  .getInheritedWidgetOfExactType<_ArchivedSensorShareScope>()
                  ?.journal,
              preferences: controller.displayPreferences,
              readings: history,
              loadTrendReadings:
                  snapshot != null &&
                      (controller.hasArchivedHistory || controller.isMockDriver)
                  ? controller.readingsForTrends
                  : null,
              latest: controller.dashboardReading,
              snapshot: snapshot,
              scan: snapshot == null
                  ? (layout) => _ScanView(
                      controller: controller,
                      layout: layout,
                      onSettings: () =>
                          _showSettings(context, controller, widget.aiStore),
                    )
                  : null,
              onSettings: () =>
                  _showSettings(context, controller, widget.aiStore),
              onEditRange: () => _showDisplaySettings(context, controller),
              onRefresh: controller.sync,
              onDemo: controller.isMockDriver
                  ? () => _showDemoScenarios(context, controller)
                  : null,
              feedback: snapshot == null
                  ? null
                  : _DashboardFeedback(
                      controller: controller,
                      snapshot: snapshot,
                    ),
              messages: messageController == null
                  ? null
                  : MessageHost(
                      controller: messageController,
                      padding: const EdgeInsets.only(top: 16),
                      messageTextResolver: localizedCatalogMessageText,
                    ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _showDemoScenarios(
  BuildContext context,
  CgmAppController controller,
) async {
  if (!controller.isMockDriver) return;
  final scenario = await showModalBottomSheet<MockScenario>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ListView(
      shrinkWrap: true,
      children: [
        for (final option in MockScenario.values)
          ListTile(
            title: Text(_mockScenarioLabel(context, option)),
            trailing: controller.mockScenario == option
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () => Navigator.pop(context, option),
          ),
      ],
    ),
  );
  if (context.mounted && scenario != null && controller.isMockDriver) {
    controller.applyMockScenario(scenario);
  }
}

/// Preserve the correct result when signal strength reorders the scan list.
/// Keep native identifiers out of widget descriptions.
class _SensorCandidateKey extends ValueKey<(String, String)> {
  _SensorCandidateKey(DiscoveredSensor sensor)
    : super((sensor.driverId, sensor.deviceId));

  @override
  String toString() => 'Nearby sensor';
}

class _ScanView extends StatelessWidget {
  const _ScanView({
    required this.controller,
    required this.layout,
    required this.onSettings,
  });

  final CgmAppController controller;
  final GlanceLayout layout;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final archivedSensors = controller.archivedSensors;
    final found = controller.sensors;
    // Keep the most useful actions first. Signal strength never selects a device.
    final live = found
        .where(
          (s) =>
              controller.betaFamilyFor(s) == null &&
              (!controller.unavailableNow(s) ||
                  controller.sensorHasInterruptedTransfer(s)),
        )
        .toList();
    final sensors = [
      ...live,
      ...found.where(
        (s) =>
            controller.betaFamilyFor(s) != null &&
            !controller.unavailableNow(s),
      ),
    ];
    final checking = controller.checkingBetaSensor;
    final searching = controller.scanning;
    final showResults =
        sensors.isNotEmpty || searching || controller.hasCompletedScan;
    final failed = controller.scanFailed;
    final showSample = controller.allHistoricalReadings.isEmpty;
    final phone = layout == GlanceLayout.phone;
    final inactiveMessage = switch (archivedSensors.firstOrNull?.reason) {
      SensorArchiveReason.expired => l10n.inactiveSensorExpired,
      SensorArchiveReason.replaced => l10n.inactiveSensorReplaced,
      SensorArchiveReason.disconnected => l10n.inactiveSensorDisconnected,
      null => l10n.scanReadyHint,
    };
    final start = searching || checking
        ? null
        : () => unawaited(controller.scan());
    final guide = TextButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => GlanceSettingsPage(
            title: context.l10n.sensorCompatibility,
            child: SensorCompatibilityPane(sample: controller.isMockDriver),
          ),
        ),
      ),
      icon: const Icon(Icons.fact_check_outlined, size: 19),
      label: Text(l10n.sensorCompatibility),
    );
    final secondary = Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        guide,
        if (showSample)
          TextButton.icon(
            key: const ValueKey('sampleDashboardButton'),
            onPressed: () =>
                _openSampleDashboard(context, controller.displayPreferences),
            icon: const Icon(Icons.visibility_outlined, size: 19),
            label: Text(l10n.exploreSampleData),
          ),
      ],
    );
    final hint = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.4,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (phone)
                      Row(
                        children: [
                          const ExcludeSemantics(child: GlanceMark()),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.appTitle,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.settings,
                            onPressed: onSettings,
                            icon: const Icon(Icons.settings_outlined),
                          ),
                        ],
                      ),
                    if (showResults) ...[
                      SizedBox(height: phone ? 14 : 6),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.nearbySensors,
                              style: theme.textTheme.headlineSmall,
                            ),
                          ),
                          if (!failed)
                            TextButton.icon(
                              key: const ValueKey('scanSensorsButton'),
                              onPressed: start,
                              icon: searching
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 19),
                              label: Text(
                                searching ? l10n.scanning : l10n.scanAgain,
                              ),
                            ),
                        ],
                      ),
                      if (searching || sensors.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            !searching &&
                                    !failed &&
                                    sensors.length > 1 &&
                                    live.any(
                                      (s) =>
                                          controller.scanSelection(s) ==
                                          ScanSelection.direct,
                                    )
                                ? l10n.scanMatchHint
                                : l10n.sensorsFound(sensors.length),
                            style: hint,
                          ),
                        ),
                      ],
                    ] else if (!failed) ...[
                      SizedBox(height: archivedSensors.isEmpty ? 36 : 10),
                      if (archivedSensors.isEmpty) ...[
                        const Center(child: SensorMark(size: 80)),
                        const SizedBox(height: 20),
                      ],
                      Text(
                        l10n.connectSensor,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        inactiveMessage,
                        textAlign: TextAlign.center,
                        style: hint,
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: FilledButton.icon(
                          key: const ValueKey('scanSensorsButton'),
                          onPressed: start,
                          icon: const Icon(Icons.bluetooth_searching_rounded),
                          label: Text(l10n.findMySensor),
                        ),
                      ),
                      if (!controller.isMockDriver)
                        SensorSetupTools(controller: controller),
                      const SizedBox(height: 10),
                      secondary,
                    ],
                    if (controller.lastError != null &&
                        controller.scanFailure == null) ...[
                      const SizedBox(height: 16),
                      Text(
                        controller.lastError!,
                        style: hint?.copyWith(color: theme.colorScheme.error),
                      ),
                      if (failed) ...[
                        const ConnectionDiagnosticsButton(
                          ConnectionDiagnostics.scan(BleFailureKind.unexpected),
                        ),
                        Center(
                          child: FilledButton.icon(
                            key: const ValueKey('scanSensorsButton'),
                            onPressed: start,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(l10n.tryAgain),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            if (sensors.isNotEmpty &&
                !searching &&
                controller.scanFailure != null)
              SliverToBoxAdapter(
                child: _ScanFailureBanner(controller: controller),
              ),
            if (sensors.isEmpty && !searching && controller.scanFailure != null)
              SliverToBoxAdapter(
                child: _ScanFailureState(controller: controller),
              )
            else if (sensors.isEmpty && controller.hasCompletedScan)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 48,
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.bluetooth_searching_rounded, size: 42),
                      const SizedBox(height: 16),
                      Text(
                        controller.scanHasConflicts
                            ? l10n.sensorAmbiguous
                            : found.isNotEmpty
                            ? l10n.sensorUnavailableNow
                            : l10n.noSensorsFound,
                        textAlign: TextAlign.center,
                        style: hint,
                      ),
                    ],
                  ),
                ),
              )
            else if (sensors.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                sliver: SliverList.separated(
                  itemCount: sensors.length,
                  findItemIndexCallback: (key) {
                    if (key is! _SensorCandidateKey) return null;
                    final index = sensors.indexWhere(
                      (sensor) =>
                          key.value == (sensor.driverId, sensor.deviceId),
                    );
                    return index < 0 ? null : index;
                  },
                  itemBuilder: (context, index) {
                    final sensor = sensors[index];
                    final family = controller.betaFamilyFor(sensor);
                    if (family != null) {
                      return Column(
                        key: _SensorCandidateKey(sensor),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (index == live.length && live.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 14,
                                bottom: 12,
                              ),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  l10n.scanOtherDevices,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ),
                          BetaSensorCard(
                            family: family,
                            rssi: sensor.rssi,
                            busy: checking || searching,
                            multipleNearby: sensors.any(
                              (other) =>
                                  other.deviceId != sensor.deviceId &&
                                  controller.betaFamilyFor(other) == family,
                            ),
                            onCheck: (confirm) => controller.checkBetaSensor(
                              sensor,
                              confirm: confirm,
                            ),
                          ),
                        ],
                      );
                    }
                    final suffix = controller.serialSuffix(sensor);
                    final selection = controller.scanSelection(sensor);
                    final canSelect = selection == ScanSelection.direct;
                    final title = controller.isMockDriver
                        ? sensor.displayName
                        : controller.scanFamilyName(sensor) ?? l10n.sensor;
                    final interrupted = controller.sensorHasInterruptedTransfer(
                      sensor,
                    );
                    final canReview = controller
                        .canAcknowledgeInterruptedSensorTransfer(sensor);
                    return NearbySensorCard(
                      key: _SensorCandidateKey(sensor),
                      title: title,
                      rssi: sensor.rssi,
                      serial: controller.scanSerial(sensor),
                      detail: switch (controller.recognition(sensor)) {
                        SensorRecognition.paired => l10n.sensorLocalPair,
                        SensorRecognition.connected =>
                          l10n.sensorLocalConnection,
                        SensorRecognition.previous => l10n.sensorKnown,
                        null when controller.isMockDriver =>
                          l10n.sampleDataNotSensor,
                        null when suffix == null => l10n.sensorUnknownSerial,
                        null => null,
                      },
                      feedback: interrupted && !canReview
                          ? l10n.interruptedMoveUnknown
                          : selection == ScanSelection.ambiguous &&
                                !controller.scanHasConflicts &&
                                suffix != null
                          ? l10n.sensorMatchOptions
                          : selection == ScanSelection.ambiguous
                          ? l10n.sensorAmbiguous
                          : null,
                      error: interrupted && !canReview,
                      action: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (interrupted)
                            OutlinedButton(
                              key: const ValueKey('resolveInterruptedMove'),
                              onPressed: canReview && canSelect
                                  ? () => unawaited(
                                      _confirmInterruptedSensorTransferRecovery(
                                        context,
                                        controller,
                                        sensor,
                                      ),
                                    )
                                  : null,
                              child: Text(
                                canReview
                                    ? l10n.reviewMove
                                    : l10n.moveNeedsSupport,
                              ),
                            ),
                          FilledButton(
                            key: const ValueKey('connectButton'),
                            onPressed: canSelect && !interrupted
                                ? () async {
                                    final started = await controller
                                        .connectScannedSensor(sensor);
                                    if (!started && context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(l10n.sensorScanExpired),
                                        ),
                                      );
                                    }
                                  }
                                : null,
                            child: Text(
                              l10n.connect,
                              semanticsLabel: suffix == null
                                  ? null
                                  : '${l10n.connect} · $title · $suffix',
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                ),
              ),
            if ((showResults || failed) && !searching)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      if (!controller.isMockDriver)
                        SensorSetupTools(controller: controller),
                      secondary,
                    ],
                  ),
                ),
              ),
            if (shouldShowMacosPreviewNotice(
              platform: defaultTargetPlatform,
              isWeb: kIsWeb,
            ))
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: MacosPreviewNotice(),
                ),
              ),
            if (archivedSensors.isNotEmpty)
              SliverToBoxAdapter(
                child: _HistoricalOverviewCard(controller: controller),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }
}

Future<void> _confirmInterruptedSensorTransferRecovery(
  BuildContext context,
  CgmAppController controller,
  DiscoveredSensor sensor,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 540),
      scrollable: true,
      title: Text(context.l10n.reviewInterruptedSensorMove),
      content: Text(context.l10n.interruptedSensorMoveReview),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('confirmInterruptedMoveRecovery'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(context.l10n.checkedBluetooth),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  try {
    await controller.acknowledgeInterruptedSensorTransfer(sensor);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            controller.lastError ??
                context.l10n.interruptedSensorMoveCouldNotClear,
          ),
        ),
      );
    }
  }
}

class _ScanFailureState extends StatelessWidget {
  const _ScanFailureState({required this.controller});

  final CgmAppController controller;

  @override
  Widget build(BuildContext context) {
    final failure = controller.scanFailure!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 16, 28, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.bluetooth_disabled_rounded,
              size: 48,
            ),
            const SizedBox(height: 14),
            Text(
              _scanFailureTitle(context, failure),
              key: const ValueKey<String>('sensorScanFailureTitle'),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              controller.scanFailureMessage ?? context.l10n.scanSensorHelp,
              key: const ValueKey<String>('sensorScanFailureMessage'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const ValueKey<String>('retrySensorScanButton'),
              onPressed: controller.scanning || controller.checkingBetaSensor
                  ? null
                  : () => unawaited(controller.scan()),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.l10n.tryAgain),
            ),
            ConnectionDiagnosticsButton(
              ConnectionDiagnostics.scan(failure.kind),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanFailureBanner extends StatelessWidget {
  const _ScanFailureBanner({required this.controller});

  final CgmAppController controller;

  @override
  Widget build(BuildContext context) {
    final failure = controller.scanFailure!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Card(
        key: const ValueKey<String>('sensorScanInlineFailure'),
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.bluetooth_disabled_rounded,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _scanFailureTitle(context, failure),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                controller.scanFailureMessage ??
                    context.l10n.scanSensorHelpShort,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('retryPartialSensorScanButton'),
                onPressed: controller.scanning || controller.checkingBetaSensor
                    ? null
                    : () => unawaited(controller.scan()),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.l10n.scanAgain),
              ),
              ConnectionDiagnosticsButton(
                ConnectionDiagnostics.scan(failure.kind),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _scanFailureTitle(
  BuildContext context,
  BleFailure failure,
) => switch (failure.kind) {
  BleFailureKind.bluetoothOff => context.l10n.bluetoothOffTitle,
  BleFailureKind.permissionRequired => context.l10n.bluetoothPermissionTitle,
  BleFailureKind.bluetoothUnavailable => context.l10n.bluetoothUnavailableTitle,
  _ => context.l10n.scanSensorsFailedTitle,
};

WeeklyRecapScreen _archivedRecap(
  BuildContext context,
  List<CgmReading> readings,
  DisplayPreferences preferences,
  DateTime? anchor,
) {
  final now = anchor ?? DateTime.now();
  return WeeklyRecapScreen(
    readings: trendReadings(readings, preferences, now),
    preferences: preferences,
    isAdjusted: preferences.adjusted,
    showRangeColors: DesignScope.of(context).showRangeColors,
    now: now,
  );
}

class _HistoricalOverviewCard extends StatelessWidget {
  const _HistoricalOverviewCard({required this.controller});

  final CgmAppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final readings = controller.allHistoricalReadings;
    final timestampedReadings = readings
        .where((reading) => reading.recordedAt != null)
        .toList(growable: false);
    final first = timestampedReadings.isEmpty
        ? null
        : timestampedReadings.first.recordedAt;
    final latest = timestampedReadings.isEmpty
        ? null
        : timestampedReadings.last.recordedAt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Card(
        key: const ValueKey<String>('historicalOverviewCard'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.history_rounded),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.yourGlucoseHistory,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                <String>[
                  l10n.archivedSensorsCount(controller.archivedSensors.length),
                  l10n.readingCount(readings.length),
                  if (latest != null)
                    l10n.lastAt(_localizedShortDateTime(context, latest)),
                ].join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (timestampedReadings.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  key: const ValueKey<String>('historicalTimestampSummary'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: <Widget>[
                      _KeyValueRow(
                        label: l10n.firstReading,
                        value: _localizedDateTime(context, first!),
                      ),
                      _KeyValueRow(
                        label: l10n.latestReading,
                        value: _localizedDateTime(context, latest!),
                      ),
                      _KeyValueRow(
                        label: l10n.storedSessions,
                        value: '${controller.archivedSensors.length}',
                      ),
                      Text(
                        l10n.historySessionSeparation,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => _archivedRecap(
                          context,
                          readings,
                          controller.displayPreferences,
                          latest,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.insights_rounded),
                    label: Text(l10n.viewWeeklyRecap),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardFeedback extends StatelessWidget {
  const _DashboardFeedback({required this.controller, required this.snapshot});
  final CgmAppController controller;
  final CgmSessionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final error = primaryErrorTextForSnapshot(
      snapshot,
      language: context.appLanguage,
    );
    final supportCode =
        kOgPrivateSupport && shouldOfferPrivateBleSupportCode(snapshot)
        ? privateBleSupportCodeForSnapshot(snapshot)
        : null;
    final stopped =
        snapshot.stage == CgmSyncStage.error ||
        snapshot.stage == CgmSyncStage.disconnected;
    final requiresAction = stopped && controller.connectionRequiresUserAction;
    final details = requiresAction || error != null
        ? ConnectionDiagnostics.fromSnapshot(snapshot)
        : null;
    if (error == null &&
        supportCode == null &&
        !requiresAction &&
        details == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          if (error != null)
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (requiresAction)
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  key: const ValueKey('retryBleSetupButton'),
                  onPressed: () => unawaited(controller.retryConnection()),
                  child: Text(
                    error == null
                        ? context.l10n.connect
                        : context.l10n.tryAgain,
                  ),
                ),
                OutlinedButton(
                  key: const ValueKey('chooseAnotherSensorButton'),
                  onPressed: () => unawaited(
                    confirmSensorDisconnect(
                      context,
                      controller,
                      chooseAnother: true,
                    ),
                  ),
                  child: Text(context.l10n.chooseAnotherSensor),
                ),
              ],
            ),
          if (details != null) ConnectionDiagnosticsButton(details),
          if (supportCode != null)
            OutlinedButton.icon(
              key: const ValueKey('copyBleSupportCodeButton'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: supportCode));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(context.l10n.supportCodeCopied)),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded),
              label: Text(context.l10n.copySupportCode),
            ),
        ],
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final effectiveValue = value.isEmpty ? '--' : value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(child: Text(effectiveValue)),
        ],
      ),
    );
  }
}

String _localizedDateTime(BuildContext context, DateTime value) {
  final locale = context.l10n.localeName;
  return DateFormat.yMMMd(locale).add_Hm().format(value.toLocal());
}

String _localizedShortDateTime(BuildContext context, DateTime? value) {
  if (value == null) {
    return '--';
  }
  final locale = context.l10n.localeName;
  return DateFormat.MMMd(locale).add_Hm().format(value.toLocal());
}

Future<bool?> _showSettings(
  BuildContext context,
  CgmAppController controller,
  AiSettingsStore aiStore,
) async {
  final capabilities = controller.snapshot?.capabilities;
  if (capabilities?.supportsDiagnostics ?? false) {
    unawaited(controller.refreshDiagnostics());
  }
  if (capabilities?.supportsCalibration ?? false) {
    unawaited(controller.loadCalibrations());
  }
  final healthExport = HealthExportScope.of(context);
  final working = controller.displayPreferences;
  final scaleController = TextEditingController(
    text: context.localizeDecimal(working.calibrationScale.toStringAsFixed(2)),
  );
  final offsetController = TextEditingController(
    text: context.localizeDecimal(working.calibrationOffset.toStringAsFixed(1)),
  );
  final cropController = TextEditingController(
    text: working.cropFirstSamples.toString(),
  );
  // Keep the export in progress when rotation changes the column layout.
  final sensorGroupKey = GlobalKey();
  final shouldConnect = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final snapshot = controller.snapshot;
            final logs = controller.logs;
            final diagnostics =
                snapshot?.diagnostics ?? const <CgmDiagnosticItem>[];
            final calibrations =
                snapshot?.calibrations ?? const <CgmCalibrationEntry>[];

            return GlanceSettingsPage(
              title: context.l10n.settings,
              overview: true,
              child: CustomScrollView(
                slivers: <Widget>[
                  SliverToBoxAdapter(
                    child: _SettingsOverview(
                      sensorGroupKey: sensorGroupKey,
                      controller: controller,
                      aiStore: aiStore,
                      healthExport: healthExport,
                      developerPane: snapshot == null
                          ? null
                          : _buildDeveloperSettingsPane(
                              context: context,
                              controller: controller,
                              snapshot: snapshot,
                              diagnostics: diagnostics,
                              calibrations: calibrations,
                              logs: logs,
                              scaleController: scaleController,
                              offsetController: offsetController,
                              cropController: cropController,
                              onScenarioChanged: (scenario) {
                                controller.applyMockScenario(scenario);
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
  scaleController.dispose();
  offsetController.dispose();
  cropController.dispose();
  return shouldConnect;
}

class _SettingsOverview extends StatelessWidget {
  const _SettingsOverview({
    required this.sensorGroupKey,
    required this.controller,
    required this.aiStore,
    required this.healthExport,
    this.developerPane,
  });

  final Key sensorGroupKey;
  final CgmAppController controller;
  final AiSettingsStore aiStore;
  final HealthExportController healthExport;
  final Widget? developerPane;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final archivedCount = controller.archivedSensors.length;
    final chart = HealthChartScope.maybeOf(context);
    final healthConnect =
        chart != null &&
        chart.isSupported &&
        chart.source == DataSource.healthConnect;
    final showHealth =
        healthExport.isSupported || (chart?.isSupported ?? false);
    final prefs = controller.displayPreferences;
    final design = DesignScope.of(context);
    final snapshot = controller.snapshot;
    final sensor = GlanceSettingsGroup(
      key: sensorGroupKey,
      label: l10n.sensor,
      children: [
        if (snapshot != null)
          _SettingsDestination(
            icon: Icons.sensors_rounded,
            title: l10n.currentSensor,
            value: sensorLifeText(snapshot, language: context.appLanguage),
            listenable: controller,
            builder: (context) {
              final current = controller.snapshot;
              return PopScope<void>(
                canPop: !controller.bondTransferInFlight,
                child: current != null
                    ? _buildSensorSettingsPane(context, controller, current)
                    // An Apple release keeps its marker while the Bluetooth
                    // checklist is open. Only show recovery for a real error.
                    : controller.transferCleanupFailed &&
                          controller.sensorHasInterruptedTransfer(
                            snapshot.sensor,
                          ) &&
                          !controller.bondTransferInFlight
                    ? _pendingMoveCleanup(context, controller, snapshot.sensor)
                    : const _InactiveSensorSettingsPane(),
              );
            },
          )
        else
          GlanceSettingsRow(
            icon: Icons.add_circle_outline_rounded,
            title: l10n.connectSensor,
            value: l10n.noActiveSensor,
            onTap: () => Navigator.of(context).pop(true),
          ),
        ?_currentSensorExport(controller, snapshot, shortcut: true),
        _SettingsDestination(
          icon: Icons.archive_outlined,
          title: l10n.sensorArchive,
          value: archivedCount.toString(),
          listenable: controller,
          builder: (_) => _SensorArchivePane(controller: controller),
        ),
        _SettingsDestination(
          icon: Icons.fact_check_outlined,
          title: l10n.sensorCompatibility,
          builder: (_) => SensorCompatibilityPane(
            sample: controller.isMockDriver,
          ),
        ),
      ],
    );
    final preferences = GlanceSettingsGroup(
      label: l10n.preferencesSection,
      children: [
        GlanceSettingsRow(
          icon: Icons.show_chart_rounded,
          title: l10n.glucoseAndDisplay,
          value:
              '${context.localizeDecimal(prefs.targetLabel)} ${prefs.unit.label}',
          onTap: () => _showDisplaySettings(context, controller),
        ),
        _SettingsDestination(
          icon: Icons.contrast_rounded,
          title: l10n.glanceDesign,
          value:
              '${switch (design.size) {
                DesignTextSize.standard => l10n.glanceStandard,
                DesignTextSize.large => l10n.glanceLarge,
                DesignTextSize.larger => l10n.glanceLarger,
              }} · ${l10n.timeframeHoursShort(design.hours)}',
          builder: (_) => const DesignPane(),
        ),
        fastingSettingsRow(
          context,
          limit:
              '${context.localizeDecimal(prefs.targetHighLabel)} ${prefs.unit.label}',
        ),
        _SettingsDestination(
          icon: Icons.language_rounded,
          title: l10n.language,
          routeTitle: (context) => context.l10n.language,
          value: _appLanguageName(
            context,
            AppLanguageScope.of(context).resolvedLanguage,
          ),
          builder: (_) => const _AppLanguagePane(),
        ),
        const ExperimentSwitch(inSettings: true),
      ],
    );
    final privacy = _SettingsDestination(
      icon: Icons.shield_outlined,
      title: l10n.privacyAndData,
      builder: (_) => _PrivacyDataPane(controller: controller),
    );
    final data = GlanceSettingsGroup(
      label: l10n.dataAndIntegrationsSection,
      children: [
        if (showHealth)
          _SettingsDestination(
            icon: Icons.favorite_outline_rounded,
            title: healthConnect ? l10n.healthConnect : l10n.appleHealth,
            builder: (_) => IntegrationsSettingsPane(
              healthExport: healthExport,
              controller: controller,
            ),
          ),
        _SettingsDestination(
          icon: Icons.auto_awesome_outlined,
          title: l10n.aiAndModels,
          builder: (_) => AiSettingsPane(
            store: aiStore,
            recentReadings: aiSummaryReadings(
              controller.allHistoricalReadings,
              controller.displayPreferences,
              DateTime.now(),
            ),
            unit: controller.displayPreferences.unit,
            bounds: controller.displayPreferences.targetRange,
          ),
        ),
        privacy,
      ],
    );
    final app = GlanceSettingsGroup(
      label: l10n.appSection,
      children: [
        _SettingsDestination(
          icon: Icons.info_outline_rounded,
          title: l10n.aboutOpenGlucose,
          value: appBuildLabel,
          builder: (_) => const _AboutPane(),
        ),
        if ((kDebugMode || controller.isMockDriver) && developerPane != null)
          _SettingsDestination(
            icon: Icons.developer_mode_rounded,
            title: l10n.advanced,
            builder: (_) => developerPane!,
          ),
      ],
    );
    return LayoutBuilder(
      key: const ValueKey<String>('settingsOverview'),
      builder: (context, box) {
        final wide =
            box.maxWidth >= 740 &&
            MediaQuery.textScalerOf(context).scale(16) <= 20;
        final inset = wide ? 32.0 : 18.0;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1000 : 640),
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, 8, inset, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    Row(
                      key: const ValueKey('settingsColumns'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              sensor,
                              const SizedBox(height: 26),
                              preferences,
                            ],
                          ),
                        ),
                        const SizedBox(width: 52),
                        Expanded(
                          child: Column(
                            children: [
                              data,
                              const SizedBox(height: 26),
                              app,
                              const AndroidUpdateRow(),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    sensor,
                    const SizedBox(height: 20),
                    preferences,
                    const SizedBox(height: 20),
                    data,
                    const SizedBox(height: 20),
                    app,
                    const AndroidUpdateRow(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _appLanguageName(BuildContext context, AppLanguage language) {
  return switch (language) {
    AppLanguage.english => context.l10n.languageEnglish,
    AppLanguage.simplifiedChinese => context.l10n.languageSimplifiedChinese,
    AppLanguage.spanish => context.l10n.languageSpanish,
    AppLanguage.german => context.l10n.languageGerman,
    AppLanguage.french => context.l10n.languageFrench,
  };
}

class _AppLanguagePane extends StatelessWidget {
  const _AppLanguagePane();

  @override
  Widget build(BuildContext context) {
    final controller = AppLanguageScope.of(context);
    final l10n = context.l10n;

    Widget choice(String key, AppLanguagePreference preference, String native) {
      final translated = _appLanguageName(context, preference.language!);
      return RadioListTile<AppLanguagePreference>(
        key: ValueKey<String>('appLanguage$key'),
        value: preference,
        title: Text(native),
        subtitle: translated == native ? null : Text(translated),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: <Widget>[
          Text(
            l10n.appLanguage,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.languageChangeDescription,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: RadioGroup<AppLanguagePreference>(
              groupValue: controller.preference,
              onChanged: (value) {
                if (value != null) {
                  unawaited(controller.setPreference(value));
                }
              },
              child: Column(
                children: <Widget>[
                  RadioListTile<AppLanguagePreference>(
                    key: const ValueKey<String>('appLanguageSystem'),
                    value: AppLanguagePreference.system,
                    title: Text(l10n.languageSystem),
                    subtitle: Text(
                      '${l10n.languageSystemDescription}\n'
                      '${l10n.languageCurrent(_appLanguageName(context, controller.resolvedLanguage))}',
                    ),
                  ),
                  const Divider(height: 1),
                  choice('English', AppLanguagePreference.english, 'English'),
                  const Divider(height: 1),
                  choice(
                    'Chinese',
                    AppLanguagePreference.simplifiedChinese,
                    l10n.languageSimplifiedChineseNative,
                  ),
                  const Divider(height: 1),
                  choice('Spanish', AppLanguagePreference.spanish, 'Español'),
                  const Divider(height: 1),
                  choice('German', AppLanguagePreference.german, 'Deutsch'),
                  const Divider(height: 1),
                  choice('French', AppLanguagePreference.french, 'Français'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsDestination extends StatelessWidget {
  const _SettingsDestination({
    required this.icon,
    required this.title,
    required this.builder,
    this.value,
    this.routeTitle,
    this.listenable,
  });

  final IconData icon;
  final String title;
  final String? value;
  final WidgetBuilder builder;
  final String Function(BuildContext)? routeTitle;
  final Listenable? listenable;

  @override
  Widget build(BuildContext context) {
    return GlanceSettingsRow(
      icon: icon,
      title: title,
      value: value,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (routeContext) => GlanceSettingsPage(
            title: routeTitle?.call(routeContext) ?? title,
            child: listenable == null
                ? builder(routeContext)
                : AnimatedBuilder(
                    animation: listenable!,
                    builder: (context, _) => builder(context),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 20,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

/// The selection may already be archived when clearing its move marker fails.
/// Keep a local recovery path here without reconnecting to the sensor.
Widget _pendingMoveCleanup(
  BuildContext context,
  CgmAppController controller,
  DiscoveredSensor sensor,
) {
  final canReview = controller.canAcknowledgeInterruptedSensorTransfer(sensor);
  return ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        canReview
            ? context.l10n.interruptedSensorMoveCouldNotClear
            : context.l10n.interruptedMoveUnknown,
      ),
      if (canReview) ...[
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('reviewPendingMoveCleanup'),
          onPressed: () => unawaited(
            _confirmInterruptedSensorTransferRecovery(
              context,
              controller,
              sensor,
            ),
          ),
          child: Text(context.l10n.reviewMove),
        ),
      ],
    ],
  );
}

class _InactiveSensorSettingsPane extends StatelessWidget {
  const _InactiveSensorSettingsPane();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.sensors_off_rounded,
              size: 42,
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.sensorNoLongerActive,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.inactiveSensorSettingsDescription,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.backToSettings),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorArchivePane extends StatelessWidget {
  const _SensorArchivePane({required this.controller});

  final CgmAppController controller;

  @override
  Widget build(BuildContext context) {
    final sessions = controller.archivedSensors;
    if (sessions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            context.l10n.sensorArchiveEmpty,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final session = sessions[index];
        final date = session.endedAt ?? session.lastReadingAt;
        final displayReadingCount = controller
            .displayReadingsForArchivedSensor(session)
            .length;
        return Card(
          child: ListTile(
            minTileHeight: 76,
            leading: const _SettingsIcon(Icons.sensors_off_rounded),
            title: Text(
              session.serial.isEmpty ? session.displayName : session.serial,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              context.l10n.archiveSessionSummary(
                _archiveReasonLabel(context, session.reason),
                context.l10n.readingCount(displayReadingCount),
                date == null
                    ? ''
                    : ' · ${_localizedShortDateTime(context, date)}',
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _ArchivedSensorDetail(
                  controller: controller,
                  session: session,
                ),
              ),
            ),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
    );
  }
}

class _ArchivedSensorDetail extends StatelessWidget {
  const _ArchivedSensorDetail({
    required this.controller,
    required this.session,
  });

  final CgmAppController controller;
  final ArchivedSensorSession session;

  @override
  Widget build(BuildContext context) {
    final design = DesignScope.of(context);
    final rawReadings = controller.readingsForArchivedSensor(session);
    final readings = controller.displayReadingsForArchivedSensor(session);
    final theme = Theme.of(context);
    var recapAnchor = session.lastReadingAt;
    for (final reading in readings) {
      final recordedAt = reading.recordedAt;
      if (recordedAt != null &&
          (recapAnchor == null || recordedAt.isAfter(recapAnchor))) {
        recapAnchor = recordedAt;
      }
    }
    recapAnchor ??= session.endedAt;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.previousSensor)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          Text(
            session.serial.isEmpty ? session.displayName : session.serial,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.archiveHistoryOnly(
              _archiveReasonLabel(context, session.reason),
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  _KeyValueRow(
                    label: context.l10n.readings,
                    value: context.l10n.readingCount(readings.length),
                  ),
                  _KeyValueRow(
                    label: context.l10n.started,
                    value: session.startedAt == null
                        ? '--'
                        : _localizedDateTime(context, session.startedAt!),
                  ),
                  _KeyValueRow(
                    label: context.l10n.ended,
                    value: session.endedAt == null
                        ? '--'
                        : _localizedDateTime(context, session.endedAt!),
                  ),
                  if (session.model.isNotEmpty)
                    _KeyValueRow(
                      label: context.l10n.model,
                      value: session.model,
                    ),
                ],
              ),
            ),
          ),
          if (readings.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            if (controller.displayPreferences.adjusted)
              Text(context.l10n.trendsAdjusted),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 300,
                  child: CgmDashboardChart(
                    initialHours: design.hours,
                    showRangeBand: design.showRangeBand,
                    showRangeColors: design.showRangeColors,
                    readings: readings,
                    preferences: controller.displayPreferences,
                    historySync: const CgmHistorySyncState(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => _archivedRecap(
                    context,
                    readings,
                    controller.displayPreferences,
                    recapAnchor,
                  ),
                ),
              ),
              icon: const Icon(Icons.insights_rounded),
              label: Text(context.l10n.recapThisSensor),
            ),
          ],
          if (rawReadings.isNotEmpty) ...<Widget>[
            SizedBox(height: readings.isNotEmpty ? 10 : 16),
            _SensorExportButton(
              capture: () => SensorExportSnapshot.archived(
                session: session,
                readings: rawReadings,
              ),
              warmupMinutes:
                  session.sessionInfo?.warmupMinutes ??
                  const CgmSessionInfo().warmupMinutes,
            ),
          ],
        ],
      ),
    );
  }
}

Widget? _currentSensorExport(
  CgmAppController controller,
  CgmSessionSnapshot? snapshot, {
  bool shortcut = false,
}) {
  final generation = controller.sensorSessionGeneration;
  if (controller.isMockDriver ||
      generation == null ||
      snapshot == null ||
      snapshot.history.isEmpty) {
    return null;
  }
  return _SensorExportButton(
    shortcut: shortcut,
    capture: () => SensorExportSnapshot.active(
      readings: snapshot.history,
      startedAt: snapshot.sessionInfo.sessionStart,
    ),
    warmupMinutes: snapshot.sessionInfo.warmupMinutes,
    stillCurrent: () => controller.sensorSessionGeneration == generation,
  );
}

class _SensorExportButton extends StatefulWidget {
  const _SensorExportButton({
    required this.capture,
    required this.warmupMinutes,
    this.stillCurrent,
    this.shortcut = false,
  });

  final bool shortcut;
  final SensorExportSnapshot Function() capture;
  final int warmupMinutes;

  /// An archived session is immutable. A current session can end or reconnect
  /// while the preview is open or the file is being prepared.
  final bool Function()? stillCurrent;

  @override
  State<_SensorExportButton> createState() => _SensorExportButtonState();
}

class _SensorExportButtonState extends State<_SensorExportButton> {
  ArchivedSensorExportStage? _stage;
  bool _savingPersonalCsv = false;
  String? _failureCode;
  bool _copied = false;

  Future<void> _chooseAndExport() async {
    // Keep both the preview and its authorization tied to this tap. A new
    // reading may rebuild the settings page while the dialog is open.
    final stillCurrent = widget.stillCurrent;
    final messenger = ScaffoldMessenger.of(context);
    final sessionChanged = context.l10n.sensorSessionChanged;
    bool checkSession() {
      if (stillCurrent == null || stillCurrent()) return true;
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(sessionChanged)));
      }
      return false;
    }

    if (_stage != null || !checkSession()) return;
    if (_failureCode != null) {
      setState(() {
        _failureCode = null;
        _copied = false;
      });
    }
    final data = widget.capture();
    final journal = _ArchivedSensorShareScope.of(context).journal;
    final chart = HealthChartScope.maybeOf(context);
    SensorExportSnapshot captureActivities() => data.withActivities(
      sensorActivities(
        journal:
            journal != null &&
                !journal.isSample &&
                journal.ready &&
                !journal.busy
            ? journal.events
            : const [],
        chart: chart?.events ?? const [],
        lastSyncedAt: chart?.lastSyncedAt,
      ),
    );
    final preview = captureActivities();
    final choice = await _chooseSensorExportFormat(
      context,
      data: preview,
      warmupMinutes: widget.warmupMinutes,
    );
    if (choice == null || _stage != null) return;
    final includeActivities =
        choice.format == ArchivedSensorExportFormat.csv &&
        choice.includeActivities;
    // Recheck the approved fields before writing and handing off the file.
    // A withdrawal, deletion or edit must invalidate the old preview.
    bool checkPreview() {
      if (!checkSession() || !mounted) return false;
      if (!includeActivities ||
          listEquals(preview.activities, captureActivities().activities)) {
        return true;
      }
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(context.l10n.exportActivitiesChanged)),
        );
      }
      return false;
    }

    if (!checkPreview() || !mounted) return;
    final selected = includeActivities ? preview : data;
    setState(() {
      _stage = ArchivedSensorExportStage.preparing;
      _savingPersonalCsv = _containsAppleHealth(selected);
    });
    String? failure;
    try {
      failure = await _exportSensorData(
        context,
        format: choice.format,
        data: selected,
        checkSession: checkPreview,
        onStageChanged: (stage) {
          if (mounted && stage != _stage) setState(() => _stage = stage);
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _stage = null;
          _savingPersonalCsv = false;
          _failureCode = failure;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.stillCurrent != null;
    final l10n = context.l10n;
    // Keep failure feedback on the originating page. Retry opens a fresh
    // preview so the user still chooses what to share.
    if (_failureCode case final code?) {
      final theme = Theme.of(context);
      return Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.sensorExportFailed,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: TextButton(
              onPressed: _chooseAndExport,
              child: Text(l10n.tryAgain, textAlign: TextAlign.center),
            ),
          ),
          IconButton(
            tooltip: _copied ? l10n.supportCodeCopied : l10n.copySupportCode,
            icon: Icon(
              _copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 18,
            ),
            color: theme.colorScheme.onSurfaceVariant,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (mounted && _failureCode == code) {
                setState(() => _copied = true);
              }
            },
          ),
        ],
      );
    }
    final label = switch (_stage) {
      ArchivedSensorExportStage.preparing ||
      ArchivedSensorExportStage.storing => l10n.archivedSensorExportPreparing,
      ArchivedSensorExportStage.sharing =>
        _savingPersonalCsv
            ? l10n.exportSavingCsv
            : l10n.archivedSensorExportSharing,
      ArchivedSensorExportStage.cleanup => l10n.archivedSensorExportFinishing,
      null => active ? l10n.exportRawReadings : l10n.exportData,
    };
    if (widget.shortcut) {
      return GlanceSettingsRow(
        key: const ValueKey('exportCurrentSensorShortcut'),
        icon: Icons.ios_share_rounded,
        title: label,
        onTap: _stage == null ? _chooseAndExport : null,
      );
    }
    return OutlinedButton.icon(
      key: ValueKey(
        active ? 'exportCurrentSensorData' : 'exportArchivedSensorData',
      ),
      onPressed: _stage == null ? _chooseAndExport : null,
      icon: _stage == null
          ? const Icon(Icons.ios_share_rounded)
          : const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
      label: Text(
        label,
        key: ValueKey(
          active ? 'currentSensorExportStatus' : 'archivedSensorExportStatus',
        ),
      ),
    );
  }
}

String _exportDateRange(BuildContext context, DateTime? start, DateTime? end) {
  if (start == null || end == null) return context.l10n.dateRangeUnavailable;
  final first = _localizedDateTime(context, start);
  if (start.isAtSameMomentAs(end)) return first;
  final last = DateUtils.isSameDay(start.toLocal(), end.toLocal())
      ? DateFormat.Hm(context.l10n.localeName).format(end.toLocal())
      : _localizedDateTime(context, end);
  return '$first – $last';
}

typedef _SensorExportChoice = ({
  ArchivedSensorExportFormat format,
  bool includeActivities,
});

bool _containsAppleHealth(SensorExportSnapshot data) => data.activities.any(
  (activity) => activity.source == DataSource.appleHealth,
);

Future<_SensorExportChoice?> _chooseSensorExportFormat(
  BuildContext context, {
  required SensorExportSnapshot data,
  required int warmupMinutes,
}) async {
  final hasAppleHealth = _containsAppleHealth(data);
  final readings = data.readings;
  final hiddenWarmupCount =
      readings.length -
      readingsAfterWarmup(
        readings,
        sessionStart: data.startedAt,
        warmupMinutes: warmupMinutes,
      ).length;
  final dateRange = _exportDateRange(
    context,
    data.readingRange.first ?? data.startedAt,
    data.readingRange.last ?? data.lastReadingAt ?? data.endedAt,
  );

  var includeActivities = false;
  return showDialog<_SensorExportChoice>(
    context: context,
    builder: (dialogContext) {
      final l10n = dialogContext.l10n;
      final theme = Theme.of(dialogContext);
      final secondary = theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );
      void share(ArchivedSensorExportFormat format) =>
          Navigator.of(dialogContext).pop<_SensorExportChoice>((
            format: format,
            includeActivities:
                format == ArchivedSensorExportFormat.csv && includeActivities,
          ));

      final excel = OutlinedButton(
        key: const ValueKey('exportFormatXlsx'),
        onPressed: () => share(ArchivedSensorExportFormat.xlsx),
        child: Text(l10n.shareFormat('Excel'), textAlign: TextAlign.center),
      );
      final txt = OutlinedButton(
        key: const ValueKey('exportFormatTxt'),
        onPressed: () => share(ArchivedSensorExportFormat.txt),
        child: Text(l10n.shareFormat('TXT'), textAlign: TextAlign.center),
      );
      return Dialog(
        constraints: const BoxConstraints(maxWidth: 420),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      header: true,
                      namesRoute: defaultTargetPlatform != TargetPlatform.iOS,
                      child: Text(
                        data.isActive
                            ? l10n.exportCurrentSensorData
                            : l10n.exportArchivedSensorData,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.storedGlucoseReadings(readings.length),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (hiddenWarmupCount > 0)
                    Text(
                      l10n.hiddenWarmupDisclosure(hiddenWarmupCount),
                      key: const ValueKey('archivedExportWarmupDisclosure'),
                      style: secondary,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(dateRange, style: secondary),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: secondary?.color,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(l10n.exportExcludesIdentity, style: secondary),
                  ),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text(l10n.includedInFile),
                expandedAlignment: AlignmentDirectional.centerStart.resolve(
                  Directionality.of(dialogContext),
                ),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                childrenPadding: const EdgeInsets.only(bottom: 16),
                children: [
                  if (data.isActive) ...[
                    Text(l10n.currentSensorExportPreview),
                    const SizedBox(height: 8),
                  ],
                  Text(l10n.exportIncludesGlucose),
                  Text(l10n.exportIncludesTiming),
                  Text(l10n.exportIncludesQuality),
                  Text(
                    data.isActive
                        ? l10n.exportIncludesSession
                        : l10n.exportIncludesArchive,
                  ),
                ],
              ),
              StatefulBuilder(
                builder: (context, setState) {
                  final personal = hasAppleHealth && includeActivities;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (data.activities.isNotEmpty)
                        CheckboxListTile(
                          key: const ValueKey('includeCsvActivities'),
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            hasAppleHealth
                                ? l10n.exportPersonalActivities
                                : l10n.exportIncludeActivities,
                          ),
                          subtitle: includeActivities
                              ? Text(
                                  personal
                                      ? l10n.exportPersonalCsvDetails
                                      : l10n.exportActivityDetails,
                                  style: secondary,
                                )
                              : null,
                          value: includeActivities,
                          onChanged: (value) =>
                              setState(() => includeActivities = value == true),
                        ),
                      FilledButton.icon(
                        key: ValueKey(
                          data.isActive
                              ? 'confirmCurrentSensorExport'
                              : 'confirmArchivedSensorExport',
                        ),
                        onPressed: () => share(ArchivedSensorExportFormat.csv),
                        icon: Icon(
                          personal
                              ? Icons.folder_outlined
                              : Icons.ios_share_rounded,
                        ),
                        label: Text(
                          personal
                              ? l10n.exportSaveCsvToFiles
                              : l10n.shareFormat('CSV'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
              if (MediaQuery.textScalerOf(dialogContext).scale(14) > 18) ...[
                excel,
                const SizedBox(height: 4),
                txt,
              ] else
                Row(
                  children: [
                    Expanded(child: excel),
                    const SizedBox(width: 8),
                    Expanded(child: txt),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<String?> _exportSensorData(
  BuildContext context, {
  required ArchivedSensorExportFormat format,
  required SensorExportSnapshot data,
  required bool Function() checkSession,
  required ValueChanged<ArchivedSensorExportStage> onStageChanged,
}) async {
  String? preparedFilePath;
  var stage = ArchivedSensorExportStage.preparing;
  try {
    final share = _ArchivedSensorShareScope.of(context).share;
    final localizedTitle = data.isActive
        ? context.l10n.exportCurrentSensorData
        : context.l10n.exportArchivedSensorData;
    final renderBox = context.findRenderObject() as RenderBox?;
    final shareOrigin = renderBox == null
        ? null
        : renderBox.localToGlobal(Offset.zero) & renderBox.size;
    final bytes = await compute(data.encode, format);
    if (!checkSession() || !context.mounted) return null;
    stage = ArchivedSensorExportStage.storing;
    onStageChanged(stage);
    // Android's sharing plugin uses a common directory for all attachments.
    final filename = archivedSensorExportFilename(
      format,
      unique: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    );
    preparedFilePath = await prepareArchivedSensorShareFileBytes(
      filename: filename,
      bytes: bytes,
    );
    if (!checkSession() ||
        !context.mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return null;
    }
    stage = ArchivedSensorExportStage.sharing;
    onStageChanged(stage);
    // Decide from the approved rows, even when the journal and Apple Health
    // overlap. A missing picker or preparation failure must never open Share.
    if (_containsAppleHealth(data)) {
      if (kIsWeb ||
          defaultTargetPlatform != TargetPlatform.iOS ||
          format != ArchivedSensorExportFormat.csv ||
          preparedFilePath == null) {
        throw StateError('A personal CSV requires the iOS Files picker.');
      }
      await const IosExportShare().savePersonalCsv(filePath: preparedFilePath);
      return null;
    }
    final exportFile = preparedFilePath == null
        ? XFile.fromData(bytes, mimeType: format.mimeType)
        : XFile(preparedFilePath, mimeType: format.mimeType);
    await share(
      buildArchivedSensorShareParams(
        file: exportFile,
        filename: filename,
        localizedTitle: localizedTitle,
        sharePositionOrigin: shareOrigin,
      ),
    );
  } catch (error) {
    final supportCode = archivedSensorExportSupportCode(
      stage: stage,
      error: error,
    );
    debugPrint(supportCode);
    return supportCode;
  } finally {
    try {
      onStageChanged(ArchivedSensorExportStage.cleanup);
      await disposeArchivedSensorShareFile(preparedFilePath);
    } catch (error) {
      debugPrint(
        archivedSensorExportSupportCode(
          stage: ArchivedSensorExportStage.cleanup,
          error: error,
        ),
      );
    }
  }
  return null;
}

String _archiveReasonLabel(BuildContext context, SensorArchiveReason reason) =>
    switch (reason) {
      SensorArchiveReason.expired => context.l10n.archiveReasonExpired,
      SensorArchiveReason.replaced => context.l10n.archiveReasonReplaced,
      SensorArchiveReason.disconnected =>
        context.l10n.archiveReasonDisconnected,
    };

class _PrivacyDataPane extends StatelessWidget {
  const _PrivacyDataPane({required this.controller});
  final CgmAppController controller;

  @override
  Widget build(BuildContext context) {
    final healthExport = HealthExportScope.of(context);
    final isMacosPreview =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
    final storageTitle = isMacosPreview
        ? context.l10n.storedInMacAppContainer
        : context.l10n.storedOnDevice;
    final storageDescription = isMacosPreview
        ? context.l10n.localDataMacDescription
        : context.l10n.localDataDeviceDescription;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            isMacosPreview
                ? Icons.desktop_mac_outlined
                : Icons.phone_iphone_rounded,
          ),
          title: Text(storageTitle),
          subtitle: Text(storageDescription),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.cloud_off_rounded),
          title: Text(context.l10n.noOpenGlucoseCloud),
          subtitle: Text(context.l10n.noOpenGlucoseCloudDescription),
        ),
        const _PolicyLink(),
        const _SupportLink(),
        if (!kIsWeb &&
            !controller.isMockDriver &&
            const {
              TargetPlatform.iOS,
              TargetPlatform.macOS,
              TargetPlatform.android,
            }.contains(defaultTargetPlatform))
          LocalEraseTile(
            allowed: () => controller.canEraseLocalData,
            exportBusy: () => healthExport.busy,
          ),
      ],
    );
  }
}

class _PolicyLink extends StatelessWidget {
  const _PolicyLink();

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.policy_outlined),
    title: Text(context.l10n.privacyPolicy),
    trailing: const Icon(Icons.chevron_right),
    onTap: () async {
      final policy = DefaultAssetBundle.of(context).loadString(
        'assets/privacy-policy.txt',
      );
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => GlanceSettingsPage(
            title: context.l10n.privacyPolicy,
            child: FutureBuilder<String>(
              future: policy,
              builder: (context, snapshot) {
                if (snapshot.hasError) return const _SupportLink();
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(snapshot.requireData),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _SupportLink extends StatelessWidget {
  const _SupportLink();

  @override
  Widget build(BuildContext context) {
    final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.help_outline),
      title: Text(context.l10n.contactSupport),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.supportPrivacyHint),
          const SelectableText(
            'https://github.com/shroominic/OpenGlucose/issues',
          ),
        ],
      ),
      trailing: ios ? const Icon(Icons.open_in_new) : null,
      onTap: !ios
          ? null
          : () async {
              const channel = MethodChannel('com.openglucose.app/support');
              try {
                if (await channel.invokeMethod<bool>('openSupport') == true) {
                  return;
                }
              } on PlatformException {
                // The address remains selectable if the system blocks the browser.
              } on MissingPluginException {
                // Tests and older hosts can still show the address.
              }
              if (!context.mounted) return;
              await showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(context.l10n.contactSupport),
                  content: const SelectableText(
                    'https://github.com/shroominic/OpenGlucose/issues',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        MaterialLocalizations.of(context).closeButtonLabel,
                      ),
                    ),
                  ],
                ),
              );
            },
    );
  }
}

class _AboutPane extends StatelessWidget {
  const _AboutPane();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        const Icon(
          Icons.water_drop_rounded,
          size: 56,
        ),
        const SizedBox(height: 12),
        Text(
          'OpenGlucose',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          context.l10n.appVersion(appBuildLabel),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Text(context.l10n.aboutAppDescription, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        const _PolicyLink(),
        const _SupportLink(),
      ],
    );
  }
}

Future<void> _showDisplaySettings(
  BuildContext context,
  CgmAppController controller,
) => showGlanceDisplaySettings(
  context,
  initial: controller.displayPreferences,
  onSave: controller.updateDisplayPreferences,
);

Widget _buildSensorSettingsPane(
  BuildContext context,
  CgmAppController controller,
  CgmSessionSnapshot snapshot,
) {
  final info = snapshot.sessionInfo;
  final variant = info.sensorVariant;
  final sessionStart = info.sessionStart;
  final interruptedTransferState =
      snapshot.metadata[cgmBondTransferStateMetadataKey];
  // A failed write can leave the durable marker before the driver's final
  // snapshot reaches the UI. Never offer another move during that gap.
  final hasInterruptedTransfer =
      !controller.bondTransferInFlight &&
      (interruptedTransferState != null ||
          controller.sensorHasInterruptedTransfer(snapshot.sensor));
  final canAcknowledgeInterruptedTransfer =
      hasInterruptedTransfer &&
      controller.canAcknowledgeInterruptedSensorTransfer(snapshot.sensor) &&
      (interruptedTransferState == null ||
          interruptedTransferState == 'sensor-accepted' ||
          interruptedTransferState == 'complete');
  final supportsLiveGlucoseConsent =
      !kIsWeb &&
      !controller.isMockDriver &&
      (controller.supportsNativeLiveUpdates ||
          controller.sensitiveLiveActivityContentEnabled) &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  return ListView(
    padding: const EdgeInsets.all(20),
    children: <Widget>[
      SensorLifecycleCard(
        snapshot: snapshot,
        latestReading: controller.displayLatestReading,
        onReplaceSensor:
            hasInterruptedTransfer || controller.bondTransferInFlight
            ? null
            : () => unawaited(controller.replaceCurrentSensor()),
        outerPadding: EdgeInsets.zero,
      ),
      if (_currentSensorExport(controller, snapshot) case final button?) ...[
        const SizedBox(height: 12),
        button,
      ],
      if (!hasInterruptedTransfer) ...[
        const SizedBox(height: 12),
        buildSensorConnectionActions(context, controller, snapshot),
      ],
      if (supportsLiveGlucoseConsent) ...<Widget>[
        const SizedBox(height: 18),
        Card(
          child: SwitchListTile.adaptive(
            key: const ValueKey<String>('sensitiveLiveActivityContentToggle'),
            title: Text(context.l10n.showGlucoseInLiveNotification),
            subtitle: Text(
              context.l10n.showGlucoseInLiveNotificationDescription,
            ),
            value: controller.sensitiveLiveActivityContentEnabled,
            onChanged: controller.liveActivityPrivacyUpdateInFlight
                ? null
                : (enabled) => unawaited(
                    controller.updateSensitiveLiveActivityContent(
                      enabled: enabled,
                    ),
                  ),
          ),
        ),
      ],
      const SizedBox(height: 18),
      Text(
        context.l10n.sensorDetails,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      _KeyValueRow(
        label: context.l10n.sensor,
        value: snapshot.sensor.displayName,
      ),
      _KeyValueRow(
        label: context.l10n.serial,
        value: snapshot.sessionInfo.serial,
      ),
      _KeyValueRow(
        label: context.l10n.model,
        value: variant?.model ?? info.model,
      ),
      if (variant?.region case final String region)
        _KeyValueRow(label: context.l10n.sensorRegion, value: region),
      if (variant?.hardwareRevision case final String hardware)
        _KeyValueRow(label: context.l10n.sensorHardware, value: hardware),
      if (variant?.softwareRevision case final String software)
        _KeyValueRow(label: context.l10n.sensorSoftware, value: software),
      // Legacy drivers can store software in the firmware field. When a
      // variant is available, only show the explicitly identified revision.
      if (variant == null || variant.firmwareRevision != null)
        _KeyValueRow(
          label: context.l10n.firmware,
          value: variant?.firmwareRevision ?? info.firmware,
        ),
      _KeyValueRow(
        label: context.l10n.sensorStart,
        value: sessionStart == null
            ? '--'
            : _localizedShortDateTime(context, sessionStart),
      ),
      _KeyValueRow(
        label: context.l10n.history,
        value: context.l10n.readingCount(snapshot.history.length),
      ),
      if (hasInterruptedTransfer) ...[
        const SizedBox(height: 18),
        FilledButton(
          key: const ValueKey('reviewSelectedInterruptedMoveButton'),
          onPressed: canAcknowledgeInterruptedTransfer
              ? () => unawaited(
                  _confirmInterruptedSelectedSensorTransferRecovery(
                    context,
                    controller,
                  ),
                )
              : null,
          child: Text(
            canAcknowledgeInterruptedTransfer
                ? context.l10n.reviewSelectedInterruptedMove
                : context.l10n.moveNeedsSupport,
          ),
        ),
      ],
      if (hasInterruptedTransfer &&
          (!canAcknowledgeInterruptedTransfer ||
              snapshot.stage == CgmSyncStage.disconnected)) ...<Widget>[
        const SizedBox(height: 12),
        Text(
          canAcknowledgeInterruptedTransfer
              ? context.l10n.interruptedSensorMoveCouldNotClear
              : context.l10n.interruptedMoveUnknown,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            height: 1.35,
          ),
        ),
      ],
    ],
  );
}

Future<void> _confirmInterruptedSelectedSensorTransferRecovery(
  BuildContext context,
  CgmAppController controller,
) async {
  final generation = controller.sensorSessionGeneration;
  final sensor = controller.snapshot?.sensor;
  if (sensor == null || generation == null) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 540),
      scrollable: true,
      title: Text(context.l10n.reviewInterruptedSensorMove),
      content: Text(context.l10n.interruptedSelectedSensorMoveReview),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('confirmSelectedInterruptedMoveRecovery'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(context.l10n.checkedBluetooth),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  try {
    if (generation != controller.sensorSessionGeneration ||
        !controller.canAcknowledgeInterruptedSensorTransfer(sensor)) {
      return;
    }
    await controller.acknowledgeInterruptedSelectedSensorTransfer();
    if (context.mounted &&
        ModalRoute.of(context)?.isCurrent == true &&
        controller.snapshot == null &&
        !controller.sensorHasInterruptedTransfer(sensor)) {
      Navigator.of(context).pop();
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            controller.lastError ??
                context.l10n.interruptedSensorMoveCouldNotClear,
          ),
        ),
      );
    }
  }
}

String _mockScenarioLabel(BuildContext context, MockScenario scenario) {
  final l10n = context.l10n;
  return switch (scenario) {
    MockScenario.warmup => l10n.scenarioWarmup,
    MockScenario.activeNormal => l10n.scenarioActiveNormal,
    MockScenario.activeHigh => l10n.scenarioActiveHigh,
    MockScenario.activeLow => l10n.scenarioActiveLow,
    MockScenario.rapidRise => l10n.scenarioRapidRise,
    MockScenario.rapidFall => l10n.scenarioRapidFall,
    MockScenario.expiringSoon => l10n.scenarioExpiringSoon,
    MockScenario.expired => l10n.scenarioExpired,
    MockScenario.signalLoss => l10n.scenarioSignalLoss,
    MockScenario.disconnected => l10n.scenarioDisconnected,
    MockScenario.multiSensorHistory => l10n.scenarioMultiSensorHistory,
    MockScenario.error => l10n.scenarioError,
  };
}

String _mockScenarioDescription(BuildContext context, MockScenario scenario) {
  final l10n = context.l10n;
  return switch (scenario) {
    MockScenario.warmup => l10n.scenarioWarmupDescription,
    MockScenario.activeNormal => l10n.scenarioActiveNormalDescription,
    MockScenario.activeHigh => l10n.scenarioActiveHighDescription,
    MockScenario.activeLow => l10n.scenarioActiveLowDescription,
    MockScenario.rapidRise => l10n.scenarioRapidRiseDescription,
    MockScenario.rapidFall => l10n.scenarioRapidFallDescription,
    MockScenario.expiringSoon => l10n.scenarioExpiringSoonDescription,
    MockScenario.expired => l10n.scenarioExpiredDescription,
    MockScenario.signalLoss => l10n.scenarioSignalLossDescription,
    MockScenario.disconnected => l10n.scenarioDisconnectedDescription,
    MockScenario.multiSensorHistory =>
      l10n.scenarioMultiSensorHistoryDescription,
    MockScenario.error => l10n.scenarioErrorDescription,
  };
}

Widget _buildDeveloperSettingsPane({
  required BuildContext context,
  required CgmAppController controller,
  required CgmSessionSnapshot snapshot,
  required List<CgmDiagnosticItem> diagnostics,
  required List<CgmCalibrationEntry> calibrations,
  required List<CgmLogEntry> logs,
  required TextEditingController scaleController,
  required TextEditingController offsetController,
  required TextEditingController cropController,
  required ValueChanged<MockScenario> onScenarioChanged,
}) {
  final metadataEntries = <MapEntry<String, String>>[
    MapEntry('deviceId', snapshot.sensor.deviceId),
    MapEntry('driverId', snapshot.sensor.driverId),
    MapEntry('serial', snapshot.sessionInfo.serial),
    if (snapshot.sessionInfo.sensorVariant case final variant?)
      ...variant.toJson().entries.map(
        (entry) => MapEntry(entry.key, '${entry.value}'),
      )
    else
      MapEntry('firmware', snapshot.sessionInfo.firmware),
    MapEntry('history', '${snapshot.history.length} records'),
    if (snapshot.capabilities.supportsRawHistory)
      MapEntry('rawHistory', '${snapshot.rawHistory.length} records'),
    ...snapshot.metadata.entries,
  ];

  return ListView(
    padding: const EdgeInsets.all(20),
    children: <Widget>[
      Text(
        context.l10n.developer,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 16),
      if (controller.isMockDriver) ...<Widget>[
        Text(
          context.l10n.mockScenario,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<MockScenario>(
          key: const ValueKey<String>('mockScenarioPicker'),
          initialValue: controller.mockScenario ?? MockScenario.activeNormal,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.l10n.simulatedSensorState,
          ),
          items: MockScenario.values
              .map(
                (scenario) => DropdownMenuItem<MockScenario>(
                  value: scenario,
                  child: Text(_mockScenarioLabel(context, scenario)),
                ),
              )
              .toList(growable: false),
          onChanged: (scenario) {
            if (scenario != null) {
              onScenarioChanged(scenario);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          _mockScenarioDescription(
            context,
            controller.mockScenario ?? MockScenario.activeNormal,
          ),
          style:
              Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const Divider(height: 28),
      ],
      Text(
        context.l10n.engineeringControls,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      Text(
        context.l10n.engineeringControlsDescription,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey<String>('advancedCalibrationScale'),
        controller: scaleController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: context.l10n.calibrationScale),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: offsetController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: context.l10n.calibrationOffset),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: cropController,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: context.l10n.cropFirstSamples),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: <Widget>[
          FilledButton(
            onPressed: () async {
              final scale = double.tryParse(
                scaleController.text.replaceAll(',', '.'),
              );
              final offset = double.tryParse(
                offsetController.text.replaceAll(',', '.'),
              );
              final crop = int.tryParse(cropController.text);
              if (scale == null ||
                  offset == null ||
                  crop == null ||
                  !scale.isFinite ||
                  !offset.isFinite ||
                  scale <= 0 ||
                  crop < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(context.l10n.engineeringValuesInvalid),
                  ),
                );
                return;
              }
              final saved = await controller.updateDisplayPreferences(
                controller.displayPreferences.copyWith(
                  calibrationScale: scale,
                  calibrationOffset: offset,
                  cropFirstSamples: crop,
                ),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    saved
                        ? context.l10n.engineeringSettingsSaved
                        : context.l10n.displaySaveError,
                  ),
                ),
              );
            },
            child: Text(context.l10n.saveEngineeringSettings),
          ),
          if (!controller.isMockDriver)
            OutlinedButton(
              key: const ValueKey<String>('clearActiveSensorCache'),
              onPressed: () => unawaited(
                _confirmClearActiveSensorCache(context, controller),
              ),
              child: Text(context.l10n.clearActiveSensorCache),
            ),
        ],
      ),
      if (!controller.isMockDriver) ...<Widget>[
        const SizedBox(height: 8),
        Text(
          context.l10n.clearActiveSensorCacheDescription,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      const Divider(height: 28),
      Text(
        context.l10n.metadata,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      for (final entry in metadataEntries) _MetadataRow(entry: entry),
      if (snapshot.capabilities.supportsDiagnostics) ...<Widget>[
        const SizedBox(height: 16),
        Text(
          context.l10n.diagnostics,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (diagnostics.isEmpty)
          Text(context.l10n.noDiagnosticsLoaded)
        else
          for (final item in diagnostics) ...<Widget>[
            Text(
              item.title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (item.summary.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(item.summary),
            ],
            if (item.rawHex.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              SelectableText(
                item.rawHex,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
            if (item.fields.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              for (final field in item.fields.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${field.key}: ${field.value}'),
                ),
            ],
            const Divider(height: 28),
          ],
      ],
      if (snapshot.capabilities.supportsCalibration) ...<Widget>[
        const SizedBox(height: 16),
        Text(
          context.l10n.calibrations,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (calibrations.isEmpty)
          Text(context.l10n.noCalibrationEntries)
        else
          for (final entry in calibrations)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '#${entry.index}  ${entry.glucoseMgdl ?? '--'} mg/dL  ${entry.recordedAt == null ? '' : _localizedShortDateTime(context, entry.recordedAt)}',
              ),
            ),
      ],
      const SizedBox(height: 16),
      Text(
        context.l10n.logs,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      if (logs.isEmpty)
        Text(context.l10n.noLogs)
      else
        for (final entry in logs) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 92,
                child: Text(
                  DateFormat('HH:mm:ss').format(entry.timestamp.toLocal()),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  entry.level.name.toUpperCase(),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(child: Text(entry.message)),
            ],
          ),
          const Divider(height: 20),
        ],
    ],
  );
}

Future<void> _confirmClearActiveSensorCache(
  BuildContext context,
  CgmAppController controller,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.clearActiveSensorCacheQuestion),
      content: Text(context.l10n.clearActiveSensorCacheReview),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(context.l10n.clearCache),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  final cleared = await controller.clearPersistedHistory();
  if (!context.mounted) {
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        cleared
            ? context.l10n.activeSensorCacheCleared
            : context.l10n.noActiveSensorCacheCleared,
      ),
    ),
  );
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.entry});

  final MapEntry<String, String> entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Text(
              entry.key,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(child: Text(entry.value)),
        ],
      ),
    );
  }
}
