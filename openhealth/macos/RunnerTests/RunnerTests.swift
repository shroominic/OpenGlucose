import Cocoa
import FlutterMacOS
import XCTest
@testable import OpenGlucose

class RunnerTests: XCTestCase {

  func testHostHasItsOwnProductAndSandbox() {
    // The package check verifies the exact release identity. The native tests
    // must run in their own sandbox so startup cannot restore a user's sensor.
    XCTAssertEqual(Bundle.main.bundleIdentifier, "com.openglucose.app.macos.preview.xctest-host")
    XCTAssertFalse(UserDefaults.standard.bool(forKey: "flutter.openHealth.onboarding.completed"))
    XCTAssertEqual(Bundle.main.bundleURL.lastPathComponent, "OpenGlucose Launch Tests.app")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String, "OpenGlucose Launch Tests")
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "OpenGlucose Launch Tests")
  }

  @MainActor
  private func previewWindow() throws -> MainFlutterWindow {
    try XCTUnwrap((NSApp.delegate as? AppDelegate)?.mainFlutterWindow as? MainFlutterWindow)
  }

  @MainActor
  func testStatusValueExpiresWithoutFlutterAndClearsOnDisconnect() throws {
    // This unattached button never puts a synthetic reading in the Mac menu bar.
    let button = NSButton()
    let status = MenuBarReadingDisplay(button: button, appName: "OpenGlucose", isUnlockedConsole: { true })
    let summary = MenuBarSummary()
    status.showSummary(summary)
    XCTAssertEqual(summary.reading.stringValue, "—")
    let unavailable = summary.freshness.stringValue
    let deadline = Date().addingTimeInterval(0.8).timeIntervalSince1970 * 1000
    status.setReading(["text": "5.5 mmol/L", "expiresAtMs": deadline])
    XCTAssertEqual(button.title, "5.5 mmol/L")
    XCTAssertEqual(summary.reading.stringValue, button.title)
    XCTAssertNotEqual(summary.freshness.stringValue, unavailable)
    XCTAssertTrue(button.accessibilityLabel()?.contains("5.5 mmol/L") == true)
    let expired = expectation(for: NSPredicate { _, _ in button.title == "—" }, evaluatedWith: nil)
    wait(for: [expired], timeout: 4)
    XCTAssertEqual(summary.reading.stringValue, "—")
    XCTAssertEqual(summary.freshness.stringValue, unavailable)
    XCTAssertFalse(button.accessibilityLabel()?.contains("5.5") == true)

    let future = Date().addingTimeInterval(60).timeIntervalSince1970 * 1000
    status.setReading(["text": "99 mg/dL", "expiresAtMs": future])
    XCTAssertEqual(button.title, "99 mg/dL")
    status.visibilityChanged(Notification(name: NSWorkspace.willSleepNotification))
    XCTAssertEqual(button.title, "—")
    XCTAssertEqual(summary.reading.stringValue, "—")
    status.visibilityChanged(Notification(name: NSWorkspace.sessionDidResignActiveNotification))
    status.visibilityChanged(Notification(name: NSWorkspace.didWakeNotification))
    XCTAssertEqual(button.title, "—")
    status.visibilityChanged(Notification(name: NSWorkspace.sessionDidBecomeActiveNotification))
    XCTAssertEqual(button.title, "99 mg/dL")
    status.setReading(nil)
    XCTAssertEqual(button.title, "—")
    XCTAssertEqual(summary.reading.stringValue, "—")
    status.setReading(["text": "99 mg/dL", "expiresAtMs": 1])
    XCTAssertEqual(button.title, "—")
    status.setReading(["text": "unexpected text", "expiresAtMs": future])
    XCTAssertEqual(button.title, "—")
    for text in ["99 mg/dL · Ajuste", "99 mg/dL · Ajustado extra", "99 mg/dL · Angepasst\n"] {
      status.setReading(["text": text, "expiresAtMs": future])
      XCTAssertEqual(button.title, "—")
      XCTAssertEqual(summary.reading.stringValue, "—")
      XCTAssertEqual(button.accessibilityLabel(), "OpenGlucose")
    }
    for text in [
      "99 mg/dL · Adjusted", "5.5 mmol/L · 已调整", "5,5 mmol/L · Angepasst",
      "99 mg/dL · Ajustado", "5,5 mmol/L · Ajusté",
    ] {
      status.setReading(["text": text, "expiresAtMs": future])
      XCTAssertEqual(button.title, text)
      XCTAssertEqual(summary.reading.stringValue, text)
      XCTAssertTrue(button.accessibilityLabel()?.contains(text) == true)
    }
    status.visibilityChanged(Notification(name: .NSSystemClockDidChange))
    XCTAssertEqual(button.title, "—")
    XCTAssertEqual(summary.reading.stringValue, "—")
    status.setReading(["text": "99 mg/dL", "expiresAtMs": future])
    XCTAssertEqual(button.title, "—")
    status.setReading(["text": "100 mg/dL", "expiresAtMs": future + 1000])
    XCTAssertEqual(button.title, "100 mg/dL")
    let tooFar = Date().addingTimeInterval(601).timeIntervalSince1970 * 1000
    status.setReading(["text": "99 mg/dL", "expiresAtMs": tooFar])
    XCTAssertEqual(button.title, "—")
    XCTAssertEqual(summary.reading.stringValue, "—")
  }

  @MainActor
  func testStatusHidesNewReadingsDuringLockAndOffConsole() {
    let button = NSButton()
    var onConsole = false
    let status = MenuBarReadingDisplay(button: button, appName: "OpenGlucose", isUnlockedConsole: { onConsole })
    let summary = MenuBarSummary()
    status.showSummary(summary)
    let deadline = Date().addingTimeInterval(60).timeIntervalSince1970 * 1000
    func assertHidden(file: StaticString = #filePath, line: UInt = #line) {
      XCTAssertEqual(button.title, "—", file: file, line: line)
      XCTAssertEqual(button.accessibilityLabel(), "OpenGlucose", file: file, line: line)
      XCTAssertEqual(summary.reading.stringValue, "—", file: file, line: line)
    }
    status.setReading(["text": "5.5 mmol/L", "expiresAtMs": deadline])
    assertHidden()
    onConsole = true
    status.visibilityChanged(Notification(name: NSWorkspace.sessionDidBecomeActiveNotification))
    XCTAssertEqual(button.title, "5.5 mmol/L")
    status.visibilityChanged(Notification(name: Notification.Name("com.apple.screenIsLocked")))
    assertHidden()
    status.setReading(["text": "6.1 mmol/L · Adjusted", "expiresAtMs": deadline + 1000])
    assertHidden()
    status.visibilityChanged(Notification(name: NSWorkspace.didWakeNotification))
    assertHidden()
    status.visibilityChanged(Notification(name: Notification.Name("com.apple.screenIsUnlocked")))
    XCTAssertEqual(button.title, "6.1 mmol/L · Adjusted")
    XCTAssertEqual(button.accessibilityLabel(), "OpenGlucose, 6.1 mmol/L · Adjusted")
    XCTAssertEqual(summary.reading.stringValue, button.title)
    status.showSummary(nil)
    XCTAssertEqual(summary.reading.stringValue, "—")
    XCTAssertEqual(button.title, "6.1 mmol/L · Adjusted")
    onConsole = false
    status.showSummary(summary)
    assertHidden()
  }

  @MainActor
  func testSummaryFollowsAppLanguageAndFirstSupportedSystemLanguage() {
    for language in MenuBarLanguage.allCases {
      let device = language == .english ? "zh-Hans" : "en"
      XCTAssertEqual(MenuBarLanguage.resolve(preference: language.rawValue, languages: [device]), language)
    }
    XCTAssertEqual(MenuBarLanguage.resolve(preference: "system", languages: ["it", "zh-TW", "en"]), .simplifiedChinese)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: nil, languages: ["en-US", "zh"]), .english)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: "system", languages: ["de-AT", "fr"]), .german)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: "system", languages: ["it", "es-MX", "de"]), .spanish)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: nil, languages: ["fr-CA", "en"]), .french)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: "unknown", languages: ["it"]), .english)
    XCTAssertEqual(MenuBarLanguage.resolve(preference: nil, languages: []), .english)
  }

  @MainActor
  func testLocalizedSummaryButtonsAndVoiceOver() {
    let summary = MenuBarSummary()
    let cases: [(MenuBarLanguage, String, String, String, String, String)] = [
      (.german, "OpenGlucose öffnen", "Beenden", "OpenGlucose beenden", "Aktueller Messwert", "Kein aktueller Messwert"),
      (.spanish, "Abrir OpenGlucose", "Salir", "Salir de OpenGlucose", "Lectura actual", "Sin lectura actual"),
      (.french, "Ouvrir OpenGlucose", "Quitter", "Quitter OpenGlucose", "Mesure actuelle", "Aucune mesure actuelle"),
    ]
    for (language, open, quit, quitLabel, current, unavailable) in cases {
      summary.render("99 mg/dL", language: language)
      XCTAssertEqual(summary.openButton.title, open)
      XCTAssertEqual(summary.openButton.accessibilityLabel(), open)
      XCTAssertEqual(summary.quitButton.title, quit)
      XCTAssertEqual(summary.quitButton.accessibilityLabel(), quitLabel)
      XCTAssertEqual(summary.freshness.stringValue, current)
      summary.render(nil, language: language)
      XCTAssertEqual(summary.freshness.stringValue, unavailable)
      XCTAssertEqual(summary.reading.stringValue, "—")
    }
  }

  @MainActor
  func testMenuBarTogglesSummaryAndOnlyOpenRestoresSameWindowAndEngine() throws {
    let window = try previewWindow()
    let engine = try XCTUnwrap((window.contentViewController as? FlutterViewController)?.engine)
    let status = try XCTUnwrap(window.menuBarStatus)
    let button = try XCTUnwrap(status.item.button)
    let summary = status.summary
    defer {
      status.popover.close()
      window.showPreview()
    }
    XCTAssertEqual(window.title, "OpenGlucose Launch Tests")
    window.close()
    XCTAssertFalse(window.isVisible)
    button.performClick(nil)
    XCTAssertTrue(status.popover.isShown)
    XCTAssertEqual(status.popover.behavior, .transient)
    XCTAssertFalse(window.isVisible)
    XCTAssertEqual(summary.reading.stringValue, "—")
    XCTAssertEqual(summary.freshness.stringValue, MenuBarLanguage.current.labels.unavailable)
    XCTAssertEqual(summary.openButton.title, MenuBarLanguage.current.labels.open)
    XCTAssertEqual(summary.openButton.keyEquivalent, "\r")
    XCTAssertTrue(summary.quitButton.target === NSApp)
    XCTAssertEqual(summary.quitButton.action, #selector(NSApplication.terminate(_:)))
    XCTAssertEqual(summary.quitButton.keyEquivalentModifierMask, .command)
    XCTAssertEqual(summary.quitButton.keyEquivalent, "q")
    XCTAssertGreaterThan(summary.view.frame.width, 230)
    XCTAssertLessThan(summary.view.frame.width, 360)
    XCTAssertGreaterThan(summary.view.frame.height, 120)
    XCTAssertLessThan(summary.view.frame.height, 240)
    button.performClick(nil)
    XCTAssertFalse(status.popover.isShown)
    XCTAssertFalse(window.isVisible)
    button.performClick(nil)
    summary.openButton.performClick(nil)
    XCTAssertFalse(status.popover.isShown)
    XCTAssertTrue(window.isVisible)
    XCTAssertTrue((window.contentViewController as? FlutterViewController)?.engine === engine)
    window.miniaturize(nil)
    let minimized = expectation(for: NSPredicate { _, _ in window.isMiniaturized }, evaluatedWith: nil)
    wait(for: [minimized], timeout: 4)
    button.performClick(nil)
    XCTAssertTrue(status.popover.isShown)
    XCTAssertTrue(window.isMiniaturized)
    summary.openButton.performClick(nil)
    let restored = expectation(for: NSPredicate { _, _ in !window.isMiniaturized }, evaluatedWith: nil)
    wait(for: [restored], timeout: 4)
    XCTAssertTrue(window.isVisible)
    XCTAssertTrue((window.contentViewController as? FlutterViewController)?.engine === engine)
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
       ["Continue to OpenGlucose", "继续使用 OpenGlucose", "Weiter zu OpenGlucose",
        "Continuar a OpenGlucose", "Accéder à OpenGlucose"].contains(label) {
      return true
    }
    return element.accessibilityChildren()?.contains(where: containsWelcomeButton) ?? false
  }

  func testRunnerDeclaresBluetoothPurpose() throws {
    let purpose = Bundle.main.object(
      forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription"
    ) as? String

    XCTAssertNotNil(purpose)
    XCTAssertFalse(purpose?.isEmpty ?? true)
    var localizedPurposes = Set<String>()
    for language in MenuBarLanguage.allCases {
      let url = try XCTUnwrap(Bundle.main.resourceURL)
        .appendingPathComponent("\(language.rawValue).lproj/InfoPlist.strings")
      let contents = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
      let strings = try XCTUnwrap(contents as? [String: String])
      let localized = try XCTUnwrap(strings["NSBluetoothAlwaysUsageDescription"])
      XCTAssertTrue(localized.contains(language == .simplifiedChinese ? "蓝牙" : "Bluetooth"))
      XCTAssertTrue(localized.contains("OpenGlucose"))
      XCTAssertTrue(localizedPurposes.insert(localized).inserted)
    }
  }

}
