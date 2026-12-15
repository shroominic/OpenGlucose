import Cocoa
import FlutterMacOS

/// Displays a transient summary of the current session on an unlocked Mac.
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
      button.image = MenuBarSummary.mark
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
      return ("Open app", "Quit", "Quit OpenGlucose", "Current reading", "No current reading")
    case .simplifiedChinese:
      return ("打开应用", "退出", "退出 OpenGlucose", "当前读数", "暂无当前读数")
    case .german:
      return ("App öffnen", "Beenden", "OpenGlucose beenden", "Aktueller Messwert", "Kein aktueller Messwert")
    case .spanish:
      return ("Abrir app", "Salir", "Salir de OpenGlucose", "Lectura actual", "Sin lectura actual")
    case .french:
      return ("Ouvrir l’app", "Quitter", "Quitter OpenGlucose", "Mesure actuelle", "Aucune mesure actuelle")
    }
  }

  func age(_ minutes: Int) -> String {
    switch self {
    case .english: return minutes == 0 ? "Just now" : "\(minutes) min ago"
    case .simplifiedChinese: return minutes == 0 ? "刚刚" : "\(minutes) 分钟前"
    case .german: return minutes == 0 ? "Gerade eben" : "Vor \(minutes) Min."
    case .spanish: return minutes == 0 ? "Ahora mismo" : "Hace \(minutes) min"
    case .french: return minutes == 0 ? "À l’instant" : "Il y a \(minutes) min"
    }
  }
}

/// A drawing in unit coordinates, never an array of glucose records.
struct MenuTracePoint {
  let point: CGPoint
  let connects: Bool

  static func decode(_ value: Any?) -> [Self] {
    guard let rows = value as? [[Double]], (3...61).contains(rows.count) else { return [] }
    var points = [Self]()
    for row in rows {
      guard row.count == 3, (0...1).contains(row[0]), (0...1).contains(row[1]),
            row[2] == 0 || row[2] == 1,
            row[0] > (points.last?.point.x ?? -1),
            !points.isEmpty || row[2] == 0 else { return [] }
      points.append(Self(point: CGPoint(x: row[0], y: row[1]), connects: row[2] == 1))
    }
    guard points.last?.point.x == 1, points.contains(where: { $0.connects }) else { return [] }
    return points
  }
}

final class MenuTraceView: NSView {
  var points = [MenuTracePoint]() {
    didSet { needsDisplay = true }
  }
  override var isFlipped: Bool { true }

  override func draw(_ dirtyRect: NSRect) {
    guard !points.isEmpty else { return }
    let rect = bounds.insetBy(dx: 5, dy: 5)
    let stroke = NSBezierPath()
    stroke.lineWidth = 1.8
    stroke.lineJoinStyle = .round
    stroke.lineCapStyle = .round
    let ink = NSColor.labelColor
    for (i, sample) in points.enumerated() {
      let point = NSPoint(
        x: rect.minX + sample.point.x * rect.width,
        y: rect.minY + sample.point.y * rect.height
      )
      if sample.connects {
        stroke.line(to: point)
      } else {
        stroke.move(to: point)
        if i + 1 < points.count && !points[i + 1].connects {
          ink.setFill()
          NSBezierPath(ovalIn: NSRect(x: point.x - 1, y: point.y - 1, width: 2, height: 2)).fill()
        }
      }
    }
    ink.withAlphaComponent(0.85).setStroke()
    stroke.stroke()
    let end = stroke.currentPoint
    for (radius, alpha): (CGFloat, CGFloat) in [(5, 0.16), (2.8, 1)] {
      ink.withAlphaComponent(alpha).setFill()
      NSBezierPath(ovalIn: NSRect(x: end.x - radius, y: end.y - radius,
                                 width: 2 * radius, height: 2 * radius)).fill()
    }
  }
}

/// The view only holds display data while the popover is visible.
final class MenuBarSummary: NSViewController {
  let openButton = NSButton(title: "", target: nil, action: nil)
  let quitButton = NSButton(title: "", target: nil, action: nil)
  let reading = NSTextField(labelWithString: "—")
  let freshness = NSTextField(labelWithString: "")
  let change = NSTextField(labelWithString: "")
  let trace = MenuTraceView()
  let adjustment = NSTextField(labelWithString: "")
  private let stack = NSStackView()
  private let graph = NSStackView()
  private let startTime = NSTextField(labelWithString: "")
  private let endTime = NSTextField(labelWithString: "")

