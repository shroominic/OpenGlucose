import Cocoa
import FlutterMacOS

/// Displays only the transient, formatted value selected by the Flutter app.
final class GlucoseMenuBarStatus: NSObject, NSPopoverDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let popover = NSPopover()
  let summary = MenuBarSummary()
  private let channel: FlutterMethodChannel
  private let display: MenuBarReadingDisplay?
  private weak var window: MainFlutterWindow?

  init(messenger: FlutterBinaryMessenger, window: MainFlutterWindow) {
    self.window = window
    channel = FlutterMethodChannel(name: "com.openglucose.app/macos_status", binaryMessenger: messenger)
    let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? "OpenGlucose"
    display = item.button.map { MenuBarReadingDisplay(button: $0, appName: appName) }
    super.init()
    summary.render(nil)
    popover.contentViewController = summary
    popover.behavior = .transient
    popover.animates = false
    popover.delegate = self
    summary.openButton.target = self
    summary.openButton.action = #selector(openApp)
    summary.quitButton.target = NSApp
    summary.quitButton.action = #selector(NSApplication.terminate(_:))
    if let button = item.button {
      button.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil)
      button.imagePosition = .imageLeading
      button.target = self
      button.action = #selector(toggleSummary(_:))
      button.toolTip = appName
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setReading" else { result(FlutterMethodNotImplemented); return }
      self?.display?.setReading(call.arguments)
      result(nil)
    }
  }

  @objc private func toggleSummary(_ button: NSStatusBarButton) {
    if popover.isShown {
      popover.close()
      return
    }
    // Recheck the console and deadline before AppKit draws the first frame.
    display?.showSummary(summary)
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    summary.view.window?.makeKey()
    summary.view.window?.makeFirstResponder(summary.openButton)
  }

  @objc private func openApp() {
    popover.close()
    window?.showPreview()
  }

  func popoverDidClose(_ notification: Notification) {
    display?.showSummary(nil)
  }

  deinit {
    channel.setMethodCallHandler(nil)
    NSStatusBar.system.removeStatusItem(item)
  }
}

/// The popover follows the in-app choice even when macOS uses a different language.
enum MenuBarLanguage: String, CaseIterable {
  case english = "en"
  case simplifiedChinese = "zh-Hans"
  case german = "de"
  case spanish = "es"
  case french = "fr"

  static func resolve(preference: String?, languages: [String]) -> Self {
    if let preference, let selected = Self(rawValue: preference) { return selected }
    for language in languages {
      guard let code = Locale(identifier: language).languageCode else { continue }
      if code == "zh" { return .simplifiedChinese }
      if let supported = Self(rawValue: code) { return supported }
    }
    return .english
  }

  static var current: Self {
    resolve(
      preference: UserDefaults.standard.string(forKey: "flutter.openHealth.appLanguage"),
      languages: Locale.preferredLanguages
    )
  }

  var labels: (open: String, quit: String, quitLabel: String, current: String, unavailable: String) {
    switch self {
    case .english:
      return ("Open OpenGlucose", "Quit", "Quit OpenGlucose", "Current reading", "No current reading")
    case .simplifiedChinese:
      return ("打开 OpenGlucose", "退出", "退出 OpenGlucose", "当前读数", "暂无当前读数")
    case .german:
      return ("OpenGlucose öffnen", "Beenden", "OpenGlucose beenden", "Aktueller Messwert", "Kein aktueller Messwert")
    case .spanish:
      return ("Abrir OpenGlucose", "Salir", "Salir de OpenGlucose", "Lectura actual", "Sin lectura actual")
    case .french:
      return ("Ouvrir OpenGlucose", "Quitter", "Quitter OpenGlucose", "Mesure actuelle", "Aucune mesure actuelle")
    }
  }
}

/// An ephemeral view of the same approved string as the status button.
/// No second reading cache, history request, or sensor connection.
final class MenuBarSummary: NSViewController {
  let openButton = NSButton(title: "", target: nil, action: nil)
  let quitButton = NSButton(title: "", target: nil, action: nil)
  let reading = NSTextField(labelWithString: "—")
  let freshness = NSTextField(labelWithString: "")

  override func loadView() {
    let drop = NSImageView()
    drop.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil)
    drop.contentTintColor = .controlAccentColor
    drop.setAccessibilityElement(false)
    let name = NSTextField(labelWithString: "OpenGlucose")
    name.font = .systemFont(ofSize: 13, weight: .medium)
    let header = NSStackView(views: [drop, name])
    header.spacing = 6
    freshness.textColor = .secondaryLabelColor
    openButton.keyEquivalent = "\r"
    quitButton.keyEquivalent = "q"
    quitButton.keyEquivalentModifierMask = .command
    openButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
    let actions = NSStackView(views: [openButton, quitButton])
    actions.widthAnchor.constraint(equalToConstant: 260).isActive = true
    let stack = NSStackView(views: [header, reading, freshness, actions])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
    stack.spacing = 2
    stack.setCustomSpacing(8, after: header)
    stack.setCustomSpacing(16, after: freshness)
    stack.setFrameSize(stack.fittingSize)
    view = stack
  }

  func render(_ text: String?, language: MenuBarLanguage = .current) {
    let labels = language.labels
    openButton.title = labels.open
    openButton.setAccessibilityLabel(labels.open)
    quitButton.title = labels.quit
    quitButton.setAccessibilityLabel(labels.quitLabel)

    // Keep the selected unit and any localized adjustment marker visible.
    let parts = (text ?? "—").split(separator: " ", maxSplits: 1)
    let value = NSMutableAttributedString(string: String(parts[0]), attributes: [
      .font: NSFont.monospacedDigitSystemFont(ofSize: 34, weight: .semibold),
      .foregroundColor: NSColor.labelColor,
    ])
    if parts.count > 1 {
      value.append(NSAttributedString(string: " " + parts[1], attributes: [
        .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        .foregroundColor: NSColor.secondaryLabelColor,
      ]))
    }
    reading.attributedStringValue = value
    freshness.stringValue = text == nil ? labels.unavailable : labels.current
  }
}

