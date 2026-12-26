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

final class ExperimentReminderChannel: NSObject, UNUserNotificationCenterDelegate {
  private let channel: FlutterMethodChannel
  private let center = UNUserNotificationCenter.current()
  private var generation = 0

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
    generation += 1
    let ids = [ExperimentReminder.identifier]
    center.removePendingNotificationRequests(withIdentifiers: ids)
    center.removeDeliveredNotifications(withIdentifiers: ids)
  }

  private func schedule(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let reminder = ExperimentReminder(arguments), reminder.request(now: Date()) != nil
    else {
      result(false)
      return
    }
    cancel()
    let ticket = generation
    center.requestAuthorization(options: [.alert]) { granted, error in
      // Authorization may complete after the user cancelled the experiment,
      // chose another reminder or passed the original deadline.
      DispatchQueue.main.async {
        guard self.generation == ticket, granted, error == nil,
          let request = reminder.request(now: Date())
        else {
          result(false)
          return
        }
        self.center.add(request) { error in
          DispatchQueue.main.async {
            result(self.generation == ticket && error == nil)
          }
        }
      }
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler(notification.request.identifier == ExperimentReminder.identifier ? [.banner] : [])
  }
}
