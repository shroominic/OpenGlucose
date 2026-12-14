import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  #if OPENGLUCOSE_XCTEST_HOST
  static func main() {
    // XCTest injects its framework before main. Refuse standalone launches
    // before AppKit can load the nib, create Flutter, or register BLE plugins.
    let environment = ProcessInfo.processInfo.environment
    let hasTestConfiguration = environment["XCTestBundlePath"]?.hasSuffix(".xctest") == true
      || environment["XCTestConfigurationFilePath"]?.hasSuffix(".xctestconfiguration") == true
    guard hasTestConfiguration, NSClassFromString("XCTestCase") != nil,
          Bundle.main.bundleIdentifier == "com.openglucose.app.macos.preview.xctest-host" else {
      fputs("OpenGlucose Launch Tests can only run through Xcode's Test action.\n", stderr)
      exit(EX_USAGE)
    }
    // A previous interactive XCTest run may have completed onboarding. Only
    // reset the test host's first-run flag, before Flutter loads preferences.
    UserDefaults.standard.removeObject(forKey: "flutter.openHealth.onboarding.completed")
    exit(NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv))
  }
  #endif

  // Flutter's nib outlet is weak. Keep the window and its engine while the
  // app is running in the menu bar, including after its last window closes.
  private var retainedWindow: MainFlutterWindow?

  override func applicationWillFinishLaunching(_ notification: Notification) {
    super.applicationWillFinishLaunching(notification)
    retainedWindow = mainFlutterWindow as? MainFlutterWindow
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    retainedWindow?.showPreview()
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