/// Keeps the button title, VoiceOver label and native expiry timer in sync.
final class MenuBarReadingDisplay: NSObject {
  private let button: NSButton
  private weak var summary: MenuBarSummary?
  private let appName: String
  private let isUnlockedConsole: () -> Bool
  private var reading: (text: String, deadline: Date)?
  private var lastAcceptedDeadline: Date?
  private var retired: (deadline: Date, untilUptime: TimeInterval)?
  private var expiryTimer: Timer?
  private var sleeping = false
  private var screenLocked = false
  private var sessionInactive = false

  init(button: NSButton, appName: String, isUnlockedConsole: @escaping () -> Bool = {
    let session = CGSessionCopyCurrentDictionary() as? [String: Any]
    return session?[kCGSessionOnConsoleKey as String] as? Bool == true
      && session?["CGSSessionScreenIsLocked"] as? Bool != true
  }) {
    self.button = button
    self.appName = appName
    self.isUnlockedConsole = isUnlockedConsole
    super.init()

    let workspace = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                 NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
      workspace.addObserver(self, selector: #selector(visibilityChanged), name: name, object: nil)
    }
    let distributed = DistributedNotificationCenter.default()
    for name in [Self.locked, Self.unlocked] {
      distributed.addObserver(self, selector: #selector(visibilityChanged), name: name, object: nil,
                              suspensionBehavior: .deliverImmediately)
    }
    NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged),
                                           name: .NSSystemClockDidChange, object: nil)
    refresh()
  }

  private static let locked = Notification.Name("com.apple.screenIsLocked")
  private static let unlocked = Notification.Name("com.apple.screenIsUnlocked")
  // Matches the app's maximum live-reading age. A clock change invalidates
  // the cached relationship between the wall clock and the sample timestamp.
  private static let maximumLifetime: TimeInterval = 10 * 60

  func showSummary(_ next: MenuBarSummary?) {
    summary?.render(nil)
    summary = next
    if next != nil { refresh() }
  }

  @objc func visibilityChanged(_ notification: Notification) {
    switch notification.name {
    case Self.locked: screenLocked = true
    case Self.unlocked: screenLocked = false
    case NSWorkspace.willSleepNotification: sleeping = true
    case NSWorkspace.didWakeNotification: sleeping = false
    case NSWorkspace.sessionDidResignActiveNotification: sessionInactive = true
    case NSWorkspace.sessionDidBecomeActiveNotification: sessionInactive = false
    case .NSSystemClockDidChange:
      if let lastAcceptedDeadline { retire(lastAcceptedDeadline) }
      reading = nil
    default: break
    }
    refresh()
  }

  // A delayed unit/format update must not resurrect the reading after a
  // clock correction. Bound the guard with monotonic time so correcting a
  // severely wrong system date cannot suppress new data indefinitely.
  private func retire(_ deadline: Date) {
    let uptime = ProcessInfo.processInfo.systemUptime
    let previous = retired.flatMap { $0.untilUptime > uptime ? $0.deadline : nil }
    retired = (max(deadline, previous ?? deadline), uptime + Self.maximumLifetime)
  }

  func setReading(_ arguments: Any?) {
    reading = nil
    if let fields = arguments as? [String: Any],
       let text = fields["text"] as? String, text.count <= 32,
       text.range(of: #"\A[0-9]+(?:[.,][0-9]+)? (?:mg/dL|mmol/L)(?: · (?:Adjusted|已调整|Angepasst|Ajustado|Ajusté))?\z"#,
                  options: .regularExpression) != nil,
       let timestamp = fields["expiresAtMs"] as? NSNumber,
       timestamp.doubleValue.isFinite {
      reading = (text, Date(timeIntervalSince1970: timestamp.doubleValue / 1000))
    }
    refresh()
  }

  private func refresh() {
    expiryTimer?.invalidate()
    expiryTimer = nil
    if let guardUntil = retired?.untilUptime, ProcessInfo.processInfo.systemUptime >= guardUntil {
      retired = nil
    }
    if let current = reading {
      let remaining = current.deadline.timeIntervalSinceNow
      let invalidated = retired.map { current.deadline <= $0.deadline } ?? false
      if remaining > 0 && remaining <= Self.maximumLifetime && !invalidated {
        lastAcceptedDeadline = current.deadline
        let timer = Timer(fire: current.deadline, interval: 0, repeats: false) { [weak self] _ in
          self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        expiryTimer = timer
      } else {
        if remaining <= 0, current.deadline == lastAcceptedDeadline { retire(current.deadline) }
        reading = nil
      }
    }

    // Check the console at startup as well as on transitions. The status
    // item belongs to the user's menu bar, never to the login window.
    let visible = !sessionInactive && !sleeping && !screenLocked && isUnlockedConsole()
    let text = visible ? reading?.text : nil
    button.title = text ?? "—"
    button.setAccessibilityLabel(text.map { "\(appName), \($0)" } ?? appName)
    summary?.render(text)
  }

  deinit {
    expiryTimer?.invalidate()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
    NotificationCenter.default.removeObserver(self)
  }
}
