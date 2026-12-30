import Flutter
import Foundation
import UIKit

enum LocalEraseGate {
  // Dart removes the marker only after settings and all stores are gone.
  // Recheck at dispatch time, including work queued before the erase request.
  static func allowsWrites(applicationSupport: URL? = nil) -> Bool {
    (try? pending(applicationSupport: applicationSupport)) == false
  }

  static func pending(applicationSupport: URL? = nil) throws -> Bool {
    let support = try applicationSupport ?? FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
    )
    let marker = support.appendingPathComponent("OpenGlucose/erase-v1.pending")
    do {
      let type = try FileManager.default.attributesOfItem(atPath: marker.path)[.type]
      guard type as? FileAttributeType == .typeRegular,
            try Data(contentsOf: marker) == Data("openglucose-erase-v1".utf8) else {
        throw NativeRestrictedStateStoreError.invalidFile
      }
      return true
    } catch CocoaError.fileReadNoSuchFile {
      return false
    }
  }

  static func clearSettings(_ defaults: UserDefaults = .standard) -> Bool {
    let keys = [
      NativeRestrictedStateStore.legacySensorNameKey,
      NativeRestrictedStateStore.legacySensorSerialKey,
      NativeRestrictedStateStore.legacyLiveActivityPayloadKey,
      "com.aidex.cgm.live_activity.sensitiveLockScreenOptIn",
    ]
    for key in keys { defaults.removeObject(forKey: key) }
    return defaults.synchronize() && keys.allSatisfy { defaults.object(forKey: $0) == nil }
  }

  // Both callbacks run on the main queue. Start both cleanups immediately
  // and acknowledge neither phase until every old display has been retired.
  static func clearDisplays(
    cancelReminders: (@escaping (Bool) -> Void) -> Void,
    endActivities: (@escaping () -> Void) -> Void,
    completion: @escaping (Bool) -> Void
  ) {
    let cleanup = DispatchGroup()
    var removed = false
    cleanup.enter()
    cancelReminders { success in
      removed = success
      cleanup.leave()
    }
    cleanup.enter()
    endActivities { cleanup.leave() }
    cleanup.notify(queue: .main) { completion(removed) }
  }
}

/// Wait on the main queue instead of polling or treating a locked container as
/// an empty installation. Recheck the condition on every wake-up and request.
final class ProtectedDataGate {
  private let isAvailable: () -> Bool
  private let center: NotificationCenter
  private var observers: [NSObjectProtocol] = []
  private var pending: [() -> Void] = []

  init(
    center: NotificationCenter = .default,
    isAvailable: @escaping () -> Bool = { UIApplication.shared.isProtectedDataAvailable }
  ) {
    self.center = center
    self.isAvailable = isAvailable
    for event in [
      UIApplication.protectedDataDidBecomeAvailableNotification,
      UIApplication.didBecomeActiveNotification,
    ] {
      observers.append(center.addObserver(
        forName: event, object: nil, queue: .main
      ) { [weak self] _ in
        self?.resumeIfAvailable()
      })
    }
  }

  deinit {
    for observer in observers {
      center.removeObserver(observer)
    }
  }

  func whenAvailable(_ action: @escaping () -> Void) {
    dispatchPrecondition(condition: .onQueue(.main))
    pending.append(action)
    resumeIfAvailable()
  }

  private func resumeIfAvailable() {
    guard !pending.isEmpty, isAvailable() else { return }
    let ready = pending
    pending.removeAll()
    for action in ready { action() }
  }
}

private enum PrivacyStorageError: LocalizedError {
  case invalidArguments
  case invalidLocation
  case invalidArtifact
  case fileCreationFailed
  case backupExclusionFailed
  case fileProtectionFailed

  var errorDescription: String? {
    switch self {
    case .invalidArguments:
      return "Expected non-empty privacy-storage paths."
    case .invalidLocation:
      return "Restricted storage must be inside Application Support."
    case .invalidArtifact:
      return "A restricted storage artifact is not a regular file."
    case .fileCreationFailed:
      return "A protected database artifact could not be created."
    case .backupExclusionFailed:
      return "Restricted storage could not be excluded from backup."
    case .fileProtectionFailed:
      return "Complete iOS file protection could not be verified."
    }
  }
}

/// Owns the native half of the fail-closed privacy gate used by restricted
/// Flutter storage. Keeping the channel alive for the engine lifetime avoids
/// relying on a handler retained only by an autoreleased channel object.
final class PrivacyStorageChannel {
  private let channel: FlutterMethodChannel

