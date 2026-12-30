import Foundation
import HealthKit
import ImageIO
@testable import Runner
import CoreImage
import Vision
import UserNotifications
import UIKit
import XCTest

final class RunnerTests: XCTestCase {
  func testEraseGateRejectsPartialIntentAndClearsOnlyOwnedSettings() throws {
    let support = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let product = support.appendingPathComponent("OpenGlucose")
    try FileManager.default.createDirectory(at: product, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: support) }
    XCTAssertFalse(try LocalEraseGate.pending(applicationSupport: support))
    let marker = product.appendingPathComponent("erase-v1.pending")
    try Data("partial".utf8).write(to: marker)
    XCTAssertThrowsError(try LocalEraseGate.pending(applicationSupport: support))
    XCTAssertFalse(LocalEraseGate.allowsWrites(applicationSupport: support))
    try Data("openglucose-erase-v1".utf8).write(to: marker)
    XCTAssertTrue(try LocalEraseGate.pending(applicationSupport: support))
    XCTAssertFalse(LocalEraseGate.allowsWrites(applicationSupport: support))
    let domain = UUID().uuidString
    let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    defaults.set(true, forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey)
    defaults.set(true, forKey: "other")
    XCTAssertTrue(LocalEraseGate.clearSettings(defaults))
    XCTAssertNil(defaults.object(forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey))
    XCTAssertTrue(defaults.bool(forKey: "other"))
    XCTAssertFalse(LocalEraseGate.allowsWrites(applicationSupport: support))
    try FileManager.default.removeItem(at: marker)
    XCTAssertTrue(LocalEraseGate.allowsWrites(applicationSupport: support))
  }

  @MainActor
  func testEraseDrainsSubmittedRemindersAndRevokesLateAuthorizations() throws {
    var allowed = true
    let requests = ReminderSubmissions { allowed }
    let oldTicket = requests.generation
    var pending: ((Error?) -> Void)?
    var accepted: [Bool] = []
    requests.submit(ticket: oldTicket, add: { pending = $0 }, result: { accepted.append($0) })
    let finish = try XCTUnwrap(pending)
    allowed = false
    let drained = expectation(description: "Final removal waits for the pending OS add")
    requests.cancelAndDrain {
      XCTAssertEqual(accepted, [false, false])
      drained.fulfill()
    }
    requests.submit(
      ticket: requests.generation,
      add: { _ in XCTFail("The pending marker must block new work") },
      result: { accepted.append($0) }
    )
    DispatchQueue.main.async { finish(nil) }
    wait(for: [drained], timeout: 2)

    allowed = true
    requests.submit(
      ticket: oldTicket,
      add: { _ in XCTFail("An old authorization cannot outlive erasure") },
      result: { XCTAssertFalse($0) }
    )
    let fresh = expectation(description: "A fresh session can schedule")
    requests.submit(ticket: requests.generation, add: { $0(nil) }) { success in
      XCTAssertTrue(success)
      fresh.fulfill()
    }
    wait(for: [fresh], timeout: 2)
  }

  @MainActor
  func testEraseRequiresBothDisplayCleanupsAndPropagatesFailure() {
    for remindersFirst in [false, true] {
      var finishNotifications: ((Bool) -> Void)?
      var finishActivities: (() -> Void)?
      let done = expectation(description: "Display cleanup finished")
      var bothFinished = false
      LocalEraseGate.clearDisplays(
        cancelReminders: { finishNotifications = $0 },
        endActivities: { finishActivities = $0 }
      ) { success in
        XCTAssertTrue(bothFinished)
        XCTAssertEqual(success, remindersFirst)
        done.fulfill()
      }
      if remindersFirst { finishNotifications?(true) } else { finishActivities?() }
      DispatchQueue.main.async {
        bothFinished = true
        if remindersFirst { finishActivities?() } else { finishNotifications?(false) }
      }
      wait(for: [done], timeout: 2)
    }
  }

  @MainActor
  func testAppSnapshotCoverIsOpaqueReusableAndRemovable() throws {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let content = UIView(frame: window.bounds)
    window.addSubview(content)
    let cover = AppSnapshotCover()
    cover.show(in: window)
    let shield = try XCTUnwrap(window.subviews.last)
    XCTAssertFalse(shield === content)
    XCTAssertEqual(shield.frame, window.bounds)
    XCTAssertTrue(shield.isOpaque)
    XCTAssertEqual(shield.backgroundColor, .systemBackground)
    XCTAssertTrue(shield.accessibilityElementsHidden)
    cover.show(in: window)
    XCTAssertTrue(window.subviews.last === shield)
    cover.hide()
    XCTAssertNil(shield.superview)
    XCTAssertTrue(window.subviews.last === content)
  }

  func testAppPrivacyManifestIncludesRequiredReasons() throws {
    let host = Bundle(for: AppDelegate.self)
    let url = try XCTUnwrap(host.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
    let plist = try PropertyListSerialization.propertyList(
      from: Data(contentsOf: url), format: nil
    )
    let manifest = try XCTUnwrap(plist as? [String: Any])
    XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
    let apis = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
    for (category, reason) in [("UserDefaults", "CA92.1"), ("FileTimestamp", "C617.1")] {
      let api = apis.first {
        $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategory" + category
      }
      let reasons = try XCTUnwrap(api?["NSPrivacyAccessedAPITypeReasons"] as? [String])
      XCTAssertTrue(reasons.contains(reason))
    }
  }

  private var directoryURL: URL!
  private var defaults: UserDefaults!
  private var defaultsSuite: String!

  func testExperimentReminderIsOneGenericRequestAndRechecksTheDeadline() throws {
    let at: Int64 = 2_000_000_000_000
    let body = "Your next step is ready."
    let reminder = try XCTUnwrap(ExperimentReminder(["at": NSNumber(value: at), "body": body]))
    let date = Date(timeIntervalSince1970: Double(at) / 1000)
    XCTAssertNil(reminder.request(now: date))
    XCTAssertNil(reminder.request(now: date.addingTimeInterval(-7201)))
    let request = try XCTUnwrap(reminder.request(now: date.addingTimeInterval(-1200)))
    let trigger = try XCTUnwrap(request.trigger as? UNTimeIntervalNotificationTrigger)
    XCTAssertFalse(trigger.repeats)
    XCTAssertEqual(trigger.timeInterval, 1200)
    XCTAssertEqual(request.content.title, "OpenGlucose")
    XCTAssertEqual(request.content.body, body)
    XCTAssertTrue(request.content.userInfo.isEmpty)
    XCTAssertNil(ExperimentReminder(["at": at, "body": body, "extra": "unexpected"]))
    XCTAssertNil(ExperimentReminder(["at": at, "body": " "]))
    XCTAssertNil(ExperimentReminder(["at": "later", "body": body]))
  }

  override func setUpWithError() throws {
    defaultsSuite = "com.openglucose.tests.\(UUID().uuidString)"
    defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsSuite))
    defaults.removePersistentDomain(forName: defaultsSuite)
    directoryURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("openglucose-native-state-\(UUID().uuidString)")
  }

  override func tearDownWithError() throws {
    defaults.removePersistentDomain(forName: defaultsSuite)
    try? FileManager.default.removeItem(at: directoryURL)
  }

  func testLegacyDefaultsArePurgedAndOnlyTargetIsMigrated() throws {
    defaults.set(
      "AiDEX sensor",
      forKey: NativeRestrictedStateStore.legacySensorNameKey
    )
    defaults.set(
      " serial-123 ",
      forKey: NativeRestrictedStateStore.legacySensorSerialKey
    )
    defaults.set(
      ["sensorName": "AiDEX sensor", "valueText": "147"],
      forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
    )
    let store = makeStore()

    try store.initializeAndPurgeLegacyDefaults()

    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacySensorNameKey
      )
    )
    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacySensorSerialKey
      )
    )
    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
      )
    )
    XCTAssertEqual(
      try store.backgroundTarget(),
      NativeBackgroundSensorTarget(
        sensorName: "AiDEX sensor",
        serial: "SERIAL-123"
      )
    )
    XCTAssertNil(try store.liveActivityPayload())

    let fileURL = try store.storageFileURL()
    let source = try String(contentsOf: fileURL, encoding: .utf8)
    XCTAssertFalse(source.contains("147"))
    XCTAssertEqual(
      try fileURL.resourceValues(
        forKeys: [.isExcludedFromBackupKey]
      ).isExcludedFromBackup,
      true
    )
    XCTAssertEqual(
      try directoryURL.resourceValues(
        forKeys: [.isExcludedFromBackupKey]
      ).isExcludedFromBackup,
      true
    )
  }

  func testLegacyPayloadIsPurgedBeforeAStoredFileIsLoaded() throws {
    try FileManager.default.createDirectory(
      at: directoryURL,
      withIntermediateDirectories: true
    )
    let fileURL = directoryURL.appendingPathComponent(
      "restricted-native-state.json"
    )
    try Data("not-json".utf8).write(to: fileURL)
    defaults.set(
      ["valueText": "221"],
      forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
    )
    defaults.set(
      "sensor-that-must-be-rescanned",
      forKey: NativeRestrictedStateStore.legacySensorNameKey
    )
    defaults.set(
      "serial-that-must-be-rescanned",
      forKey: NativeRestrictedStateStore.legacySensorSerialKey
    )
    let store = makeStore()

    XCTAssertThrowsError(try store.initializeAndPurgeLegacyDefaults())

    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
      )
    )
    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacySensorNameKey
      )
    )
    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacySensorSerialKey
      )
    )
    XCTAssertEqual(
      try String(contentsOf: fileURL, encoding: .utf8),
      "not-json"
    )
  }

  func testNativeMutationsStayInVersionedBackupExcludedFile() throws {
    let store = makeStore()
    try store.initializeAndPurgeLegacyDefaults()

    try store.saveBackgroundTarget(sensorName: "Sensor", serial: "abc")
    try store.saveLiveActivityPayload([
      "sensorName": "OpenGlucose",
      "valueText": "--",
      "detailText": "Open the app to view your glucose",
      "isStale": false,
    ])

    XCTAssertEqual(
      try store.backgroundTarget(),
      NativeBackgroundSensorTarget(sensorName: "Sensor", serial: "ABC")
    )
    XCTAssertEqual(
      try store.liveActivityPayload()?["valueText"] as? String,
      "--"
    )
    let fileURL = try store.storageFileURL()
    let data = try Data(contentsOf: fileURL)
    let envelope = try XCTUnwrap(
      JSONSerialization.jsonObject(with: data) as? [String: Any]
    )
    XCTAssertEqual(envelope["schemaVersion"] as? Int, 1)
    XCTAssertEqual(
      try fileURL.resourceValues(
        forKeys: [.isExcludedFromBackupKey]
      ).isExcludedFromBackup,
      true
    )
  }

  func testFailedMigrationPurgesDefaultsAndLeavesNoUnexcludedState() throws {
    defaults.set(
      "sensor-that-must-be-rescanned",
      forKey: NativeRestrictedStateStore.legacySensorNameKey
    )
    defaults.set(
      ["valueText": "199"],
      forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
    )
    let store = NativeRestrictedStateStore(
      storageDirectoryURL: directoryURL,
      defaults: defaults,
      backupExclusionVerifier: { url in
        if url.lastPathComponent == "restricted-native-state.json" {
          throw NativeRestrictedStateStoreError.backupExclusionFailed
        }
      }
    )

    XCTAssertThrowsError(try store.initializeAndPurgeLegacyDefaults())

    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacySensorNameKey
      )
    )
    XCTAssertNil(
      defaults.object(
        forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
      )
    )
    XCTAssertFalse(
      FileManager.default.fileExists(atPath: try store.storageFileURL().path)
    )
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: try store.storageFileURL().path + ".next"
      )
    )
  }

  func testFailedLegacySynchronizationBlocksInitialization() throws {
    defaults.set(
      "sensor-that-must-be-rescanned",
      forKey: NativeRestrictedStateStore.legacySensorNameKey
    )
    defaults.set(
      ["valueText": "188"],
      forKey: NativeRestrictedStateStore.legacyLiveActivityPayloadKey
    )
    var synchronizationAttempts = 0
    let store = NativeRestrictedStateStore(
      storageDirectoryURL: directoryURL,
      defaults: defaults,
      legacyPreferencesSynchronizer: {
        synchronizationAttempts += 1
        return false
      }
    )

    XCTAssertThrowsError(try store.initializeAndPurgeLegacyDefaults()) { error in
      guard case NativeRestrictedStateStoreError.legacyPurgeFailed = error else {
        return XCTFail("Expected legacyPurgeFailed, received \(type(of: error))")
      }
    }
    XCTAssertGreaterThanOrEqual(synchronizationAttempts, 2)
    XCTAssertFalse(
      FileManager.default.fileExists(atPath: try store.storageFileURL().path)
    )
  }

  func testStartupWaitsForUnlockAndRunsEachRequestOnce() {
    let center = NotificationCenter()
    var available = false
    let gate = ProtectedDataGate(center: center, isAvailable: { available })
    var started: [String] = []
    gate.whenAvailable { started.append("native") }
    gate.whenAvailable { started.append("flutter") }
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    XCTAssertTrue(started.isEmpty)
    available = true
    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    XCTAssertEqual(started, ["native", "flutter"])
    gate.whenAvailable { started.append("retry") }
    XCTAssertEqual(started, ["native", "flutter", "retry"])
    available = false
    gate.whenAvailable { started.append("locked") }
    XCTAssertEqual(started.count, 3)
    available = true
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    XCTAssertEqual(started.last, "locked")
  }

  func testSharedDirectoryFailurePurgesLegacyDefaultsWithoutOpeningStore() throws {
    let keys = [
      NativeRestrictedStateStore.legacySensorNameKey,
      NativeRestrictedStateStore.legacySensorSerialKey,
      NativeRestrictedStateStore.legacyLiveActivityPayloadKey,
    ]
    for key in keys { defaults.set("synthetic", forKey: key) }
    defaults.set("en", forKey: "language")
    let store = makeStore()
    XCTAssertThrowsError(try store.prepareSharedStorage {
      throw NativeRestrictedStateStoreError.backupExclusionFailed
    })
    for key in keys { XCTAssertNil(defaults.object(forKey: key)) }
    XCTAssertEqual(defaults.string(forKey: "language"), "en")
    XCTAssertThrowsError(try store.backgroundTarget())
    XCTAssertFalse(FileManager.default.fileExists(atPath: directoryURL.path))
  }

  func testSharedDirectoryRepairRequiresConfirmedProtection() throws {
    let expected = FileProtectionType.completeUntilFirstUserAuthentication
    var requested: [FileProtectionType] = []
    try ProtectedHealthDatabaseStorage.repairSharedProtection(current: .complete) { value in
      requested.append(value)
      return value
    }
    try ProtectedHealthDatabaseStorage.repairSharedProtection(current: expected) { value in
      requested.append(value)
      return value
    }
    XCTAssertEqual(requested, [expected])
    XCTAssertThrowsError(
      try ProtectedHealthDatabaseStorage.repairSharedProtection(current: nil) { _ in nil }
    )
    XCTAssertThrowsError(
      try ProtectedHealthDatabaseStorage.repairSharedProtection(current: .complete) { _ in
        FileProtectionType.none
      }
    )
  }

  func testSharedDirectoryRepairDoesNotChangeDatabaseOrSidecars() throws {
    let manager = FileManager.default
    let product = directoryURL.appendingPathComponent("OpenGlucose", isDirectory: true)
    let database = product.appendingPathComponent("HealthDatabase", isDirectory: true)
    try manager.createDirectory(at: database, withIntermediateDirectories: true)
    let contents = Data("synthetic".utf8)
    let files = ["", "-wal", "-shm", "-journal"].map {
      database.appendingPathComponent("test.db" + $0)
    }
    for file in files { try contents.write(to: file) }
    let protected = [product, database] + files
    for url in protected {
      try manager.setAttributes(
        [.protectionKey: FileProtectionType.complete],
        ofItemAtPath: url.path
      )
    }
    let originalAttributes = try protected.map {
      try manager.attributesOfItem(atPath: $0.path)[.protectionKey] as? FileProtectionType
    }
    for _ in 0..<2 {
      try ProtectedHealthDatabaseStorage.prepareSharedDirectory(applicationSupport: directoryURL)
    }
    XCTAssertEqual(
      try product.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true
    )
    for (index, url) in protected.enumerated() {
      let attributes = try manager.attributesOfItem(atPath: url.path)
      #if targetEnvironment(simulator)
      // No Data Protection emulation. Assert that all host attributes are intact.
      XCTAssertEqual(attributes[.protectionKey] as? FileProtectionType, originalAttributes[index])
      #else
      XCTAssertEqual(
        attributes[.protectionKey] as? FileProtectionType,
        url == product ? .completeUntilFirstUserAuthentication : .complete
      )
      #endif
    }
    for file in files { XCTAssertEqual(try Data(contentsOf: file), contents) }
  }

  func testSharedDirectoryRejectsLinksAndRegularFiles() throws {
    let manager = FileManager.default
    try manager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    let product = directoryURL.appendingPathComponent("OpenGlucose")
    let target = directoryURL.appendingPathComponent("unrelated", isDirectory: true)
    try manager.createDirectory(at: target, withIntermediateDirectories: false)
    try manager.createSymbolicLink(at: product, withDestinationURL: target)
    XCTAssertThrowsError(
      try ProtectedHealthDatabaseStorage.prepareSharedDirectory(applicationSupport: directoryURL)
    )
    try manager.removeItem(at: product)
    try Data("synthetic".utf8).write(to: product)
    XCTAssertThrowsError(
      try ProtectedHealthDatabaseStorage.prepareSharedDirectory(applicationSupport: directoryURL)
    )
  }

  private func makeStore() -> NativeRestrictedStateStore {
    NativeRestrictedStateStore(
      storageDirectoryURL: directoryURL,
      defaults: defaults
    )
  }
}

