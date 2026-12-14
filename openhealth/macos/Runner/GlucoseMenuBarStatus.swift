import Cocoa
import FlutterMacOS

/// Displays only the transient, formatted value selected by the Flutter app.
final class GlucoseMenuBarStatus: NSObject {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let channel: FlutterMethodChannel
  private let display: MenuBarReadingDisplay?

  init(messenger: FlutterBinaryMessenger, window: MainFlutterWindow) {
    channel = FlutterMethodChannel(name: "com.openglucose.app/macos_status", binaryMessenger: messenger)
    let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? "OpenGlucose"
    display = item.button.map { MenuBarReadingDisplay(button: $0, appName: appName) }
    super.init()
    if let button = item.button {
      button.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil)
      button.imagePosition = .imageLeading
      button.target = window
      button.action = #selector(MainFlutterWindow.showPreview)
      button.toolTip = appName
    }
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setReading" else { result(FlutterMethodNotImplemented); return }
      self?.display?.setReading(call.arguments)
      result(nil)
    }
  }

  deinit {
    channel.setMethodCallHandler(nil)
    NSStatusBar.system.removeStatusItem(item)
  }
}

/// Keeps the button title, VoiceOver label and native expiry timer in sync.
final class MenuBarReadingDisplay: NSObject {
  private let button: NSButton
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
       text.range(of: #"\A[0-9]+(?:[.,][0-9]+)? (?:mg/dL|mmol/L)(?: · (?:Adjusted|已调整))?\z"#,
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
  }

  deinit {
    expiryTimer?.invalidate()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
    NotificationCenter.default.removeObserver(self)
  }
}