  // Match the cutout mark in the Glance sidebar and use the system tint.
  static let mark: NSImage = {
    let size = NSSize(width: 16, height: 16)
    let image = NSImage(size: size, flipped: false) { rect in
      let shape = NSBezierPath(ovalIn: rect)
      shape.append(NSBezierPath(roundedRect: NSRect(x: 10, y: 6, width: 4, height: 4),
                                xRadius: 0.7, yRadius: 0.7))
      shape.windingRule = .evenOdd
      NSColor.black.setFill()
      shape.fill()
      return true
    }
    image.isTemplate = true
    return image
  }()

  override func loadView() {
    let width: CGFloat = 268
    func row(_ views: [NSView]) -> NSStackView {
      let stack = NSStackView(views: views)
      stack.orientation = .horizontal
      stack.alignment = .centerY
      stack.spacing = 6
      stack.widthAnchor.constraint(equalToConstant: width).isActive = true
      return stack
    }
    let logo = NSImageView(image: Self.mark)
    logo.contentTintColor = .labelColor
    logo.setAccessibilityElement(false)
    let name = NSTextField(labelWithString: "OpenGlucose")
    name.font = .systemFont(ofSize: 13, weight: .semibold)
    freshness.textColor = .secondaryLabelColor
    freshness.font = .systemFont(ofSize: 12)
    let header = row([logo, name, NSView(), freshness])
    change.font = .monospacedDigitSystemFont(ofSize: 17, weight: .medium)
    change.textColor = .secondaryLabelColor
    adjustment.font = .systemFont(ofSize: 11, weight: .medium)
    adjustment.textColor = .secondaryLabelColor
    let meta = NSStackView(views: [change, adjustment])
    meta.orientation = .vertical
    meta.alignment = .trailing
    meta.spacing = 2
    let value = row([reading, NSView(), meta])

    for label in [startTime, endTime] {
      label.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
      label.textColor = .secondaryLabelColor
    }
    let times = row([startTime, NSView(), endTime])
    graph.orientation = .vertical
    graph.spacing = 3
    graph.addArrangedSubview(trace)
    graph.addArrangedSubview(times)
    trace.widthAnchor.constraint(equalToConstant: width).isActive = true
    trace.heightAnchor.constraint(equalToConstant: 48).isActive = true
    trace.setAccessibilityElement(false)

    let divider = NSBox()
    divider.boxType = .separator
    divider.widthAnchor.constraint(equalToConstant: width).isActive = true
    for button in [openButton, quitButton] {
      button.isBordered = false
      button.bezelStyle = .inline
      button.heightAnchor.constraint(equalToConstant: 24).isActive = true
    }
    openButton.keyEquivalent = "\r"
    openButton.image = NSImage(systemSymbolName: "arrow.up.right", accessibilityDescription: nil)
    openButton.imagePosition = .imageTrailing
    openButton.contentTintColor = .labelColor
    quitButton.keyEquivalent = "q"
    quitButton.keyEquivalentModifierMask = .command
    let actions = row([openButton, NSView(), quitButton])
    [header, value, graph, divider, actions].forEach(stack.addArrangedSubview)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.edgeInsets = NSEdgeInsets(top: 17, left: 18, bottom: 10, right: 18)
    stack.spacing = 8
    stack.setCustomSpacing(12, after: graph)
    stack.setCustomSpacing(6, after: divider)
    // AppKit constrains the root view to its preferred content size. Measure
    // a separate stack so hiding the trace can shrink an expanded popover.
    view = NSView()
    view.addSubview(stack)
    stack.autoresizingMask = [.width, .height]
    resize()
  }

  private func resize() {
    guard isViewLoaded else { return }
    let size = stack.fittingSize
    if view.frame.size != size { view.setFrameSize(size) }
    if preferredContentSize != size { preferredContentSize = size }
  }