final class ExportSharePresentationPolicyTests: XCTestCase {
  func testExportShareErrorsIncludeStableStageCodes() {
    let cases: [(ExportShareError, String, String, String)] = [
      (
        .channelUnavailable,
        "export_share_channel_unavailable",
        "channel",
        "unavailable"
      ),
      (.busy, "export_share_state_busy", "state", "busy"),
      (
        .invalidArguments,
        "export_share_input_invalid_arguments",
        "input",
        "invalid_arguments"
      ),
      (
        .invalidFile,
        "export_share_file_invalid_file",
        "file",
        "invalid_file"
      ),
      (
        .invalidLocation,
        "export_share_file_invalid_location",
        "file",
        "invalid_location"
      ),
      (
        .unavailablePresenter,
        "export_share_presenter_unavailable",
        "presenter",
        "unavailable"
      ),
      (
        .presentationRefused,
        "export_share_presentation_refused",
        "presentation",
        "refused"
      ),
      (
        .presentationInterrupted,
        "export_share_presentation_interrupted",
        "presentation",
        "interrupted"
      ),
      (
        .activityFailed,
        "export_share_activity_failed",
        "activity",
        "failed"
      ),
    ]

    for (failure, code, stage, reason) in cases {
      let flutterError = failure.flutterError
      XCTAssertEqual(flutterError.code, code)
      let details = flutterError.details as? [String: String]
      XCTAssertEqual(details?["stage"], stage)
      XCTAssertEqual(details?["reason"], reason)
    }
  }

  func testWindowSelectionUsesOnlyVisibleForegroundActiveKeyWindow() {
    let backgroundWindow = attachedWindow()
    let inactiveWindow = attachedWindow()
    let nonKeyWindow = attachedWindow()
    let hiddenWindow = attachedWindow()
    let expectedWindow = attachedWindow()
    let candidates = [
      ExportShareWindowCandidate(
        window: backgroundWindow,
        activationState: .background,
        isKeyWindow: true,
        isHidden: false
      ),
      ExportShareWindowCandidate(
        window: inactiveWindow,
        activationState: .foregroundInactive,
        isKeyWindow: true,
        isHidden: false
      ),
      ExportShareWindowCandidate(
        window: nonKeyWindow,
        activationState: .foregroundActive,
        isKeyWindow: false,
        isHidden: false
      ),
      ExportShareWindowCandidate(
        window: hiddenWindow,
        activationState: .foregroundActive,
        isKeyWindow: true,
        isHidden: true
      ),
      ExportShareWindowCandidate(
        window: expectedWindow,
        activationState: .foregroundActive,
        isKeyWindow: true,
        isHidden: false
      ),
    ]

    XCTAssertTrue(
      ExportShareChannel.foregroundActiveKeyWindow(candidates: candidates) ===
        expectedWindow
    )
  }