  init(
    messenger: FlutterBinaryMessenger,
    protectedData: ProtectedDataGate,
    reminders: ExperimentReminderChannel,
    prepareStartup: @escaping () throws -> Void
  ) {
    channel = FlutterMethodChannel(
      name: "com.openglucose.app/privacy_storage",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      do {
        switch call.method {
        case "suspendForErase", "verifyErasedSettings":
          guard try LocalEraseGate.pending() else {
            throw NativeRestrictedStateStoreError.invalidFile
          }
          let suspend = call.method == "suspendForErase"
          if suspend { try? AidexBackgroundMonitor.shared.clearTarget() }
          LocalEraseGate.clearDisplays(
            cancelReminders: reminders.suspendForErase,
            endActivities: { GlucoseLiveActivityController.shared.enforceLaunchPrivacy(completion: $0) }
          ) { removed in
            guard removed, (try? LocalEraseGate.pending()) == true else {
              result(Self.storageFailure())
              return
            }
            result(suspend ? nil : LocalEraseGate.clearSettings())
          }
        case "prepareStartup":
          protectedData.whenAvailable {
            do {
              try prepareStartup()
              result(true)
            } catch {
              result(Self.storageFailure())
            }
          }
        case "excludeFromBackup":
          let arguments = try Self.arguments(call.arguments)
          guard let path = Self.nonEmptyString(arguments["path"]) else {
            throw PrivacyStorageError.invalidArguments
          }
          try ProtectedHealthDatabaseStorage.excludeFromBackupAndVerify(
            URL(fileURLWithPath: path)
          )
          result(true)
        case "prepareProtectedDatabase":
          let arguments = try Self.arguments(call.arguments)
          guard
            let directoryPath = Self.nonEmptyString(
              arguments["directoryPath"]
            ),
            let databasePath = Self.nonEmptyString(arguments["databasePath"])
          else {
            throw PrivacyStorageError.invalidArguments
          }
          try ProtectedHealthDatabaseStorage.prepare(
            directoryPath: directoryPath,
            databasePath: databasePath
          )
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch {
        result(Self.storageFailure())
      }
    }
  }

  private static func storageFailure() -> FlutterError {
    FlutterError(
      code: "privacy_storage_failed",
      message: "Protected storage is unavailable.",
      details: nil
    )
  }

  private static func arguments(_ value: Any?) throws -> [String: Any] {
    guard let arguments = value as? [String: Any] else {
      throw PrivacyStorageError.invalidArguments
    }
    return arguments
  }

  private static func nonEmptyString(_ value: Any?) -> String? {
    guard let value = value as? String else {
      return nil
    }
    let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return normalized.isEmpty ? nil : normalized
  }
}

/// Establishes a dedicated database directory with the strongest iOS data-at-
/// rest class that remains practical for foreground health-data access.
///
/// The directory and every SQLite artifact are protected and excluded before
/// sqflite opens the database. Empty sidecars are valid SQLite inputs and let
/// us set attributes before SQLite can put health data in WAL/SHM/journal files.
enum ProtectedHealthDatabaseStorage {
  private static let fileManager = FileManager.default
  private static let sidecarSuffixes = ["", "-wal", "-shm", "-journal"]

  /// Older database setup applied complete protection to intermediate
  /// directories too. Repair only the shared container. Never change the
  /// protection of a child, including the database and its sidecars.
  static func prepareSharedDirectory(applicationSupport: URL? = nil) throws {
    let support = try applicationSupport ?? fileManager.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: true
    )
    let directory = support.appendingPathComponent("OpenGlucose", isDirectory: true)
    if !fileManager.fileExists(atPath: directory.path) {
      try fileManager.createDirectory(at: directory, withIntermediateDirectories: false)
    }
    let attributes = try fileManager.attributesOfItem(atPath: directory.path)
    guard attributes[.type] as? FileAttributeType == .typeDirectory else {
      throw PrivacyStorageError.invalidArtifact
    }
    #if !targetEnvironment(simulator)
    // The simulator's host filesystem does not implement iOS Data Protection.
    try repairSharedProtection(current: attributes[.protectionKey] as? FileProtectionType) {
      protection in
      try fileManager.setAttributes([.protectionKey: protection], ofItemAtPath: directory.path)
      let repaired = try fileManager.attributesOfItem(atPath: directory.path)
      return repaired[.protectionKey] as? FileProtectionType
    }
    #endif
    try excludeFromBackupAndVerify(directory)
  }

  static func repairSharedProtection(
    current: FileProtectionType?,
    setAndRead: (FileProtectionType) throws -> FileProtectionType?
  ) throws {
    let required = FileProtectionType.completeUntilFirstUserAuthentication
    guard current != required else { return }
    guard try setAndRead(required) == required else {
      throw PrivacyStorageError.fileProtectionFailed
    }
  }

  static func prepare(directoryPath: String, databasePath: String) throws {
    let locations = try validatedLocations(
      directoryPath: directoryPath,
      databasePath: databasePath
    )
    try prepareDirectory(locations.directory)
    for suffix in sidecarSuffixes {
      let artifact = URL(fileURLWithPath: locations.database.path + suffix)
      try prepareRegularFile(artifact)
    }
  }

  static func excludeFromBackupAndVerify(_ sourceURL: URL) throws {
    guard fileManager.fileExists(atPath: sourceURL.path) else {
      throw PrivacyStorageError.invalidArtifact
    }
    var url = sourceURL
    do {
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try url.setResourceValues(values)
      let excluded = try url.resourceValues(
        forKeys: [.isExcludedFromBackupKey]
      ).isExcludedFromBackup
      guard excluded == true else {
        throw PrivacyStorageError.backupExclusionFailed
      }
    } catch let error as PrivacyStorageError {
      throw error
    } catch {
      throw PrivacyStorageError.backupExclusionFailed
    }
  }

  private static func validatedLocations(
    directoryPath: String,
    databasePath: String
  ) throws -> (directory: URL, database: URL) {
    let applicationSupport = try fileManager.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: true
    ).standardizedFileURL.resolvingSymlinksInPath()
    let directory = URL(
      fileURLWithPath: directoryPath,
      isDirectory: true
    ).standardizedFileURL.resolvingSymlinksInPath()
    let database = URL(
      fileURLWithPath: databasePath,
      isDirectory: false
    ).standardizedFileURL.resolvingSymlinksInPath()

    guard
      isDescendant(directory, of: applicationSupport),
      database.deletingLastPathComponent() == directory,
      !database.lastPathComponent.isEmpty
    else {
      throw PrivacyStorageError.invalidLocation
    }
    return (directory, database)
  }

