import Cocoa
import FlutterMacOS
import XCTest

class RunnerTests: XCTestCase {

  func testRunnerIdentifiesItselfAsPreview() {
    // The package check verifies the exact release identity. The native tests
    // must run in their own sandbox so startup cannot restore a user's sensor.
    XCTAssertEqual(Bundle.main.bundleIdentifier, "com.openglucose.app.macos.preview.launch-tests")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String, "OpenGlucose Preview")
  }

  @MainActor
  func testLaunchShowsMacWelcome() throws {
    let controller = try XCTUnwrap(
      NSApp.windows.compactMap { $0.contentViewController as? FlutterViewController }.first
    )

    // Enable the pinned Flutter engine's native semantics bridge in this process.
    // Posting the AppKit notification leaves system-wide VoiceOver settings alone.
    NotificationCenter.default.post(
      name: Notification.Name("NSApplicationDidChangeAccessibilityEnhancedUserInterfaceNotification"),
      object: nil,
      userInfo: ["AXEnhancedUserInterface": true]
    )

    // Only the first-run Mac screen exposes this action. The test host has
    // its own sandbox, and this read-only check leaves onboarding incomplete.
    let ready = NSPredicate { _, _ in
      Self.containsWelcomeButton(controller.view)
    }
    let interactiveScreen = expectation(for: ready, evaluatedWith: nil)
    wait(for: [interactiveScreen], timeout: 30)
  }

  private static func containsWelcomeButton(_ node: Any) -> Bool {
    guard let element = node as? NSAccessibilityProtocol else { return false }
    if element.accessibilityRole() == .button,
       element.isAccessibilityEnabled(),
       let label = element.accessibilityLabel(),
       ["Continue to OpenGlucose", "继续使用 OpenGlucose"].contains(label) {
      return true
    }
    return element.accessibilityChildren()?.contains(where: containsWelcomeButton) ?? false
  }

  func testRunnerDeclaresBluetoothPurpose() {
    let purpose = Bundle.main.object(
      forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription"
    ) as? String

    XCTAssertNotNil(purpose)
    XCTAssertFalse(purpose?.isEmpty ?? true)
  }

}