  func testWindowSelectionDoesNotFallBackToInactiveOrNonKeyWindow() {
    let inactiveWindow = attachedWindow()
    let nonKeyWindow = attachedWindow()

    XCTAssertNil(
      ExportShareChannel.foregroundActiveKeyWindow(candidates: [
        ExportShareWindowCandidate(
          window: inactiveWindow,
          activationState: .foregroundInactive,
          isKeyWindow: true,
          isHidden: false
        ),
        ExportShareWindowCandidate(
          window: nonKeyWindow,
          activationState: .foregroundActive,
          isKeyWindow: false,
          isHidden: false
        ),
      ])
    )
  }

  func testPresenterMustHaveAViewAttachedToTheSelectedWindow() throws {
    let window = attachedWindow()
    let presenter = UIViewController()
    window.rootViewController = presenter
    window.addSubview(presenter.view)
    let detachedPresenter = UIViewController()
    detachedPresenter.loadViewIfNeeded()

    XCTAssertFalse(
      ExportShareChannel.isPresenterAttached(detachedPresenter, to: window)
    )
    XCTAssertTrue(
      ExportShareChannel.isPresenterAttached(presenter, to: window)
    )
    XCTAssertNotNil(
      ExportShareChannel.activePresenter(candidates: [
        ExportShareWindowCandidate(
          window: window,
          activationState: .foregroundActive,
          isKeyWindow: true,
          isHidden: false
        ),
      ])
    )
  }

  @MainActor
  func testExportPresentsARealFileOnIPhone() throws {
    guard UIDevice.current.userInterfaceIdiom == .phone else {
      throw XCTSkip("This test covers the iPhone activity sheet.")
    }
    let scene = try XCTUnwrap(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .first { $0.activationState == .foregroundActive }
    )
    let previous = scene.windows.first(where: { $0.isKeyWindow })
    let window = UIWindow(windowScene: scene)
    let presenter = UIViewController()
    window.rootViewController = presenter
    window.makeKeyAndVisible()
    defer {
      window.isHidden = true
      previous?.makeKey()
    }
    let file = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString).appendingPathExtension("csv")
    try Data("column\nsample\n".utf8).write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }

    let session = ExportSharePresentationSession()
    let activity = UIActivityViewController(
      activityItems: [file],
      applicationActivities: nil
    )
    let presented = expectation(description: "UIKit presented the export")
    var results: [Any?] = []
    try session.present(
      activity,
      from: presenter,
      result: { results.append($0) },
      performPresentation: { presenter, activity, complete in
        let accepted = ExportShareChannel.presentActivity(
          presenter: presenter, activity: activity
        ) { visible in
          complete(visible)
          XCTAssertTrue(visible)
          presented.fulfill()
        }
        XCTAssertTrue(accepted, "UIKit may attach the activity asynchronously")
        if !accepted { presented.fulfill() }
        return accepted
      }
    )
    wait(for: [presented], timeout: 8)
    XCTAssertTrue(session.isBusy)
    XCTAssertTrue(results.isEmpty)
    XCTAssertNotNil(presenter.presentedViewController?.viewIfLoaded?.window)
    presenter.dismiss(animated: false)
  }

  func testRejectedPresentationResolvesAndAllowsImmediateRetry() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    var results: [Any?] = []

    for _ in 0..<2 {
      try session.present(
        activityController(),
        from: presenter,
        result: { results.append($0) },
        performPresentation: { _, _, _ in false }
      )
      XCTAssertFalse(session.isBusy)
    }

    XCTAssertEqual(results.count, 2)
    for result in results {
      let error = result as? FlutterError
      XCTAssertEqual(error?.code, "export_share_presentation_refused")
      let details = error?.details as? [String: String]
      XCTAssertEqual(details?["stage"], "presentation")
      XCTAssertEqual(details?["reason"], "refused")
    }
  }

  func testSecondRequestCannotDiscardAPendingPresentation() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    var results: [Any?] = []
    var presented: ((Bool) -> Void)?
    let activity = activityController()
    let finished = expectation(description: "original activity finished")

    try session.present(
      activity,
      from: presenter,
      result: {
        results.append($0)
        finished.fulfill()
      },
      performPresentation: { _, _, complete in
        presented = complete
        return true
      }
    )

    XCTAssertThrowsError(try session.prepareForNewRequest()) { error in
      XCTAssertEqual((error as? ExportShareError)?.flutterError.code, "export_share_state_busy")
    }
    XCTAssertTrue(results.isEmpty)
    presented?(true)
    XCTAssertTrue(session.isBusy)
    activity.completionWithItemsHandler?(nil, false, nil, nil)
    wait(for: [finished], timeout: 1)
    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(results.first as? String, "dismissed")
    XCTAssertFalse(session.isBusy)
    XCTAssertNoThrow(try session.prepareForNewRequest())
  }

  func testLostTransitionSignalReleasesGuardWithoutAnotherRequest() throws {
    let session = ExportSharePresentationSession(transitionTimeout: 0)
    let released = expectation(description: "resolves invisible presentation")
    var results: [Any?] = []
    try session.present(
      activityController(),
      from: UIViewController(),
      result: {
        results.append($0)
        released.fulfill()
      },
      performPresentation: { _, _, _ in true }
    )
    wait(for: [released], timeout: 1)
    XCTAssertEqual((results.first as? FlutterError)?.code, "export_share_presentation_refused")
    XCTAssertFalse(session.isBusy)
  }

  func testCompletedButInvisiblePresentationFailsImmediately() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    var receivedResult: Any?

    try session.present(
      activityController(),
      from: presenter,
      result: { receivedResult = $0 },
      performPresentation: { _, _, completion in
        completion(false)
        return true
      }
    )

    XCTAssertEqual(
      (receivedResult as? FlutterError)?.code,
      "export_share_presentation_refused"
    )
    XCTAssertFalse(session.isBusy)
  }

  func testBackgroundRecoversAcceptedButInvisiblePresentation() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    var receivedResult: Any?

    try session.present(
      activityController(),
      from: presenter,
      result: { receivedResult = $0 },
      performPresentation: { _, _, _ in true }
    )
    XCTAssertTrue(session.isBusy)

    session.applicationDidEnterBackground()

    XCTAssertEqual(
      (receivedResult as? FlutterError)?.code,
      "export_share_presentation_interrupted"
    )
    XCTAssertFalse(session.isBusy)
  }

  func testLatePresentationCallbackCannotResolveResultTwice() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    let activity = activityController()
    let completion = expectation(description: "activity result")
    var presentationCompletion: ((Bool) -> Void)?
    var results: [Any?] = []

    try session.present(
      activity,
      from: presenter,
      result: {
        results.append($0)
        completion.fulfill()
      },
      performPresentation: { _, _, callback in
        presentationCompletion = callback
        return true
      }
    )
    presentationCompletion?(true)
    activity.completionWithItemsHandler?(nil, false, nil, nil)
    wait(for: [completion], timeout: 1)
    presentationCompletion?(false)

    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(results.first as? String, "dismissed")
    XCTAssertFalse(session.isBusy)
  }

  func testAcceptedPresentationStaysBusyUntilNormalCompletion() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    let firstActivity = activityController()
    let completion = expectation(description: "activity result")
    var firstResult: Any?

    try session.present(
      firstActivity,
      from: presenter,
      result: {
        firstResult = $0
        completion.fulfill()
      },
      performPresentation: { _, _, completion in
        completion(true)
        return true
      }
    )
    XCTAssertTrue(session.isBusy)

    XCTAssertThrowsError(
      try session.present(
        activityController(),
        from: presenter,
        result: { _ in },
        performPresentation: { _, _, completion in
          completion(true)
          return true
        }
      )
    ) { error in
      XCTAssertEqual(
        (error as? ExportShareError)?.flutterError.code,
        "export_share_state_busy"
      )
    }

    firstActivity.completionWithItemsHandler?(nil, true, nil, nil)
    wait(for: [completion], timeout: 1)

    XCTAssertEqual(firstResult as? String, "completed")
    XCTAssertFalse(session.isBusy)
    try session.present(
      activityController(),
      from: presenter,
      result: { _ in },
      performPresentation: { _, _, _ in false }
    )
    XCTAssertFalse(session.isBusy)
  }

  func testActivityErrorUsesActivityStageAndClearsPendingState() throws {
    let session = ExportSharePresentationSession()
    let presenter = UIViewController()
    let activity = activityController()
    let completion = expectation(description: "activity error")
    var receivedResult: Any?

    try session.present(
      activity,
      from: presenter,
      result: {
        receivedResult = $0
        completion.fulfill()
      },
      performPresentation: { _, _, completion in
        completion(true)
        return true
      }
    )
    activity.completionWithItemsHandler?(
      nil,
      false,
      nil,
      NSError(domain: "ExportShareTests", code: 1)
    )
    wait(for: [completion], timeout: 1)

    let error = receivedResult as? FlutterError
    XCTAssertEqual(error?.code, "export_share_activity_failed")
    let details = error?.details as? [String: String]
    XCTAssertEqual(details?["stage"], "activity")
    XCTAssertEqual(details?["reason"], "failed")
    XCTAssertFalse(session.isBusy)
  }

  func testIPhoneDoesNotUsePopoverPresentation() {
    XCTAssertFalse(
      ExportShareChannel.shouldConfigurePopover(interfaceIdiom: .phone)
    )
  }

  func testIPadUsesRequiredPopoverPresentation() {
    XCTAssertTrue(
      ExportShareChannel.shouldConfigurePopover(interfaceIdiom: .pad)
    )
  }

  private func preparedCsv() throws -> URL {
    let cachesDirectory = try XCTUnwrap(
      FileManager.default.urls(
        for: .cachesDirectory,
        in: .userDomainMask
      ).first
    )
    let exportDirectory = cachesDirectory.appendingPathComponent(
      "openglucose-export-\(UUID().uuidString)",
      isDirectory: true
    )
    try FileManager.default.createDirectory(
      at: exportDirectory,
      withIntermediateDirectories: true
    )
    addTeardownBlock { try? FileManager.default.removeItem(at: exportDirectory) }

    let exportFile = exportDirectory.appendingPathComponent("export.csv")
    try Data("test export".utf8).write(to: exportFile)
    return exportFile
  }

  func testPersonalCsvRequiresOnePreparedCsvOnly() throws {
    let csv = try preparedCsv()
    let wrongType = csv.appendingPathExtension("txt")
    try Data("test export".utf8).write(to: wrongType)
    let outside = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString).appendingPathExtension("csv")
    try Data("test export".utf8).write(to: outside)
    defer { try? FileManager.default.removeItem(at: outside) }

    for arguments in [
      ["filePath": csv.path, "subject": "Unexpected share request"],
      ["filePath": csv.path, "destination": outside.path],
      ["filePath": wrongType.path],
      ["filePath": outside.path],
      ["filePath": ""],
    ] {
      XCTAssertThrowsError(try ExportShareChannel.personalCsvPicker(arguments: arguments))
    }
  }

  func testPersonalCsvWaitsForCopyAndReturnsNoDestination() throws {
    let csv = try preparedCsv()
    let picker = try ExportShareChannel.personalCsvPicker(arguments: ["filePath": csv.path])
    let session = ExportSharePresentationSession(transitionTimeout: 0)
    var results: [Any?] = []
    try session.present(
      picker,
      from: UIViewController(),
      result: { results.append($0) },
      performPresentation: { _, controller, complete in
        XCTAssertTrue(controller === picker)
        XCTAssertTrue(picker.delegate === session)
        complete(true)
        return true
      }
    )
    let transitioned = expectation(description: "presentation timeout elapsed")
    DispatchQueue.main.async { transitioned.fulfill() }
    wait(for: [transitioned], timeout: 1)
    session.applicationDidEnterBackground()
    XCTAssertTrue(session.isBusy)
    XCTAssertTrue(results.isEmpty)
    XCTAssertTrue(FileManager.default.fileExists(atPath: csv.path))
    XCTAssertThrowsError(
      try session.present(
        activityController(),
        from: UIViewController(),
        result: { _ in XCTFail("Unexpected share result") },
        performPresentation: { _, _, _ in
          XCTFail("Unexpected share sheet")
          return false
        }

      )
    ) { error in
      XCTAssertEqual((error as? ExportShareError)?.flutterError.code, "export_share_state_busy")
    }

    session.documentPicker(picker, didPickDocumentsAt: [URL(fileURLWithPath: "/copy.csv")])
    session.documentPickerWasCancelled(picker)
    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(results.first as? String, "completed")
    XCTAssertNil(picker.delegate)
    XCTAssertFalse(session.isBusy)
  }

  func testPersonalCsvCancellationLateCallbacksAndInvalidCopy() throws {
    let csv = try preparedCsv()
    let session = ExportSharePresentationSession()
    var results: [Any?] = []
    func openPicker() throws -> UIDocumentPickerViewController {
      let picker = try ExportShareChannel.personalCsvPicker(arguments: ["filePath": csv.path])
      try session.present(
        picker,
        from: UIViewController(),
        result: { results.append($0) },
        performPresentation: { _, _, complete in
          complete(true)
          return true
        }
      )
      return picker
    }
    let first = try openPicker()
    session.documentPickerWasCancelled(first)
    XCTAssertEqual(results.first as? String, "dismissed")
    XCTAssertFalse(session.isBusy)
    let second = try openPicker()
    session.documentPicker(first, didPickDocumentsAt: [csv])
    session.documentPickerWasCancelled(first)
    XCTAssertTrue(session.isBusy)
    XCTAssertEqual(results.count, 1)
    session.documentPicker(second, didPickDocumentsAt: [])
    XCTAssertEqual(results.count, 2)
    XCTAssertEqual((results.last as? FlutterError)?.code, "export_share_activity_failed")
    XCTAssertFalse(session.isBusy)
  }

  func testPersonalCsvPresentationRefusalAllowsRetry() throws {
    let csv = try preparedCsv()
    let picker = try ExportShareChannel.personalCsvPicker(arguments: ["filePath": csv.path])
    let session = ExportSharePresentationSession()
    var results: [Any?] = []
    try session.present(
      picker,
      from: UIViewController(),
      result: { results.append($0) },
      performPresentation: ExportShareChannel.presentActivity
    )
    XCTAssertNil(picker.delegate)
    XCTAssertEqual((results.first as? FlutterError)?.code, "export_share_presentation_refused")
    XCTAssertNoThrow(try session.prepareForNewRequest())
  }

  func testExportShareAcceptsProductionCachePayload() throws {
    let exportFile = try preparedCsv()

    XCTAssertEqual(
      try ExportShareChannel.validatedExportFile(exportFile.path),
      exportFile.standardizedFileURL.resolvingSymlinksInPath()
    )
  }

  func testExportShareAcceptsOnlyScopedReadableCacheFiles() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
      "openglucose-export-share-policy-\(UUID().uuidString)",
      isDirectory: true
    )
    let cachesDirectory = root.appendingPathComponent(
      "Library/Caches",
      isDirectory: true
    )
    let allowedDirectory = cachesDirectory.appendingPathComponent(
      "openglucose-export-allowed",
      isDirectory: true
    )
    let wrongPrefixDirectory = cachesDirectory.appendingPathComponent(
      "unscoped-export",
      isDirectory: true
    )
    let outsideDirectory = root.appendingPathComponent(
      "outside",
      isDirectory: true
    )
    try FileManager.default.createDirectory(
      at: allowedDirectory,
      withIntermediateDirectories: true
    )
    try FileManager.default.createDirectory(
      at: outsideDirectory,
      withIntermediateDirectories: true
    )
    try FileManager.default.createDirectory(
      at: wrongPrefixDirectory,
      withIntermediateDirectories: true
    )
    defer { try? FileManager.default.removeItem(at: root) }

    let allowedFile = allowedDirectory.appendingPathComponent("export.csv")
    let outsideFile = outsideDirectory.appendingPathComponent("export.csv")
    let wrongPrefixFile = wrongPrefixDirectory.appendingPathComponent(
      "export.csv"
    )
    try Data("test export".utf8).write(to: allowedFile)
    try Data("test export".utf8).write(to: outsideFile)
    try Data("test export".utf8).write(to: wrongPrefixFile)

    XCTAssertEqual(
      try ExportShareChannel.validatedExportFile(
        allowedFile.path,
        cachesDirectory: cachesDirectory
      ),
      allowedFile
    )
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        outsideFile.path,
        cachesDirectory: cachesDirectory
      )
    )
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        wrongPrefixFile.path,
        cachesDirectory: cachesDirectory
      )
    )
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        allowedDirectory.appendingPathComponent("missing.csv").path,
        cachesDirectory: cachesDirectory
      )
    )
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        allowedDirectory.path,
        cachesDirectory: cachesDirectory
      )
    )

    let nestedDirectory = allowedDirectory.appendingPathComponent(
      "nested",
      isDirectory: true
    )
    try FileManager.default.createDirectory(
      at: nestedDirectory,
      withIntermediateDirectories: true
    )
    let nestedFile = nestedDirectory.appendingPathComponent("export.csv")
    try Data("test export".utf8).write(to: nestedFile)
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        nestedFile.path,
        cachesDirectory: cachesDirectory
      )
    )

    let traversalPath = "\(allowedDirectory.path)/../unscoped-export/export.csv"
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        traversalPath,
        cachesDirectory: cachesDirectory
      )
    )

    let symbolicLink = allowedDirectory.appendingPathComponent("linked.csv")
    try FileManager.default.createSymbolicLink(
      at: symbolicLink,
      withDestinationURL: outsideFile
    )
    XCTAssertThrowsError(
      try ExportShareChannel.validatedExportFile(
        symbolicLink.path,
        cachesDirectory: cachesDirectory
      )
    )
  }

  private func attachedWindow() -> UIWindow {
    UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
  }

  private func activityController() -> UIActivityViewController {
    UIActivityViewController(
      activityItems: ["Synthetic export"],
      applicationActivities: nil
    )
  }
}

