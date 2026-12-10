import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Flutter's nib outlet is weak. Keep the window and its engine while the
  // preview is running in the menu bar, including after its last window closes.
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
