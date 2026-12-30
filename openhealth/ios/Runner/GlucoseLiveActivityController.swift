import Flutter
import Foundation

#if canImport(ActivityKit)
import ActivityKit
#endif

final class GlucoseLiveActivityController {
  static let shared = GlucoseLiveActivityController()

  private let channelName = "com.aidex.cgm/live_activity"
  private let sensitiveLockScreenOptInKey =
    "com.aidex.cgm.live_activity.sensitiveLockScreenOptIn"
  private let defaults = UserDefaults.standard
  private let restrictedState = NativeRestrictedStateStore.shared
  private var channel: FlutterMethodChannel?
  // All Activity<…> operations (lookup, request, update, end) are funneled
  // through this chain so concurrent upsert calls can't each observe an empty
  // Activity.activities and both call Activity.request — which would leave two
  // Live Activities registered for the same sensor.
  private var activityChain: Task<Void, Never> = Task {}
  private let activityChainLock = NSLock()

  private init() {}

  private func serializeActivityWork(_ operation: @escaping () async -> Void) {
    activityChainLock.lock()
    let previous = activityChain
    let next = Task {
      await previous.value
      await operation()
    }
    activityChain = next
    activityChainLock.unlock()
  }

  func configure(with messenger: FlutterBinaryMessenger) {
    guard channel == nil else {
      return
    }
    let methodChannel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: messenger
    )
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    channel = methodChannel
  }

  /// A previous process may have published an unverified advertisement or
  /// omitted the expiry date. Wait for the new session before showing values,
  /// even if the user has opted in to lock-screen glucose.
  func enforceLaunchPrivacy(completion: (() -> Void)? = nil) {
    try? clearPersistedBackgroundPayload()
    guard #available(iOS 16.1, *) else {
      completion?()
      return
    }
    serializeActivityWork {
      for activity in Activity<GlucoseLiveActivityAttributes>.activities {
        await self.end(activity, immediately: true)
      }
      if let completion { DispatchQueue.main.async { completion() } }
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    // Includes lock-screen opt-in, persisted payloads and the BLE target.
    guard LocalEraseGate.allowsWrites() else {
      result(storageError())
      return
    }
    switch call.method {
    case "upsert":
      guard let payload = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "bad_args",
            message: "Expected a payload dictionary.",
            details: nil
          )
        )
        return
      }
      upsert(payload: payload, result: result)
    case "setBackgroundSensor":
      guard let payload = call.arguments as? [String: Any] else {
        result(
          FlutterError(
            code: "bad_args",
            message: "Expected sensor payload dictionary.",
            details: nil
          )
        )
        return
      }
      let sensorName = payload["sensorName"] as? String ?? ""
      let serial = payload["serial"] as? String
      do {
        try AidexBackgroundMonitor.shared.configureTarget(
          sensorName: sensorName,
          serial: serial
        )
        result(true)
      } catch {
        result(storageError())
      }
    case "clearBackgroundSensor":
      var persistenceFailed = false
      do {
        try AidexBackgroundMonitor.shared.clearTarget()
      } catch {
        persistenceFailed = true
      }
      do {
        try clearPersistedBackgroundPayload()
      } catch {
        persistenceFailed = true
      }
      if persistenceFailed {
        result(storageError())
      } else {
        result(true)
      }
    case "getSensitiveContentEnabled":
      result(defaults.bool(forKey: sensitiveLockScreenOptInKey))
    case "setSensitiveContentEnabled":
      guard let enabled = call.arguments as? Bool else {
        result(
          FlutterError(
            code: "bad_args",
            message: "Expected a sensitive-content boolean.",
            details: nil
          )
        )
        return
      }
      setSensitiveContentEnabled(enabled, result: result)
    case "end":
      end(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func setSensitiveContentEnabled(
    _ enabled: Bool,
    result: @escaping FlutterResult
  ) {
    defaults.set(enabled, forKey: sensitiveLockScreenOptInKey)
    guard defaults.synchronize() else {
      failClosedAfterPreferenceFailure(
        result: result,
        error: FlutterError(
          code: "privacy_preference_failed",
          message: "Could not save the Live Activity privacy setting.",
          details: nil
        )
      )
      return
    }
    guard !enabled, #available(iOS 16.1, *) else {
      result(true)
      return
    }

    // Fail closed before Flutter recreates the activity with a redacted
    // payload. This prevents a crash between consent withdrawal and upsert
    // from leaving the previous glucose value visible.
    serializeActivityWork {
      for activity in Activity<GlucoseLiveActivityAttributes>.activities {
        await self.end(activity, immediately: true)
      }
      result(true)
    }
  }

  private func failClosedAfterPreferenceFailure(
    result: @escaping FlutterResult,
    error: FlutterError
  ) {
    // UserDefaults may have accepted the in-memory mutation even when the
    // durable write failed. Force the process back to the private default and
    // remove any activity that might still contain sensitive content.
    defaults.set(false, forKey: sensitiveLockScreenOptInKey)
    _ = defaults.synchronize()
    guard #available(iOS 16.1, *) else {
      result(error)
      return
    }
    serializeActivityWork {
      for activity in Activity<GlucoseLiveActivityAttributes>.activities {
        await self.end(activity, immediately: true)
      }
      result(error)
    }
  }

  private func upsert(payload: [String: Any], result: @escaping FlutterResult) {
    let displayPayload = lockScreenPayload(from: payload)
    do {
      // Persist only display-independent state. A previous glucose value or
      // unit must never seed a new background observation.
      try persistBackgroundPayload(LiveActivityLockScreenRedaction.redact(displayPayload))
    } catch {
      result(storageError())
      return
    }
    guard #available(iOS 16.1, *) else {
      result(false)
      return
    }

    guard let sensorName = displayPayload["sensorName"] as? String, !sensorName.isEmpty else {
      result(
        FlutterError(
          code: "bad_payload",
          message: "Missing sensorName in Live Activity payload.",
          details: nil
        )
      )
      return
    }
    serializeActivityWork {
      guard LocalEraseGate.allowsWrites() else {
        result(self.storageError())
        return
      }
      let state = self.contentState(from: displayPayload)
      do {
        let activity = try await self.upsertActivity(
          sensorName: sensorName,
          state: state
        )
        result(activity.id)
      } catch {
        result(
          FlutterError(
            code: "request_failed",
            message: "Could not update the private Live Activity.",
            details: nil
          )
        )
      }
    }
  }

  /// A background advertisement proves neither glucose nor sample age.
  /// It can retire a stale activity, never supply or renew a reading.
  func expireBackgroundActivityIfNeeded() {
    guard #available(iOS 16.1, *) else { return }
    serializeActivityWork {
      for activity in Activity<GlucoseLiveActivityAttributes>.activities {
        let state: GlucoseLiveActivityAttributes.ContentState
        if #available(iOS 16.2, *) {
          state = activity.content.state
        } else {
          state = activity.contentState
        }
        if state.hasExpiredReading(at: Date()) {
          await self.end(activity, immediately: true)
        }
      }
    }
  }

  private func end(result: @escaping FlutterResult) {
    var persistenceFailed = false
    do {
      try clearPersistedBackgroundPayload()
    } catch {
      persistenceFailed = true
    }
    guard #available(iOS 16.1, *) else {
      if persistenceFailed {
        result(storageError())
      } else {
        result(false)
      }
      return
    }
    let didPersistenceFail = persistenceFailed

    serializeActivityWork {
      for activity in Activity<GlucoseLiveActivityAttributes>.activities {
        await self.end(activity, immediately: true)
      }
      if didPersistenceFail {
        result(self.storageError())
      } else {
        result(true)
      }
    }
  }

  @available(iOS 16.1, *)
  func contentState(from payload: [String: Any]) -> GlucoseLiveActivityAttributes.ContentState {
    let language = LiveActivityLanguage(
      payloadLanguageCode: payload["languageCode"] as? String
    )
    let stageCode = payload["stageCode"] as? String ?? "pending"
    let isWarmup = payload["isWarmup"] as? Bool ?? false
    let lastReadingText = payload["lastReadingText"] as? String ?? "--"
    let stageLabel = nonEmptyString(payload["stageLabel"])
      ?? LiveActivityText.stageLabel(
        stageCode: stageCode,
        isWarmup: isWarmup,
        for: language
      )
    let detailText = nonEmptyString(payload["detailText"])
      ?? LiveActivityText.fallbackDetail(
        stageCode: stageCode,
        isWarmup: isWarmup,
        lastReadingText: lastReadingText,
        for: language
      )
    return GlucoseLiveActivityAttributes.ContentState(
      stageCode: stageCode,
      stageLabel: stageLabel,
      languageCode: language.rawValue,
      isWarmup: isWarmup,
      valueText: payload["valueText"] as? String ?? "--",
      unitText: payload["unitText"] as? String ?? "mg/dL",
      lastReadingText: lastReadingText,
      lifeText: payload["lifeText"] as? String ?? "",
      detailText: detailText,
      trendSymbol: payload["trendSymbol"] as? String ?? "",
      deltaText: payload["deltaText"] as? String ?? "",
      isStale: payload["isStale"] as? Bool ?? false,
      recordedAt: LiveActivityLockScreenRedaction.readingDate(in: payload)
    )
  }

  private func persistBackgroundPayload(_ payload: [String: Any]) throws {
    let sanitized = payload.filter { !($0.value is NSNull) }
    try restrictedState.saveLiveActivityPayload(sanitized)
  }

  /// Glucose is sensitive health data. Until a future settings surface records
  /// an explicit user opt-in, Live Activities show only a generic sensor state.
  /// The opt-in key deliberately defaults to false.
  private func lockScreenPayload(from payload: [String: Any]) -> [String: Any] {
    guard #available(iOS 16.2, *) else {
      // iOS 16.1 cannot schedule activity expiry while the app is suspended.
      return LiveActivityLockScreenRedaction.redact(payload)
    }
    return LiveActivityLockScreenRedaction.apply(
      to: payload,
      sensitiveContentEnabled: defaults.bool(forKey: sensitiveLockScreenOptInKey)
    )
  }

  private func clearPersistedBackgroundPayload() throws {
    try restrictedState.clearLiveActivityPayload()
  }

  private func storageError() -> FlutterError {
    FlutterError(
      code: "restricted_storage_failed",
      message: "Could not update backup-excluded health state.",
      details: nil
    )
  }

  @available(iOS 16.1, *)
  private func requestActivity(
    attributes: GlucoseLiveActivityAttributes,
    state: GlucoseLiveActivityAttributes.ContentState
  ) throws -> Activity<GlucoseLiveActivityAttributes> {
    if #available(iOS 16.2, *) {
      return try Activity.request(
        attributes: attributes,
        content: activityContent(for: state),
        pushType: nil
      )
    }
    return try Activity.request(
      attributes: attributes,
      contentState: state,
      pushType: nil
    )
  }

  @available(iOS 16.1, *)
  private func update(
    _ activity: Activity<GlucoseLiveActivityAttributes>,
    state: GlucoseLiveActivityAttributes.ContentState
  ) async {
    if #available(iOS 16.2, *) {
      await activity.update(activityContent(for: state))
    } else {
      await activity.update(using: state)
    }
  }

  @available(iOS 16.1, *)
  private func upsertActivity(
    sensorName: String,
    state: GlucoseLiveActivityAttributes.ContentState
  ) async throws -> Activity<GlucoseLiveActivityAttributes> {
    if let existing = Activity<GlucoseLiveActivityAttributes>.activities.first(where: {
      $0.attributes.sensorName == sensorName
    }) {
      await update(existing, state: state)
      return existing
    }

    for activity in Activity<GlucoseLiveActivityAttributes>.activities {
      await end(activity, immediately: true)
    }

    // A previous activity may have taken time to finish.
    guard LocalEraseGate.allowsWrites() else {
      throw NativeRestrictedStateStoreError.notInitialized
    }
    let attributes = GlucoseLiveActivityAttributes(sensorName: sensorName)
    return try requestActivity(attributes: attributes, state: state)
  }

  @available(iOS 16.1, *)
  private func end(
    _ activity: Activity<GlucoseLiveActivityAttributes>,
    immediately: Bool
  ) async {
    let dismissalPolicy: ActivityUIDismissalPolicy = immediately ? .immediate : .default
    if #available(iOS 16.2, *) {
      await activity.end(nil, dismissalPolicy: dismissalPolicy)
    } else {
      await activity.end(using: nil, dismissalPolicy: dismissalPolicy)
    }
  }

  @available(iOS 16.2, *)
  func activityContent(
    for state: GlucoseLiveActivityAttributes.ContentState
  ) -> ActivityContent<GlucoseLiveActivityAttributes.ContentState> {
    let staleDate = state.recordedAt?.addingTimeInterval(10 * 60)
    return ActivityContent(
      state: state,
      staleDate: staleDate,
      relevanceScore: 1.0
    )
  }

  private func nonEmptyString(_ value: Any?) -> String? {
    guard let text = value as? String else {
      return nil
    }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}