final class LiveActivityLockScreenRedactionTests: XCTestCase {
  func testDartReadingTimesExpireAtTheOriginalSampleDeadline() throws {
    guard #available(iOS 16.2, *) else {
      throw XCTSkip("Scheduled Live Activity expiry requires iOS 16.2 or later.")
    }
    let controller = GlucoseLiveActivityController.shared
    for (timestamp, milliseconds) in [
      ("2026-01-01T00:00:00Z", 0),
      ("2026-01-01T00:00:00.123Z", 123),
      ("2026-01-01T00:00:00.123456Z", 123),
    ] {
      let state = controller.contentState(from: [
        "stageCode": "live",
        "valueText": "6.2",
        "unitText": "mmol/L",
        "recordedAtIso8601": timestamp,
      ])
      let recordedAt = try XCTUnwrap(state.recordedAt)
      XCTAssertEqual(
        recordedAt.timeIntervalSince1970, 1767225600 + Double(milliseconds) / 1000,
        accuracy: 0.001
      )
      let deadline = recordedAt.addingTimeInterval(600)
      XCTAssertEqual(controller.activityContent(for: state).staleDate, deadline)
      // Seeing the device again cannot move the original glucose timestamp.
      XCTAssertFalse(state.hasExpiredReading(at: recordedAt.addingTimeInterval(45)))
      XCTAssertFalse(state.hasExpiredReading(at: deadline.addingTimeInterval(-1)))
      XCTAssertTrue(state.hasExpiredReading(at: deadline))
      XCTAssertTrue(state.hasExpiredReading(at: recordedAt.addingTimeInterval(-1)))
      XCTAssertEqual(controller.activityContent(for: state).staleDate, deadline)
    }
  }

  func testInvalidOrOldReadingIsHiddenEvenWhenOptedIn() throws {
    let now = Date(timeIntervalSince1970: 1767225600)
    for timestamp in [
      "", "invalid", "2025-12-31T23:50:00.000Z", "2026-01-01T00:00:01Z",
    ] {
      let payload: [String: Any] = [
        "stageCode": "live",
        "valueText": "6.2",
        "unitText": "mmol/L",
        "trendSymbol": "up",
        "deltaText": "+1",
        "isStale": false,
        "recordedAtIso8601": timestamp,
      ]
      let visible = LiveActivityLockScreenRedaction.apply(
        to: payload, sensitiveContentEnabled: true, now: now
      )
      XCTAssertEqual(visible["valueText"] as? String, "--")
      XCTAssertEqual(visible["unitText"] as? String, "")
      XCTAssertEqual(visible["trendSymbol"] as? String, "")
      XCTAssertEqual(visible["deltaText"] as? String, "")
      XCTAssertNil(visible["recordedAtIso8601"])
      if #available(iOS 16.1, *) {
        let controller = GlucoseLiveActivityController.shared
        XCTAssertTrue(controller.contentState(from: payload).hasExpiredReading(at: now))
        XCTAssertFalse(controller.contentState(from: visible).hasExpiredReading(at: now))
      }
    }
  }

  func testLiveGlucoseRequiresExplicitSensitiveContentConsent() throws {
    let now = Date(timeIntervalSince1970: 1767225600)
    let payload: [String: Any] = [
      "sensorName": "Private sensor name",
      "stageCode": "live",
      "stageLabel": "LIVE",
      "valueText": "112",
      "unitText": "mg/dL",
      "lastReadingText": "14:55",
      "detailText": "Updated 14:55",
      "trendSymbol": "up",
      "deltaText": "+4",
      "isStale": false,
      "recordedAtIso8601": "2026-01-01T00:00:00.000Z",
    ]

    let redacted = LiveActivityLockScreenRedaction.apply(
      to: payload,
      sensitiveContentEnabled: false, now: now
    )
    XCTAssertEqual(redacted["sensorName"] as? String, "OpenGlucose")
    XCTAssertEqual(redacted["valueText"] as? String, "--")
    XCTAssertEqual(redacted["unitText"] as? String, "")
    XCTAssertEqual(redacted["lastReadingText"] as? String, "--")
    XCTAssertEqual(redacted["trendSymbol"] as? String, "")
    XCTAssertEqual(redacted["deltaText"] as? String, "")

    let consented = LiveActivityLockScreenRedaction.apply(
      to: payload,
      sensitiveContentEnabled: true, now: now
    )
    XCTAssertEqual(consented["sensorName"] as? String, "OpenGlucose")
    XCTAssertEqual(consented["valueText"] as? String, "112")
    XCTAssertEqual(consented["unitText"] as? String, "mg/dL")
    XCTAssertEqual(consented["lastReadingText"] as? String, "14:55")
    XCTAssertEqual(consented["trendSymbol"] as? String, "up")
    XCTAssertEqual(consented["deltaText"] as? String, "+4")
  }

  func testWarmupCountdownSurvivesDefaultRedaction() throws {
    let redacted = LiveActivityLockScreenRedaction.redact([
      "sensorName": "Private sensor name",
      "stageCode": "progress",
      "stageLabel": "预热中",
      "languageCode": "zh",
      "isWarmup": true,
      "valueText": "57",
      "unitText": "分钟",
      "lastReadingText": "--",
      "lifeText": "15 days left",
      "detailText": "Warming up",
      "trendSymbol": "",
      "deltaText": "",
      "isStale": false,
    ])

    XCTAssertEqual(redacted["sensorName"] as? String, "OpenGlucose")
    XCTAssertEqual(redacted["stageCode"] as? String, "progress")
    XCTAssertEqual(redacted["stageLabel"] as? String, "传感器预热中")
    XCTAssertEqual(redacted["languageCode"] as? String, "zh")
    XCTAssertEqual(redacted["isWarmup"] as? Bool, true)
    XCTAssertEqual(redacted["valueText"] as? String, "57")
    XCTAssertEqual(redacted["unitText"] as? String, "min")
    XCTAssertEqual(redacted["lastReadingText"] as? String, "--")
    XCTAssertEqual(redacted["lifeText"] as? String, "")
    XCTAssertEqual(redacted["trendSymbol"] as? String, "")
    XCTAssertEqual(redacted["deltaText"] as? String, "")
    XCTAssertEqual(redacted["isStale"] as? Bool, false)
  }

  func testWarmupRequiresTheSemanticFlagAndValidatedMinutes() throws {
    let countdown: [String: Any] = [
      "stageCode": "progress", "stageLabel": "Warmup", "isWarmup": true,
      "unitText": "min", "valueText": "42", "lastReadingText": "--",
    ]
    for minutes in ["1", "180"] {
      var payload = countdown
      payload["valueText"] = minutes
      let redacted = LiveActivityLockScreenRedaction.redact(payload)
      XCTAssertEqual(redacted["valueText"] as? String, minutes)
      // The controller redacts the display payload again before persistence.
      XCTAssertEqual(LiveActivityLockScreenRedaction.redact(redacted)["valueText"] as? String, minutes)
    }
    let conflicts: [(String, Any?)] = [
      ("stageCode", "live"), ("stageCode", nil), ("isWarmup", false), ("isWarmup", nil),
      ("unitText", "mg/dL"), ("unitText", "mmol/L"), ("unitText", "unknown"), ("unitText", nil),
      ("recordedAtIso8601", "2026-01-01T00:00:00Z"), ("recordedAtIso8601", "invalid"),
      ("lastReadingText", "14:55"), ("lastReadingText", nil),
      ("valueText", "0"), ("valueText", "181"), ("valueText", "5.5"),
      ("valueText", "glucose: 123"), ("valueText", "+42"), ("valueText", 42),
    ]
    for (field, replacement) in conflicts {
      var payload = countdown
      payload[field] = replacement
      let redacted = LiveActivityLockScreenRedaction.redact(payload)
      XCTAssertEqual(redacted["valueText"] as? String, "--", field)
      XCTAssertEqual(redacted["unitText"] as? String, "", field)
      XCTAssertEqual(redacted["isWarmup"] as? Bool, false, field)
      XCTAssertNil(redacted["recordedAtIso8601"], field)
    }
  }

  func testRedactionUsesPayloadLanguageForGenericAndWarmupCopy() throws {
    let generic = LiveActivityLockScreenRedaction.redact([
      "stageCode": "progress",
      "stageLabel": "Connecting",
      "languageCode": "zh",
      "isWarmup": false,
      "valueText": "112",
      "unitText": "mg/dL",
    ])
    XCTAssertEqual(generic["stageLabel"] as? String, "正在连接")
    XCTAssertEqual(generic["detailText"] as? String, "打开应用查看你的葡萄糖读数")
    XCTAssertEqual(generic["valueText"] as? String, "--")

    let warmup = LiveActivityLockScreenRedaction.redact([
      "stageCode": "progress",
      "stageLabel": "not a state value",
      "languageCode": "zh",
      "isWarmup": true,
      "valueText": "42",
      "unitText": "分钟",
      "lastReadingText": "--",
    ])
    XCTAssertEqual(warmup["stageLabel"] as? String, "传感器预热中")
    XCTAssertEqual(warmup["detailText"] as? String, "传感器预热中")
    XCTAssertEqual(warmup["valueText"] as? String, "42")
  }

  func testLiveActivityTextUsesOnlySupportedPayloadLanguages() throws {
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "zh"), .simplifiedChinese)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "ZH"), .simplifiedChinese)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: " ES "), .spanish)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "de"), .german)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "fr"), .french)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: nil), .english)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "it"), .english)
    XCTAssertEqual(LiveActivityLanguage(payloadLanguageCode: "zh-Hant"), .english)
    XCTAssertEqual(
      LiveActivityText.updated("14:55", for: .simplifiedChinese),
      "更新于 14:55"
    )
    XCTAssertEqual(
      LiveActivityText.warmupRemaining(42, for: .simplifiedChinese),
      "传感器预热中，还剩 42 分钟"
    )
  }

  func testLocalizedLiveActivityPreservesRedactionAndWarmup() {
    let cases: [(language: LiveActivityLanguage, prompt: String, warmup: String)] = [
      (.spanish, "Abre la aplicación para ver tu glucosa", "Sensor en calentamiento"),
      (.german, "Öffne die App, um deine Glukosewerte zu sehen", "Sensor in der Aufwärmphase"),
      (.french, "Ouvrez l’app pour voir votre taux de glucose", "Préchauffage du capteur en cours"),
    ]
    for (language, prompt, warmup) in cases {
      var payload: [String: Any] = [
        "languageCode": language.rawValue,
        "stageCode": "progress",
        "stageLabel": warmup,
        "isWarmup": false,
        "valueText": "42",
        "unitText": "mg/dL",
        "lastReadingText": "14:55",
      ]
      let hidden = LiveActivityLockScreenRedaction.redact(payload)
      XCTAssertEqual(hidden["languageCode"] as? String, language.rawValue)
      XCTAssertEqual(hidden["stageLabel"] as? String, LiveActivityText.connecting(for: language))
      XCTAssertEqual(hidden["detailText"] as? String, prompt)
      XCTAssertEqual(hidden["valueText"] as? String, "--")
      XCTAssertEqual(hidden["lastReadingText"] as? String, "--")
      XCTAssertEqual(hidden["unitText"] as? String, "")

      payload["isWarmup"] = true
      XCTAssertEqual(LiveActivityLockScreenRedaction.redact(payload)["valueText"] as? String, "--")
      payload["unitText"] = LiveActivityText.minuteUnit(for: language)
      payload["lastReadingText"] = "--"
      let countdown = LiveActivityLockScreenRedaction.redact(payload)
      XCTAssertEqual(countdown["stageLabel"] as? String, warmup)
      XCTAssertEqual(countdown["detailText"] as? String, warmup)
      XCTAssertEqual(countdown["valueText"] as? String, "42")
      XCTAssertEqual(countdown["unitText"] as? String, "min")
    }
  }

  func testRedactedPromptUsesNativeCopyOnlyForHiddenCurrentValues() throws {
    guard #available(iOS 16.1, *) else {
      throw XCTSkip("Live Activities require iOS 16.1 or later.")
    }
    let controller = GlucoseLiveActivityController.shared
    for language: LiveActivityLanguage in [.english, .simplifiedChinese, .spanish, .german, .french] {
      let payload: [String: Any] = [
        "stageCode": "live", "languageCode": language.rawValue, "valueText": "99",
        "unitText": "mg/dL", "lastReadingText": "14:55", "isStale": false,
        "recordedAtIso8601": "2026-01-01T00:00:00Z",
      ]
      let hidden = LiveActivityLockScreenRedaction.redact(payload)
      var state = controller.contentState(from: hidden)
      state.detailText = "Private legacy details"
      state.stageLabel = "Private legacy label"
      XCTAssertEqual(
        state.redactedPrompt(isActivityStale: false),
        LiveActivityText.openAppToViewGlucose(for: language)
      )
      XCTAssertNil(state.redactedPrompt(isActivityStale: true))
      state.isStale = true
      XCTAssertNil(state.redactedPrompt(isActivityStale: false))
      state.isStale = false
      state.isWarmup = true
      XCTAssertNil(state.redactedPrompt(isActivityStale: false))
      XCTAssertNil(controller.contentState(from: payload).redactedPrompt(isActivityStale: false))
    }
  }

  func testLocalizedWatchAccessibilityAndFallbackText() {
    let cases: [(LiveActivityLanguage, String, String, String, String, String)] = [
      (.spanish, "miligramos por decilitro", "milimoles por litro",
       "queda 1 minuto", "quedan 2 minutos", "Actualizado a las 14:55"),
      (.german, "Milligramm pro Deziliter", "Millimol pro Liter",
       "noch 1 Minute", "noch 2 Minuten", "Aktualisiert um 14:55"),
      (.french, "milligrammes par décilitre", "millimoles par litre",
       "encore 1 minute", "encore 2 minutes", "Mise à jour à 14:55"),
    ]
    for (language, mgdl, mmol, singular, plural, updated) in cases {
      XCTAssertTrue(LiveActivityText.glucoseValue("100", unit: "mg/dL", for: language)
        .hasSuffix("100 \(mgdl)"))
      XCTAssertTrue(LiveActivityText.glucoseValue("5.6", unit: "mmol/L", for: language)
        .hasSuffix("5,6 \(mmol)"))
      XCTAssertTrue(LiveActivityText.warmupRemaining(1, for: language).hasSuffix(singular))
      XCTAssertTrue(LiveActivityText.warmupRemaining(2, for: language).hasSuffix(plural))
      XCTAssertNotEqual(
        LiveActivityText.staleGlucoseUnavailable(for: language),
        LiveActivityText.staleGlucoseUnavailable(for: .english)
      )
      XCTAssertEqual(
        LiveActivityText.fallbackDetail(
          stageCode: "live", isWarmup: false, lastReadingText: "14:55", for: language
        ),
        updated
      )
    }
  }

  func testPermissionDescriptionsAreBundledForEveryAppLanguage() throws {
    let keys = [
      "NSBluetoothAlwaysUsageDescription", "NSBluetoothPeripheralUsageDescription",
      "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription",
    ]
    for language in ["en", "zh-Hans", "es", "de", "fr"] {
      let directory = try XCTUnwrap(Bundle.main.resourceURL)
        .appendingPathComponent("\(language).lproj")
      let data = try Data(contentsOf: directory.appendingPathComponent("InfoPlist.strings"))
      let strings = try XCTUnwrap(
        PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
      )
      for key in keys {
        let message = try XCTUnwrap(strings[key], "\(language): \(key)")
        XCTAssertTrue(message.contains("OpenGlucose"), "\(language): \(key)")
      }
    }
  }

  func testLegacyLiveActivityStateDecodesWithSafeLanguageAndWarmupDefaults() throws {
    guard #available(iOS 16.1, *) else {
      throw XCTSkip("Live Activities require iOS 16.1 or later.")
    }
    let legacyPayload = """
    {
      "stageCode": "progress",
      "stageLabel": "WARMUP",
      "valueText": "57",
      "unitText": "min",
      "lastReadingText": "--",
      "lifeText": "",
      "detailText": "Sensor warming up",
      "trendSymbol": "",
      "deltaText": "",
      "isStale": false
    }
    """

    let state = try JSONDecoder().decode(
      GlucoseLiveActivityAttributes.ContentState.self,
      from: Data(legacyPayload.utf8)
    )

    XCTAssertEqual(state.languageCode, "en")
    XCTAssertFalse(state.isWarmup)
  }
}