  private static func isDescendant(_ candidate: URL, of parent: URL) -> Bool {
    candidate.path.hasPrefix(parent.path + "/")
  }

  private static func prepareDirectory(_ directory: URL) throws {
    try fileManager.createDirectory(
      at: directory.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    if !fileManager.fileExists(atPath: directory.path) {
      try fileManager.createDirectory(
        at: directory,
        withIntermediateDirectories: false,
        attributes: [.protectionKey: FileProtectionType.complete]
      )
    }
    let attributes = try fileManager.attributesOfItem(atPath: directory.path)
    guard attributes[.type] as? FileAttributeType == .typeDirectory else {
      throw PrivacyStorageError.invalidArtifact
    }
    try applyAndVerifyCompleteProtection(directory)
    try excludeFromBackupAndVerify(directory)
  }

  private static func prepareRegularFile(_ file: URL) throws {
    if fileManager.fileExists(atPath: file.path) {
      let attributes = try fileManager.attributesOfItem(atPath: file.path)
      guard attributes[.type] as? FileAttributeType == .typeRegular else {
        throw PrivacyStorageError.invalidArtifact
      }
    } else {
      let created = fileManager.createFile(
        atPath: file.path,
        contents: Data(),
        attributes: [.protectionKey: FileProtectionType.complete]
      )
      guard created else {
        throw PrivacyStorageError.fileCreationFailed
      }
    }
    try applyAndVerifyCompleteProtection(file)
    try excludeFromBackupAndVerify(file)
  }

  private static func applyAndVerifyCompleteProtection(_ url: URL) throws {
    do {
      try fileManager.setAttributes(
        [.protectionKey: FileProtectionType.complete],
        ofItemAtPath: url.path
      )
      let attributes = try fileManager.attributesOfItem(atPath: url.path)
      guard
        let protection = attributes[.protectionKey] as? FileProtectionType,
        protection == .complete
      else {
        throw PrivacyStorageError.fileProtectionFailed
      }
    } catch let error as PrivacyStorageError {
      throw error
    } catch {
      throw PrivacyStorageError.fileProtectionFailed
    }
  }
}
