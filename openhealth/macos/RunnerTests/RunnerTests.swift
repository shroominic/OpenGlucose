import Cocoa
import FlutterMacOS
import CoreImage
import ImageIO
import Vision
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
      XCTAssertEqual(summary.reading.stringValue, text.components(separatedBy: " · ")[0])
      XCTAssertEqual(summary.adjustment.stringValue, text.components(separatedBy: " · ")[1])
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
    XCTAssertEqual(summary.reading.stringValue, "6.1 mmol/L")
    XCTAssertEqual(summary.adjustment.stringValue, "Adjusted")
    status.showSummary(nil)
    XCTAssertEqual(summary.reading.stringValue, "—")
    XCTAssertEqual(button.title, "6.1 mmol/L · Adjusted")
    onConsole = false
    status.showSummary(summary)
    assertHidden()
  }

  @MainActor
  private func summaryPayload(_ now: Date = Date()) -> [String: Any] {
    let ms = Int64(now.timeIntervalSince1970 * 1000)
    let trace: [[Double]] = [[0, 0.4, 0], [0.1, 0.6, 1], [0.9, 0.4, 0], [1, 0.3, 1]]
    return [
      "text": "5,5 mmol/L · Angepasst", "recordedAtMs": ms - 135_000, "expiresAtMs": ms + 60_000,
      "trend": "↗", "delta": "+0,2", "trendExpiresAtMs": ms + 30_000, "trace": trace,
    ]
  }

  @MainActor
  func testSummaryResizesAndErasesPrivateDetailsWhenClosedOrLocked() {
    let button = NSButton()
    let status = MenuBarReadingDisplay(button: button, appName: "OpenGlucose", isUnlockedConsole: { true })
    let summary = MenuBarSummary()
    status.showSummary(summary)
    let compact = summary.view.frame.size
    let codec = FlutterStandardMessageCodec.sharedInstance()
    status.setReading(codec.decode(codec.encode(summaryPayload())))
    summary.view.layoutSubtreeIfNeeded()
    let expanded = summary.view.frame.size
    XCTAssertEqual(expanded.width, compact.width)
    XCTAssertGreaterThan(expanded.height, compact.height + 48)
    XCTAssertLessThan(expanded.height, 240)
    XCTAssertEqual(expanded, summary.preferredContentSize)
    let plot = summary.trace.convert(summary.trace.bounds, to: summary.view)
    XCTAssertEqual(plot.height, 48)
    XCTAssertTrue(summary.view.bounds.contains(plot))
    XCTAssertEqual(summary.reading.stringValue, "5,5 mmol/L")
    XCTAssertEqual(summary.adjustment.stringValue, "Angepasst")
    XCTAssertEqual(summary.change.stringValue, "↗ +0,2")
    XCTAssertEqual(summary.freshness.stringValue, MenuBarLanguage.current.age(2))
    XCTAssertEqual(summary.trace.points.map(\.connects), [false, true, false, true])
    XCTAssertEqual(summary.trace.points.last?.point, CGPoint(x: 1, y: 0.3))
    XCTAssertFalse(summary.trace.isHiddenOrHasHiddenAncestor)
    func assertCleared(file: StaticString = #filePath, line: UInt = #line) {
      XCTAssertEqual(summary.reading.stringValue, "—", file: file, line: line)
      XCTAssertEqual(summary.freshness.stringValue, MenuBarLanguage.current.labels.unavailable, file: file, line: line)
      XCTAssertTrue(summary.adjustment.stringValue.isEmpty, file: file, line: line)
      XCTAssertTrue(summary.change.stringValue.isEmpty, file: file, line: line)
      XCTAssertTrue(summary.trace.points.isEmpty, file: file, line: line)
      XCTAssertEqual(summary.preferredContentSize, compact, file: file, line: line)
      XCTAssertEqual(summary.view.frame.size, compact, file: file, line: line)
    }
    status.showSummary(nil)
    assertCleared()
    XCTAssertEqual(button.title, "5,5 mmol/L · Angepasst")
    status.showSummary(summary)
    XCTAssertEqual(summary.preferredContentSize, expanded)
    status.visibilityChanged(Notification(name: Notification.Name("com.apple.screenIsLocked")))
    assertCleared()
    XCTAssertEqual(button.accessibilityLabel(), "OpenGlucose")
    status.visibilityChanged(Notification(name: Notification.Name("com.apple.screenIsUnlocked")))
    XCTAssertEqual(summary.trace.points.count, 4)
    status.setReading(nil)
    assertCleared()
  }

  @MainActor
  func testSummaryAdvancesAgeAndRetiresTrendBeforeReadingWithoutFlutter() {
    let button = NSButton()
    let status = MenuBarReadingDisplay(button: button, appName: "OpenGlucose", isUnlockedConsole: { true })
    let summary = MenuBarSummary()
    status.showSummary(summary)
    let now = Date()
    var fields = summaryPayload(now)
    fields["trendExpiresAtMs"] = now.addingTimeInterval(0.6).timeIntervalSince1970 * 1000
    status.setReading(fields)
    let language = MenuBarLanguage.current
    XCTAssertEqual(summary.change.stringValue, "↗ +0,2")
    let changeExpired = expectation(for: NSPredicate { _, _ in
      summary.change.stringValue.isEmpty
    }, evaluatedWith: nil)
    wait(for: [changeExpired], timeout: 4)
    XCTAssertTrue(summary.change.isHidden)
    XCTAssertEqual(summary.freshness.stringValue, language.age(2))
    XCTAssertEqual(summary.trace.points.count, 4)
    XCTAssertEqual(summary.reading.stringValue, "5,5 mmol/L")
    fields["recordedAtMs"] = Date().addingTimeInterval(-59).timeIntervalSince1970 * 1000
    status.setReading(fields)
    XCTAssertEqual(summary.freshness.stringValue, language.age(0))
    let ageAdvanced = expectation(for: NSPredicate { _, _ in
      summary.freshness.stringValue == language.age(1)
    }, evaluatedWith: nil)
    wait(for: [ageAdvanced], timeout: 4)
    XCTAssertTrue(summary.change.stringValue.isEmpty)
    XCTAssertEqual(summary.trace.points.count, 4)
    XCTAssertEqual(summary.reading.stringValue, "5,5 mmol/L")
    XCTAssertEqual(button.title, "5,5 mmol/L · Angepasst")
  }

  @MainActor
  func testSummaryRejectsInvalidSampleTimesAndDropsMalformedOptionalDetails() {
    let button = NSButton()
    let status = MenuBarReadingDisplay(button: button, appName: "OpenGlucose", isUnlockedConsole: { true })
    let summary = MenuBarSummary()
    status.showSummary(summary)
    let now = Date()
    let fields = summaryPayload(now)
    let ms = now.timeIntervalSince1970 * 1000
    for timestamp: Any in ["invalid", Double.nan, Double.infinity, ms + 30_000, ms - 541_000] {
      status.setReading(fields)
      status.setReading(fields.merging(["recordedAtMs": timestamp]) { _, value in value })
      XCTAssertEqual(button.title, "—")
      XCTAssertTrue(summary.change.stringValue.isEmpty)
      XCTAssertTrue(summary.trace.points.isEmpty)
    }
    let invalid: [String: Any] = [
      "trend": "unknown", "delta": "+1\n", "trendExpiresAtMs": ms + 61_000,
    ]
    for (key, value) in invalid {
      status.setReading(fields.merging([key: value]) { _, replacement in replacement })
      XCTAssertTrue(summary.change.stringValue.isEmpty)
      XCTAssertEqual(summary.trace.points.count, 4)
    }
    let malformed: [[[Double]]] = [
      [[0, 0, 0], [1, 1, 1]],
      [[0, 0, 0], [0.5, 0.5], [1, 1, 1]],
      [[0, 0, 0], [0, 0.5, 1], [1, 1, 1]],
      [[0, 0, 0], [0.5, .nan, 1], [1, 1, 1]],
      [[0, 0, 0], [0.5, 1.1, 1], [1, 1, 1]],
      [[0, 0, 1], [0.5, 0.5, 1], [1, 1, 1]],
      [[0, 0, 0], [0.5, 0.5, 0], [1, 1, 0]],
      [[0, 0, 0], [0.5, 0.5, 1], [0.9, 1, 1]],
      (0...61).map { [Double($0) / 61, 0.5, $0 == 0 ? 0 : 1] },
    ]
    for trace in malformed {
      status.setReading(fields.merging(["trace": trace]) { _, value in value })
      XCTAssertTrue(summary.trace.points.isEmpty)
      XCTAssertEqual(summary.reading.stringValue, "5,5 mmol/L")
    }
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
    let ages: [(MenuBarLanguage, String, String)] = [
      (.english, "Just now", "2 min ago"),
      (.simplifiedChinese, "刚刚", "2 分钟前"),
      (.german, "Gerade eben", "Vor 2 Min."),
      (.spanish, "Ahora mismo", "Hace 2 min"),
      (.french, "À l’instant", "Il y a 2 min"),
    ]
    for (language, now, earlier) in ages {
      summary.render("99 mg/dL", language: language, age: 0)
      XCTAssertEqual(summary.freshness.stringValue, now)
      summary.render("99 mg/dL", language: language, age: 2)
      XCTAssertEqual(summary.freshness.stringValue, earlier)
    }
    let cases: [(MenuBarLanguage, String, String, String, String, String)] = [
      (.german, "App öffnen", "Beenden", "OpenGlucose beenden", "Aktueller Messwert", "Kein aktueller Messwert"),
      (.spanish, "Abrir app", "Salir", "Salir de OpenGlucose", "Lectura actual", "Sin lectura actual"),
      (.french, "Ouvrir l’app", "Quitter", "Quitter OpenGlucose", "Mesure actuelle", "Aucune mesure actuelle"),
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

  func testPackageScannerReadsOneCodeAndRejectsAmbiguousFrames() throws {
    func image(_ texts: [String]) throws -> CGImage {
      var canvas = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 900, height: 400))
      for (index, text) in texts.enumerated() {
        let filter = try XCTUnwrap(CIFilter(name: "CIQRCodeGenerator"))
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        let code = try XCTUnwrap(filter.outputImage)
          .transformed(by: CGAffineTransform(scaleX: 10, y: 10))
          .transformed(by: CGAffineTransform(translationX: CGFloat(60 + index * 450), y: 60))
        canvas = code.composited(over: canvas)
      }
      return try XCTUnwrap(CIContext().createCGImage(canvas, from: canvas.extent))
    }
    XCTAssertEqual(SensorQRCodes.single(["SYNTHETIC1", "SYNTHETIC1"]), "SYNTHETIC1")
    XCTAssertNil(SensorQRCodes.single(["SYNTHETIC1", "SYNTHETIC2"]))
    XCTAssertNil(SensorQRCodes.single(["SYNTHETIC1", nil]))
    XCTAssertNil(SensorQRCodes.single([]))
    XCTAssertNil(SensorQRCodes.single([" "]))
    XCTAssertNil(SensorQRCodes.single([String(repeating: "1", count: 4097)]))
    XCTAssertNil(SensorQRText(["title": "a", "hint": "b"]))
    func decode(_ texts: [String]) throws -> String? {
      try SensorQRCodes.decode(VNImageRequestHandler(cgImage: image(texts)))
    }
    func decodePhoto(_ texts: [String]) throws -> String? {
      let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: file) }
      let png = try XCTUnwrap(
        CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil))
      CGImageDestinationAddImage(png, try image(texts), nil)
      XCTAssertTrue(CGImageDestinationFinalize(png))
      let photo = try XCTUnwrap(SensorQRCodes.photo(at: file))
      return try SensorQRCodes.decode(VNImageRequestHandler(cgImage: photo))
    }
    XCTAssertEqual(try decode(["SYNTHETIC1"]), "SYNTHETIC1")
    XCTAssertNil(try decode(["SYNTHETIC1", "SYNTHETIC2"]))
    XCTAssertNil(try decode([]))
    XCTAssertEqual(try decodePhoto(["SYNTHETIC1"]), "SYNTHETIC1")
    XCTAssertNil(try decodePhoto(["SYNTHETIC1", "SYNTHETIC2"]))
    XCTAssertNil(try decodePhoto([]))
  }
}