/// Synthetic requests only. No HealthKit permission or device data is needed.
final class AppleHealthGlucoseWriterTests: XCTestCase {
  private let micros: Int64 = 1_700_000_000_000_007

  func testRetryIdentityPreservesDistinctTimesAndValues() throws {
    func sample(_ time: Int64, _ value: Double) throws -> HKQuantitySample {
      let fields: [String: Any] = ["timeUs": time, "mgdl": value]
      return try XCTUnwrap(AppleHealthGlucoseWriter.sample(from: fields))
    }
    func identifier(_ sample: HKQuantitySample) throws -> String {
      try XCTUnwrap(sample.metadata?[HKMetadataKeySyncIdentifier] as? String)
    }
    let original = try sample(micros, 106.5)
    let retry = try sample(micros, 106.5)
    let firstID = try identifier(original)
    // A future change to this encoding would replay interrupted exports.
    XCTAssertEqual(firstID, "LXkKR/62JE3ZfxPwFgBd2TEDd5fulLTnGwZeCzfdKlg=")
    XCTAssertEqual(firstID, try identifier(retry))
    XCTAssertNotEqual(firstID, try identifier(sample(micros + 1, 106.5)))
    XCTAssertNotEqual(firstID, try identifier(sample(micros, 107)))
    for item in [original, retry] {
      XCTAssertEqual(item.quantityType.identifier, HKQuantityTypeIdentifier.bloodGlucose.rawValue)
      XCTAssertEqual(item.quantity.doubleValue(for: HKUnit(from: "mg/dL")), 106.5)
      XCTAssertEqual(item.startDate, item.endDate)
      XCTAssertEqual(item.startDate.timeIntervalSince1970, Double(micros) / 1_000_000, accuracy: 0.0000005)
      XCTAssertEqual(item.metadata?[HKMetadataKeySyncVersion] as? Int, 1)
      XCTAssertEqual(item.metadata?[HKMetadataKeyWasUserEntered] as? Bool, false)
    }
  }

