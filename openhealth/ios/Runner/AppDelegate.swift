import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var exportShareChannel: ExportShareChannel?
  private var privacyStorageChannel: PrivacyStorageChannel?
  private var appleHealthChartChannel: AppleHealthChartChannel?
  private var experimentReminderChannel: ExperimentReminderChannel?
  private var sensorQRChannel: SensorQRChannel?
  private var supportChannel: FlutterMethodChannel?
  private let protectedData = ProtectedDataGate()
  private var backgroundMonitorStarted = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let didFinish = super.application(
      application,
      didFinishLaunchingWithOptions: launchOptions
    )
    if !application.isProtectedDataAvailable {
      // Do not leave a pre-upgrade Live Activity visible during a locked launch.
      GlucoseLiveActivityController.shared.enforceLaunchPrivacy()
    }
    protectedData.whenAvailable { [weak self] in
      try? self?.prepareStartup()
    }
    return didFinish
  }

  private func prepareStartup() throws {
    guard !backgroundMonitorStarted else { return }
    do {
      try NativeRestrictedStateStore.shared.prepareSharedStorage {
        try ProtectedHealthDatabaseStorage.prepareSharedDirectory()
      }
    } catch {
      GlucoseLiveActivityController.shared.enforceLaunchPrivacy()
      throw error
    }
    // Do not load a previous target, migrate settings or start Bluetooth
    // until Flutter has finished a confirmed cold-start erase.
    if try LocalEraseGate.pending() {
      GlucoseLiveActivityController.shared.enforceLaunchPrivacy()
      return
    }
    do {
      try NativeRestrictedStateStore.shared.initializeAndPurgeLegacyDefaults()
    } catch {
      // Keep native features off if their separate store failed verification.
      GlucoseLiveActivityController.shared.enforceLaunchPrivacy()
      return
    }
    GlucoseLiveActivityController.shared.enforceLaunchPrivacy()
    backgroundMonitorStarted = true
    AidexBackgroundMonitor.shared.applicationDidFinishLaunching()
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    GlucoseLiveActivityController.shared.configure(
      with: messenger
    )
    exportShareChannel = ExportShareChannel(messenger: messenger)
    let reminders = ExperimentReminderChannel(messenger: messenger)
    experimentReminderChannel = reminders
    privacyStorageChannel = PrivacyStorageChannel(
      messenger: messenger,
      protectedData: protectedData,
      reminders: reminders,
      prepareStartup: { [weak self] in
        guard let self else { throw NativeRestrictedStateStoreError.notInitialized }
        try self.prepareStartup()
      }
    )
    appleHealthChartChannel = AppleHealthChartChannel(messenger: messenger)
    sensorQRChannel = SensorQRChannel(messenger: messenger)
    supportChannel = FlutterMethodChannel(
      name: "com.openglucose.app/support",
      binaryMessenger: messenger
    )
    supportChannel?.setMethodCallHandler { call, result in
      guard call.method == "openSupport",
            let url = URL(string: "https://github.com/shroominic/OpenGlucose/issues") else {
        result(FlutterMethodNotImplemented)
        return
      }
      UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
    }
  }
}