  func render(_ text: String?, language: MenuBarLanguage = .current, age: Int? = nil,
              trend: String = "", points: [MenuTracePoint] = [], recordedAt: Date? = nil) {
    let labels = language.labels
    func action(_ button: NSButton, _ title: String, _ color: NSColor, _ weight: NSFont.Weight) {
      button.attributedTitle = NSAttributedString(string: title, attributes: [
        .font: NSFont.systemFont(ofSize: 13, weight: weight), .foregroundColor: color,
      ])
    }
    action(openButton, labels.open, .labelColor, .medium)
    openButton.setAccessibilityLabel(labels.open)
    action(quitButton, labels.quit, .secondaryLabelColor, .regular)
    quitButton.setAccessibilityLabel(labels.quitLabel)
    let components = (text ?? "—").components(separatedBy: " · ")
    adjustment.stringValue = components.count == 2 ? components[1] : ""
    adjustment.isHidden = adjustment.stringValue.isEmpty
    let parts = components[0].split(separator: " ", maxSplits: 1)
    let value = NSMutableAttributedString(string: String(parts[0]), attributes: [
      .font: NSFont.monospacedDigitSystemFont(ofSize: parts[0].count > 4 ? 34 : 42, weight: .semibold),
      .foregroundColor: NSColor.labelColor,
    ])
    if parts.count > 1 {
      value.append(NSAttributedString(string: " " + parts[1], attributes: [
        .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        .foregroundColor: NSColor.secondaryLabelColor,
      ]))
    }
    reading.attributedStringValue = value
    change.stringValue = text == nil ? "" : trend
    change.isHidden = change.stringValue.isEmpty
    freshness.stringValue = text == nil ? labels.unavailable : age.map(language.age) ?? labels.current
    if text != nil, !points.isEmpty, let recordedAt {
      trace.points = points
      let clock = DateFormatter()
      clock.locale = Locale(identifier: language.rawValue)
      clock.timeStyle = .short
      startTime.stringValue = clock.string(from: recordedAt.addingTimeInterval(-3600))
      endTime.stringValue = clock.string(from: recordedAt)
      graph.isHidden = false
    } else {
      trace.points = []
      startTime.stringValue = ""
      endTime.stringValue = ""
      graph.isHidden = true
    }
    resize()
  }
}

/// Keeps the button title, VoiceOver label and native expiry timer in sync.
final class MenuBarReadingDisplay: NSObject {
  private let button: NSButton
  private weak var summary: MenuBarSummary?
  private let appName: String
  private let isUnlockedConsole: () -> Bool
  private struct Reading {
    let text: String
    let deadline: Date
    let recordedAt: Date?
    let change: (text: String, deadline: Date)?
    let points: [MenuTracePoint]
  }
  private var reading: Reading?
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
    refresh()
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
      let deadline = Date(timeIntervalSince1970: timestamp.doubleValue / 1000)
      let recordedAt = (fields["recordedAtMs"] as? NSNumber).map {
        Date(timeIntervalSince1970: $0.doubleValue / 1000)
      }
      if fields["recordedAtMs"] != nil {
        guard let recordedAt, recordedAt <= Date(), deadline > recordedAt,
              deadline.timeIntervalSince(recordedAt) <= Self.maximumLifetime else {
          refresh()
          return
        }
      }
      var change: (text: String, deadline: Date)?
      if recordedAt != nil,
         let trend = fields["trend"] as? String, ["↑↑", "↑", "↗", "→", "↘", "↓", "↓↓"].contains(trend),
         let delta = fields["delta"] as? String,
         delta.isEmpty || delta.range(of: #"\A[+-][0-9]{1,4}(?:[.,][0-9])?\z"#, options: .regularExpression) != nil,
         let expiry = fields["trendExpiresAtMs"] as? NSNumber {
        let limit = Date(timeIntervalSince1970: expiry.doubleValue / 1000)
        if limit <= deadline && limit > Date() {
          change = (delta.isEmpty ? trend : "\(trend) \(delta)", limit)
        }
      }
      reading = Reading(text: text, deadline: deadline, recordedAt: recordedAt, change: change,
                        points: recordedAt == nil ? [] : MenuTracePoint.decode(fields["trace"]))
    }
    refresh()
  }

  private func refresh() {
    expiryTimer?.invalidate()
    expiryTimer = nil
    if let guardUntil = retired?.untilUptime, ProcessInfo.processInfo.systemUptime >= guardUntil {
      retired = nil
    }
    let visible = !sessionInactive && !sleeping && !screenLocked && isUnlockedConsole()
    let now = Date()
    var age: Int?
    var trend = ""
    if let current = reading {
      let remaining = current.deadline.timeIntervalSince(now)
      let invalidated = retired.map { current.deadline <= $0.deadline } ?? false
      if remaining > 0 && remaining <= Self.maximumLifetime && !invalidated {
        lastAcceptedDeadline = current.deadline
        var next = current.deadline
        if visible, summary != nil, let at = current.recordedAt {
          let minutes = max(0, Int(now.timeIntervalSince(at) / 60))
          age = minutes
          next = min(next, at.addingTimeInterval(Double(minutes + 1) * 60))
          if let change = current.change, change.deadline > now {
            trend = change.text
            next = min(next, change.deadline)
          }
        }
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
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
    let current = visible ? reading : nil
    let text = current?.text
    button.title = text ?? "—"
    button.setAccessibilityLabel(text.map { "\(appName), \($0)" } ?? appName)
    summary?.render(text, age: age, trend: trend, points: current?.points ?? [],
                    recordedAt: current?.recordedAt)
  }

  deinit {
    expiryTimer?.invalidate()
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
    NotificationCenter.default.removeObserver(self)
  }
}