  func testOnlyAnEligibleInstantAndOriginalValueAreAccepted() {
    let now = Date(timeIntervalSince1970: 1_700_000_001)
    let badRequests: [[String: Any]] = [
      ["timeUs": true, "mgdl": 106.5],
      ["timeUs": Double(micros), "mgdl": 106.5],
      ["timeUs": -1, "mgdl": 106.5],
      ["timeUs": micros + 1_000_000, "mgdl": 106.5],
      ["timeUs": micros, "mgdl": true],
      ["timeUs": micros, "mgdl": Double.nan],
      ["timeUs": micros, "mgdl": Double.infinity],
      ["timeUs": micros, "mgdl": 0.0],
      ["timeUs": micros, "mgdl": 106.5, "extra": "unexpected"],
    ]
    for request in badRequests {
      XCTAssertNil(AppleHealthGlucoseWriter.sample(from: request, now: now))
    }
  }

  func testOnlyHealthKitAuthorizationFailuresDisableTheOptIn() {
    let code = HKError.Code.errorAuthorizationDenied.rawValue
    XCTAssertTrue(AppleHealthGlucoseWriter.permissionDenied(NSError(domain: HKErrorDomain, code: code)))
    XCTAssertFalse(AppleHealthGlucoseWriter.permissionDenied(NSError(domain: "test", code: code)))
    let locked = NSError(domain: HKErrorDomain, code: HKError.Code.errorDatabaseInaccessible.rawValue)
    XCTAssertFalse(AppleHealthGlucoseWriter.permissionDenied(locked))
  }
}

