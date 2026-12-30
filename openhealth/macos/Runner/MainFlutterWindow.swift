import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private(set) var menuBarStatus: GlucoseMenuBarStatus?
  private var sensorQRChannel: SensorQRChannel?
  private var privacyChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    privacyChannel = FlutterMethodChannel(
      name: "com.openglucose.app/privacy_storage",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    privacyChannel?.setMethodCallHandler { call, result in
      guard call.method == "verifyErasedSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(UserDefaults.standard.synchronize())
    }
    sensorQRChannel = SensorQRChannel(messenger: flutterViewController.engine.binaryMessenger)
    menuBarStatus = GlucoseMenuBarStatus(
      messenger: flutterViewController.engine.binaryMessenger,
      window: self
    )

    super.awakeFromNib()
  }

  @objc func showPreview() {
    if isMiniaturized { deminiaturize(nil) }
    NSApp.activate(ignoringOtherApps: true)
    makeKeyAndOrderFront(nil)
  }
}