/// Removes health and sensor identifiers before content reaches ActivityKit.
/// A validated warmup countdown is device state rather than a glucose value,
/// so it remains useful on the lock screen without requiring the separate
/// sensitive-glucose opt-in.
enum LiveActivityLockScreenRedaction {
  static func readingDate(in payload: [String: Any]) -> Date? {
    guard let value = payload["recordedAtIso8601"] as? String else { return nil }
    // Dart emits UTC timestamps with three or six fractional digits.
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = formatter.date(from: value) { return date }
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: value)
  }

  static func apply(
    to payload: [String: Any],
    sensitiveContentEnabled: Bool,
    now: Date = Date()
  ) -> [String: Any] {
    guard sensitiveContentEnabled,
          payload["stageCode"] as? String == "live",
          payload["isWarmup"] as? Bool != true,
          payload["isStale"] as? Bool == false,
          let recordedAt = readingDate(in: payload),
          LiveActivityReadingTime.isCurrent(recordedAt, at: now) else {
      return redact(payload)
    }
    var brandedPayload = payload
    brandedPayload["sensorName"] = "OpenGlucose"
    brandedPayload["languageCode"] = LiveActivityLanguage(
      payloadLanguageCode: payload["languageCode"] as? String
    ).rawValue
    brandedPayload["isWarmup"] = payload["isWarmup"] as? Bool ?? false
    return brandedPayload
  }

  static func redact(_ payload: [String: Any]) -> [String: Any] {
    let stageCode = payload["stageCode"] as? String ?? "pending"
    let language = LiveActivityLanguage(
      payloadLanguageCode: payload["languageCode"] as? String
    )

    if let remainingMinutes = validatedWarmupMinutes(in: payload) {
      return [
        "sensorName": "OpenGlucose",
        "stageCode": "progress",
        "stageLabel": LiveActivityText.sensorWarmingUp(for: language),
        "languageCode": language.rawValue,
        "isWarmup": true,
        "valueText": String(remainingMinutes),
        "unitText": "min",
        "lastReadingText": "--",
        "lifeText": "",
        "detailText": LiveActivityText.sensorWarmingUp(for: language),
        "trendSymbol": "",
        "deltaText": "",
        "isStale": false,
      ]
    }

    return [
      "sensorName": "OpenGlucose",
      "stageCode": stageCode,
      "stageLabel": LiveActivityText.stageLabel(
        stageCode: stageCode,
        isWarmup: false,
        for: language
      ),
      "languageCode": language.rawValue,
      "isWarmup": false,
      "valueText": "--",
      "unitText": "",
      "lastReadingText": "--",
      "lifeText": "",
      "detailText": LiveActivityText.openAppToViewGlucose(for: language),
      "trendSymbol": "",
      "deltaText": "",
      "isStale": payload["isStale"] as? Bool ?? false,
    ]
  }

  private static func validatedWarmupMinutes(in payload: [String: Any]) -> Int? {
    LiveActivityWarmup.minutes(
      stageCode: payload["stageCode"] as? String,
      isWarmup: payload["isWarmup"] as? Bool == true,
      value: payload["valueText"] as? String,
      unit: payload["unitText"] as? String,
      lastReading: payload["lastReadingText"] as? String,
      hasTimestamp: payload["recordedAtIso8601"] != nil
    )
  }
}