/// All samples are synthetic and in memory. No health store is opened.
final class AppleHealthChartTests: XCTestCase {
  func testChartConsentResolvesOnlyRequestedReadTypes() throws {
    let types = AppleHealthChartChannel.authorizationTypes
    let workout = HKObjectType.workoutType()
    XCTAssertEqual(types(["kind": "workout"]), Set<HKObjectType>([workout]))
    let selected = try XCTUnwrap(types(["kinds": ["nutrition", "workout"]]))
    XCTAssertEqual(selected.count, 7)
    XCTAssertTrue(selected.contains(workout))
    for type in try XCTUnwrap(AppleHealthChartQuery.Kind.nutrition.sampleTypes) {
      XCTAssertTrue(selected.contains(type))
    }
    let names = AppleHealthChartQuery.Kind.allCases.map { $0.rawValue }
    let all = try XCTUnwrap(types(["kinds": names]))
    XCTAssertEqual(all.count, 24)
    let glucose = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: .bloodGlucose))
    XCTAssertFalse(all.contains(glucose))
    XCTAssertNil(types(["kinds": [String]()]))
    XCTAssertNil(types(["kinds": ["sleep", "glucose"]]))
    XCTAssertNil(types(["kinds": ["sleep", "sleep"]]))
    XCTAssertNil(types(["kinds": ["sleep", 1] as [Any]]))
    XCTAssertNil(types(["kinds": ["sleep"], "kind": "workout"] as [String: Any]))
    XCTAssertNil(types(["kinds": ["sleep"], "write": ["glucose"]]))
  }

  private let now = Date(timeIntervalSince1970: 1_700_000_000)
  private let nowMs: Int64 = 1_700_000_000_000

  private func query(
    _ kind: AppleHealthChartQuery.Kind,
    start: Any,
    end: Any
  ) -> AppleHealthChartQuery? {
    AppleHealthChartQuery(
      kind: kind,
      arguments: ["kind": kind.rawValue, "startMs": start, "endMs": end],
      now: now
    )
  }

  func testRejectsUnexpectedTypesAndUnboundedWindows() {
    let maximum: Int64 = 24 * 60 * 60 * 1000
    XCTAssertNotNil(query(.sleep, start: nowMs - maximum, end: nowMs))
    XCTAssertNil(query(.sleep, start: nowMs - maximum - 1, end: nowMs))
    XCTAssertNil(query(.workout, start: nowMs, end: nowMs))
    XCTAssertNil(query(.sleep, start: nowMs, end: nowMs + 1))
    XCTAssertNil(query(.sleep, start: Int64.min, end: Int64.max))
    XCTAssertNil(query(.workout, start: true, end: 2000))
    XCTAssertNil(query(.workout, start: 1.0, end: 2000))
    XCTAssertNil(query(.sleep, start: "1", end: 2000))
    XCTAssertNil(AppleHealthChartQuery.Kind(rawValue: "glucose"))
    XCTAssertNil(AppleHealthChartQuery.Kind(rawValue: "bloodPressure"))
    XCTAssertNil(
      AppleHealthChartQuery(
        kind: .sleep,
        arguments: ["kind": "workout", "startMs": 1, "endMs": 2],
        now: now
      )
    )
  }

  func testSleepStagesKeepOnlyAsleepTimesAndNoMetadata() throws {
    let type = try XCTUnwrap(HKObjectType.categoryType(forIdentifier: .sleepAnalysis))
    let request = try XCTUnwrap(query(.sleep, start: nowMs - 3_600_000, end: nowMs))
    var stages: [HKCategoryValueSleepAnalysis] = [.inBed, .awake]
    if #available(iOS 16.0, *) {
      stages += [.asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM]
    } else {
      stages.append(.asleep)
    }
    let samples = stages.map { stage in
      HKCategorySample(
        type: type,
        value: stage.rawValue,
        start: now.addingTimeInterval(-7200),
        end: now.addingTimeInterval(-1800),
        metadata: [HKMetadataKeyWasUserEntered: true]
      )
    }
    let result = try request.intervals(from: samples)
    XCTAssertEqual(result.count, stages.count - 2)
    for row in result {
      XCTAssertEqual(Set(row.keys), ["kind", "startMs", "endMs"])
      XCTAssertEqual(row["kind"] as? String, "sleep")
      XCTAssertEqual(row["startMs"] as? Int64, nowMs - 7_200_000)
      XCTAssertEqual(row["endMs"] as? Int64, nowMs - 1_800_000)
    }
  }

  func testWorkoutsRequireOverlapAndKeepOriginalEndpoints() throws {
    let request = try XCTUnwrap(
      query(.workout, start: nowMs - 3_600_000, end: nowMs - 900_000)
    )
    func workout(_ start: TimeInterval, _ end: TimeInterval) -> HKWorkout {
      HKWorkout(
        activityType: .walking,
        start: now.addingTimeInterval(start),
        end: now.addingTimeInterval(end)
      )
    }
    let valid = workout(-7200, -900)
    let result = try request.intervals(from: [
      workout(-7200, -3600), valid, workout(-900, -60), workout(-1800, 60),
      workout(-1800, -600),
    ])
    XCTAssertEqual(result.count, 1)
    let row = try XCTUnwrap(result.first)
    XCTAssertEqual(Set(row.keys), ["kind", "startMs", "endMs"])
    XCTAssertEqual(row["kind"] as? String, "workout")
    XCTAssertEqual(row["startMs"] as? Int64, nowMs - 7_200_000)
    XCTAssertEqual(row["endMs"] as? Int64, nowMs - 900_000)
    XCTAssertThrowsError(
      try request.intervals(from: Array(repeating: valid, count: AppleHealthChartQuery.limit + 1))
    )
    let sleep = try XCTUnwrap(query(.sleep, start: nowMs - 3_600_000, end: nowMs))
    XCTAssertThrowsError(try sleep.intervals(from: [valid]))
  }

  func testEachOptInSelectsOnlyItsTypesAndCompatibleUnits() throws {
    typealias Kind = AppleHealthChartQuery.Kind
    let bpm = HKUnit.count().unitDivided(by: .minute())
    let mappings: [Kind: (HKQuantityTypeIdentifier, HKUnit)] = [
      .water: (.dietaryWater, .literUnit(with: .milli)),
      .caffeine: (.dietaryCaffeine, .gramUnit(with: .milli)),
      .activeEnergy: (.activeEnergyBurned, .kilocalorie()),
      .basalEnergy: (.basalEnergyBurned, .kilocalorie()),
      .steps: (.stepCount, .count()),
      .distance: (.distanceWalkingRunning, .meterUnit(with: .kilo)),
      .exerciseTime: (.appleExerciseTime, .minute()),
      .flights: (.flightsClimbed, .count()),
      .heartRate: (.heartRate, bpm),
      .restingHeartRate: (.restingHeartRate, bpm),
      .heartRateVariability: (.heartRateVariabilitySDNN, .secondUnit(with: .milli)),
      .respiratoryRate: (.respiratoryRate, bpm),
      .oxygenSaturation: (.oxygenSaturation, .percent()),
      .weight: (.bodyMass, .gramUnit(with: .kilo)),
      .bodyFat: (.bodyFatPercentage, .percent()),
    ]
    XCTAssertEqual(Kind.allCases.count, mappings.count + 4)
    let cumulative: Set<Kind> = [
      .activeEnergy, .basalEnergy, .steps, .distance, .exerciseTime, .flights,
    ]
    for (kind, (identifier, unit)) in mappings {
      let type = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: identifier))
      XCTAssertEqual(kind.sampleTypes, [type])
      XCTAssertEqual(kind.metrics.first?.name, kind.rawValue)
      XCTAssertEqual(kind.metrics.first?.unit, unit)
      XCTAssertTrue(type.is(compatibleWith: unit))
      if cumulative.contains(kind) {
        XCTAssertEqual(kind.statisticsOptions, .cumulativeSum)
        XCTAssertEqual(type.aggregationStyle, .cumulative)
      } else if kind == .heartRate || kind == .respiratoryRate {
        XCTAssertEqual(kind.statisticsOptions, .discreteAverage)
        XCTAssertNotEqual(type.aggregationStyle, .cumulative)
      } else {
        XCTAssertNil(kind.statisticsOptions)
      }
    }
    for kind in [Kind.sleep, .workout, .mindful] {
      XCTAssertEqual(kind.sampleTypes?.count, 1)
      XCTAssertTrue(kind.metrics.isEmpty)
      XCTAssertNil(kind.statisticsOptions)
    }
  }

  func testNutritionIncludesOnlyApprovedMetricsAndSanitizedFoodNames() throws {
    let request = try XCTUnwrap(query(.nutrition, start: nowMs - 3_600_000, end: nowMs))
    let nutrients: [(HKQuantityTypeIdentifier, String)] = [
      (.dietaryEnergyConsumed, "calories"), (.dietaryCarbohydrates, "carbs"),
      (.dietaryProtein, "protein"), (.dietaryFatTotal, "fat"),
      (.dietarySugar, "sugar"), (.dietaryFiber, "fiber"),
    ]
    XCTAssertEqual(request.kind.sampleTypes?.count, nutrients.count)
    let samples = try nutrients.map { identifier, _ in
      HKQuantitySample(
        type: try XCTUnwrap(HKObjectType.quantityType(forIdentifier: identifier)),
        quantity: HKQuantity(
          unit: identifier == .dietaryEnergyConsumed ? .kilocalorie() : .gram(), doubleValue: 12.5
        ),
        start: now, end: now,
        metadata: [HKMetadataKeyFoodType: " \nApple\t\u{202E}  pie ", HKMetadataKeyWasUserEntered: true]
      )
    }
    let rows = try request.intervals(from: samples)
    XCTAssertEqual(rows.compactMap { $0["metric"] as? String }, nutrients.map { $0.1 })
    for row in rows {
      XCTAssertEqual(Set(row.keys), ["kind", "metric", "value", "food", "startMs", "endMs"])
      XCTAssertEqual(row["food"] as? String, "Apple pie")
      XCTAssertEqual(row["value"] as? Double, 12.5)
      XCTAssertEqual(row["kind"] as? String, "nutrition")
    }
    XCTAssertNil(AppleHealthChartQuery.foodName("\u{2066}\n\u{200F}\u{0000}\u{2029} "))
    let label = String(repeating: "a", count: 79)
    XCTAssertEqual(AppleHealthChartQuery.foodName(label + "🍏"), label)
    XCTAssertEqual(AppleHealthChartQuery.foodName(label + " b"), label)
    XCTAssertEqual(AppleHealthChartQuery.foodName(label + "b!"), label + "b")
  }

  func testQuantityPointsIntervalsAndFoodPrivacy() throws {
    let request = try XCTUnwrap(query(.water, start: nowMs - 3_600_000, end: nowMs))
    let type = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: .dietaryWater))
    func water(_ start: TimeInterval, _ end: TimeInterval) -> HKQuantitySample {
      HKQuantitySample(
        type: type, quantity: HKQuantity(unit: .liter(), doubleValue: 0.25),
        start: now.addingTimeInterval(start), end: now.addingTimeInterval(end),
        metadata: [HKMetadataKeyFoodType: "Test", HKMetadataKeyWasUserEntered: true]
      )
    }
    let rows = try request.intervals(from: [
      water(-3600, -3600), water(-7200, -600), water(0, 0), water(-1, 1),
    ])
    XCTAssertEqual(rows.count, 2)
    XCTAssertEqual(rows.first?["startMs"] as? Int64, nowMs - 7_200_000)
    XCTAssertEqual(rows.first?["endMs"] as? Int64, nowMs - 600_000)
    XCTAssertEqual(rows.last?["startMs"] as? Int64, nowMs)
    XCTAssertEqual(rows.last?["endMs"] as? Int64, nowMs)
    for row in rows {
      XCTAssertEqual(Set(row.keys), ["kind", "metric", "value", "startMs", "endMs"])
      XCTAssertEqual(try XCTUnwrap(row["value"] as? Double), 250, accuracy: 1e-8)
      XCTAssertEqual(row["metric"] as? String, "water")
    }
    let other = try XCTUnwrap(query(.caffeine, start: nowMs - 3_600_000, end: nowMs))
    XCTAssertThrowsError(try other.intervals(from: [water(0, 0)]))
  }

  func testPercentagesAndUnitsAreCheckedBeforeConversion() throws {
    for kind in [AppleHealthChartQuery.Kind.bodyFat, .oxygenSaturation] {
      let metric = try XCTUnwrap(kind.metrics.first)
      XCTAssertEqual(try metric.value(HKQuantity(unit: .percent(), doubleValue: 0.75)), 75)
      XCTAssertThrowsError(try metric.value(HKQuantity(unit: .percent(), doubleValue: 1.01)))
      XCTAssertThrowsError(try metric.value(HKQuantity(unit: .percent(), doubleValue: -0.1)))
      XCTAssertThrowsError(try metric.value(HKQuantity(unit: .meter(), doubleValue: 3)))
    }
  }

  func testHourlyStatisticsClipToClockAndSkipMissingData() throws {
    let request = try XCTUnwrap(query(.distance, start: nowMs - 3_600_000, end: nowMs))
    let anchor = request.hourAnchor
    XCTAssertEqual(Calendar.current.component(.minute, from: anchor), 0)
    XCTAssertEqual(Calendar.current.component(.second, from: anchor), 0)
    XCTAssertLessThanOrEqual(anchor, now.addingTimeInterval(-3600))
    XCTAssertGreaterThan(anchor, now.addingTimeInterval(-7200))
    let distance = HKQuantity(unit: .meter(), doubleValue: 750)
    func row(_ start: TimeInterval, _ end: TimeInterval) throws -> [String: Any]? {
      try request.hourlyRow(
        quantity: distance, start: now.addingTimeInterval(start), end: now.addingTimeInterval(end)
      )
    }
    let first = try XCTUnwrap(row(-5400, -1800))
    XCTAssertEqual(first["startMs"] as? Int64, nowMs - 3_600_000)
    XCTAssertEqual(first["endMs"] as? Int64, nowMs - 1_800_000)
    XCTAssertEqual(first["kind"] as? String, "distance")
    XCTAssertEqual(first["metric"] as? String, "distance")
    XCTAssertEqual(first["value"] as? Double, 0.75)
    let last = try XCTUnwrap(row(-1800, 1800))
    XCTAssertEqual(last["endMs"] as? Int64, nowMs)
    XCTAssertNil(try row(-7200, -3600))
    XCTAssertNil(try row(1, 3601))
    XCTAssertNil(try request.hourlyRow(quantity: nil, start: anchor, end: now))
    XCTAssertThrowsError(try request.intervals(from: []))
    let pulse = try XCTUnwrap(query(.heartRate, start: nowMs - 3_600_000, end: nowMs))
    let average = try pulse.hourlyRow(
      quantity: HKQuantity(unit: HKUnit.count().unitDivided(by: .second()), doubleValue: 1),
      start: now.addingTimeInterval(-3600), end: now
    )
    XCTAssertEqual(try XCTUnwrap(average?["value"] as? Double), 60, accuracy: 1e-8)
  }

  func testMindfulnessUsesOnlyCompletedTimes() throws {
    let request = try XCTUnwrap(query(.mindful, start: nowMs - 3_600_000, end: nowMs))
    let type = try XCTUnwrap(HKObjectType.categoryType(forIdentifier: .mindfulSession))
    let samples = [-3600, -1, 1].map { seconds in
      HKCategorySample(
        type: type, value: HKCategoryValue.notApplicable.rawValue,
        start: now.addingTimeInterval(-7200), end: now.addingTimeInterval(Double(seconds))
      )
    }
    let rows = try request.intervals(from: samples)
    XCTAssertEqual(rows.count, 1)
    let row = try XCTUnwrap(rows.first)
    XCTAssertEqual(Set(row.keys), ["kind", "startMs", "endMs"])
    XCTAssertEqual(row["kind"] as? String, "mindful")
    XCTAssertEqual(row["startMs"] as? Int64, nowMs - 7_200_000)
  }

  func testAuthorizationCompletesOnceIndependentlyOfChartSuspension() {
    let reads = AppleHealthChartReads(active: true)
    for success in [true, false] {
      var outcomes: [AppleHealthChartAuthorization.Outcome] = []
      let sheet = AppleHealthChartAuthorization { outcomes.append($0) }
      reads.setActive(false)
      sheet.complete(success)
      sheet.timeout()
      reads.setActive(true)
      sheet.complete(!success)
      XCTAssertEqual(outcomes, [.completed(success)])
    }
  }

  func testAuthorizationTimeoutReleasesReplyAndIgnoresLateHealthKitCallback() {
    var outcomes: [AppleHealthChartAuthorization.Outcome] = []
    weak var retainedByReply: NSMutableArray?
    let first: AppleHealthChartAuthorization
    do {
      let marker = NSMutableArray()
      retainedByReply = marker
      first = AppleHealthChartAuthorization { outcome in
        marker.add("replied")
        outcomes.append(outcome)
      }
    }
    XCTAssertNotNil(retainedByReply)
    first.timeout()
    XCTAssertNil(retainedByReply)
    let retry = AppleHealthChartAuthorization { outcomes.append($0) }
    first.complete(true)
    first.timeout()
    XCTAssertEqual(outcomes, [.timedOut])
    retry.complete(true)
    XCTAssertEqual(outcomes, [.timedOut, .completed(true)])
  }

  private func sampleQuery(_ identifier: HKQuantityTypeIdentifier) throws -> HKSampleQuery {
    let type = try XCTUnwrap(HKObjectType.quantityType(forIdentifier: identifier))
    return HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: nil) {
      _, _, _ in
    }
  }

  func testCancellationStopsOnlyCurrentNutritionQueryAndRejectsLateCallbacks() throws {
    let reads = AppleHealthChartReads(active: true)
    var stopped: [HKQuery] = []
    var replies: [String] = []
    let nutrition = try XCTUnwrap(
      reads.begin(.nutrition, stop: { stopped.append($0) }) { response in
        replies.append(response as? String ?? "cancelled")
      }
    )
    let water = try XCTUnwrap(
      reads.begin(.water, stop: { stopped.append($0) }) { response in
        replies.append(response as? String ?? "cancelled")
      }
    )
    let waterQuery = try sampleQuery(.dietaryWater)
    let first = try sampleQuery(.dietaryEnergyConsumed)
    let second = try sampleQuery(.dietaryCarbohydrates)
    let third = try sampleQuery(.dietaryProtein)
    XCTAssertTrue(reads.attach(waterQuery, to: water))
    XCTAssertTrue(reads.attach(first, to: nutrition))
    XCTAssertTrue(reads.accept(first, for: nutrition))
    XCTAssertTrue(reads.attach(second, to: nutrition))
    XCTAssertFalse(reads.accept(first, for: nutrition))
    reads.cancel(.nutrition)
    reads.cancel(.nutrition)
    XCTAssertEqual(stopped, [second])
    XCTAssertFalse(reads.accept(second, for: nutrition))
    XCTAssertFalse(reads.attach(third, to: nutrition))
    reads.finish(nutrition, response: "late")
    XCTAssertTrue(reads.accept(waterQuery, for: water))
    reads.finish(water, response: "water")
    reads.finish(water, response: "duplicate")
    XCTAssertEqual(replies, ["cancelled", "water"])
  }

  func testSuspendingAllReadsAlsoDiscardsPendingConversionUntilResume() throws {
    let reads = AppleHealthChartReads(active: true)
    var stopped: [HKQuery] = []
    var replies = 0
    func begin(_ kind: AppleHealthChartQuery.Kind) -> AppleHealthChartReads.Read? {
      reads.begin(kind, stop: { stopped.append($0) }) { _ in replies += 1 }
    }
    let nutrition = try XCTUnwrap(begin(.nutrition))
    let steps = try XCTUnwrap(begin(.steps))
    let water = try XCTUnwrap(begin(.water))
    let calories = try sampleQuery(.dietaryEnergyConsumed)
    let stepCount = HKStatisticsCollectionQuery(
      quantityType: try XCTUnwrap(HKObjectType.quantityType(forIdentifier: .stepCount)),
      quantitySamplePredicate: nil, options: .cumulativeSum, anchorDate: now,
      intervalComponents: DateComponents(hour: 1)
    )
    let waterQuery = try sampleQuery(.dietaryWater)
    XCTAssertTrue(reads.attach(calories, to: nutrition))
    XCTAssertTrue(reads.attach(stepCount, to: steps))
    XCTAssertTrue(reads.attach(waterQuery, to: water))
    XCTAssertTrue(reads.accept(waterQuery, for: water))
    reads.setActive(false)
    reads.setActive(false)
    XCTAssertEqual(stopped.count, 2)
    XCTAssertTrue(stopped.contains { $0 === calories })
    XCTAssertTrue(stopped.contains { $0 === stepCount })
    XCTAssertEqual(replies, 3)
    XCTAssertNil(begin(.nutrition))
    XCTAssertEqual(replies, 4)
    reads.setActive(true)
    let fresh = try XCTUnwrap(begin(.nutrition))
    XCTAssertFalse(reads.accept(calories, for: nutrition))
    XCTAssertFalse(reads.attach(calories, to: nutrition))
    reads.finish(water, response: "late conversion")
    reads.finish(nutrition, response: "late nutrition")
    XCTAssertEqual(replies, 4)
    XCTAssertTrue(reads.attach(calories, to: fresh))
    XCTAssertTrue(reads.accept(calories, for: fresh))
    reads.finish(fresh, response: "fresh")
    XCTAssertEqual(replies, 5)
  }

  func testReadDecisionRemainsIndistinguishableFromEmptyResults() {
    for code in [HKError.Code.errorNoData, .errorAuthorizationDenied,
      .errorAuthorizationNotDetermined, .errorRequiredAuthorizationDenied]
    {
      let error = NSError(domain: HKErrorDomain, code: code.rawValue)
      XCTAssertNil(AppleHealthChartChannel.readError(error))
    }
    let locked = NSError(domain: HKErrorDomain, code: HKError.Code.errorDatabaseInaccessible.rawValue)
    XCTAssertNotNil(AppleHealthChartChannel.readError(locked))
  }

  func testPackagePhotoIsBoundedAndUsesTheStoredOrientation() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    let canvas = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 4096, height: 256))
    let image = try XCTUnwrap(CIContext().createCGImage(canvas, from: canvas.extent))
    let jpeg = try XCTUnwrap(
      CGImageDestinationCreateWithURL(file as CFURL, "public.jpeg" as CFString, 1, nil))
    let properties = [kCGImagePropertyOrientation: CGImagePropertyOrientation.right.rawValue]
    CGImageDestinationAddImage(jpeg, image, properties as CFDictionary)
    XCTAssertTrue(CGImageDestinationFinalize(jpeg))
    let selected = try XCTUnwrap(SensorQRCodes.photo(at: file))
    XCTAssertEqual(selected.width, 128)
    XCTAssertEqual(selected.height, 2048)
  }

  func testPackagePhotoRejectsInvalidAndOversizedFilesAndMultipleFrames() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try Data([0, 1, 2]).write(to: file)
    XCTAssertNil(SensorQRCodes.photo(at: file))
    let canvas = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 64, height: 64))
    let image = try XCTUnwrap(CIContext().createCGImage(canvas, from: canvas.extent))
    let gif = try XCTUnwrap(
      CGImageDestinationCreateWithURL(file as CFURL, "com.compuserve.gif" as CFString, 2, nil))
    CGImageDestinationAddImage(gif, image, nil)
    CGImageDestinationAddImage(gif, image, nil)
    XCTAssertTrue(CGImageDestinationFinalize(gif))
    XCTAssertNil(SensorQRCodes.photo(at: file))
    let png = try XCTUnwrap(
      CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil))
    CGImageDestinationAddImage(png, image, nil)
    XCTAssertTrue(CGImageDestinationFinalize(png))
    XCTAssertNotNil(SensorQRCodes.photo(at: file))
    let oversized = try FileHandle(forWritingTo: file)
    try oversized.truncate(atOffset: 32 * 1024 * 1024 + 1)
    try oversized.close()
    XCTAssertNil(SensorQRCodes.photo(at: file))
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
    #if targetEnvironment(simulator)
      // Vision has no inference context in the simulator. The macOS tests
      // decode real images with this same source file.
      throw XCTSkip("Image decoding needs a device or a Mac")
    #endif
    func decode(_ texts: [String]) throws -> String? {
      try SensorQRCodes.decode(VNImageRequestHandler(cgImage: image(texts)))
    }
    XCTAssertEqual(try decode(["SYNTHETIC1"]), "SYNTHETIC1")
    XCTAssertNil(try decode(["SYNTHETIC1", "SYNTHETIC2"]))
    XCTAssertNil(try decode([]))
  }
}
