import Flutter
import Foundation
import UserNotifications

/// Only the static localized copy from the Dart allowlist reaches the OS.
/// The request carries no event metadata or custom user info.
struct ExperimentReminder {
  static let identifier = "com.openglucose.app.reminder"
  let deadline: Date
  let body: String

  init?(_ arguments: Any?) {
    guard let args = arguments as? [String: Any], args.count == 2,
      let milliseconds = args["at"] as? Int64,
      let body = args["body"] as? String, body.count <= 120,
      !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { return nil }
    self.deadline = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
    self.body = body
  }

  func request(now: Date) -> UNNotificationRequest? {
    let delay = deadline.timeIntervalSince(now)
    guard delay >= 1, delay <= 2 * 60 * 60 else { return nil }
    let content = UNMutableNotificationContent()
    content.title = "OpenGlucose"
    content.body = body
    return UNNotificationRequest(
      identifier: Self.identifier, content: content,
      trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
    )
  }
}

/// Main-queue tickets cover authorization dialogs. Once the OS has received
/// an add, erasure must also wait for its callback before removing requests.
final class ReminderSubmissions {
  private(set) var generation = 0
  private let submitted = DispatchGroup()
  private let allowsWrites: () -> Bool

  init(allowsWrites: @escaping () -> Bool = { LocalEraseGate.allowsWrites() }) {
    self.allowsWrites = allowsWrites
  }

  func cancel() { generation += 1 }

  func submit(
    ticket: Int,
    add: (@escaping (Error?) -> Void) -> Void,
    result: @escaping (Bool) -> Void
  ) {
    guard generation == ticket, allowsWrites() else {
      result(false)
      return
    }
    submitted.enter()
    add { error in
      DispatchQueue.main.async {
        self.submitted.leave()
        result(self.generation == ticket && error == nil && self.allowsWrites())
      }
    }
  }

  func cancelAndDrain(_ completion: @escaping () -> Void) {
    cancel()
    submitted.notify(queue: .main, execute: completion)
  }
}

final class ExperimentReminderChannel: NSObject, UNUserNotificationCenterDelegate {
  private let channel: FlutterMethodChannel
  private let center = UNUserNotificationCenter.current()
  private let submissions = ReminderSubmissions()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.openglucose.app/experiment_reminder", binaryMessenger: messenger
    )
    super.init()
    if center.delegate == nil { center.delegate = self }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
        return
      }
      switch call.method {
      case "schedule":
        self.schedule(call.arguments, result: result)
      case "cancel":
        self.cancel()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func cancel() {
    submissions.cancel()
    let ids = [ExperimentReminder.identifier]
    center.removePendingNotificationRequests(withIdentifiers: ids)
    center.removeDeliveredNotifications(withIdentifiers: ids)
  }

  func suspendForErase(completion: @escaping (Bool) -> Void) {
    submissions.cancelAndDrain { [center] in
      center.removeAllPendingNotificationRequests()
      center.removeAllDeliveredNotifications()
      center.getPendingNotificationRequests { pending in
        center.getDeliveredNotifications { delivered in
          DispatchQueue.main.async { completion(pending.isEmpty && delivered.isEmpty) }
        }
      }
    }
  }

  private func schedule(_ arguments: Any?, result: @escaping FlutterResult) {
    guard LocalEraseGate.allowsWrites(),
      let reminder = ExperimentReminder(arguments), reminder.request(now: Date()) != nil
    else {
      result(false)
      return
    }
    cancel()
    let ticket = submissions.generation
    center.requestAuthorization(options: [.alert]) { granted, error in
      // Authorization may complete after the user cancelled the experiment,
      // chose another reminder or passed the original deadline.
      DispatchQueue.main.async {
        guard granted, error == nil,
          let request = reminder.request(now: Date())
        else {
          result(false)
          return
        }
        self.submissions.submit(
          ticket: ticket,
          add: { self.center.add(request, withCompletionHandler: $0) },
          result: { result($0) }
        )
      }
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let allowed = notification.request.identifier == ExperimentReminder.identifier &&
      LocalEraseGate.allowsWrites()
    completionHandler(allowed ? [.banner] : [])
  }
}
