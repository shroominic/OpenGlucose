import CoreBluetooth
import Foundation
import UIKit

final class AidexBackgroundMonitor: NSObject {
  static let shared = AidexBackgroundMonitor()

  private let aidexService = CBUUID(string: "181F")
  private let stateRestoreIdentifier = "com.aidex.cgm.background-monitor"
  private let restrictedState = NativeRestrictedStateStore.shared
  private let bluetoothQueue = DispatchQueue(
    label: "com.aidex.cgm.background-monitor"
  )

  private var centralManager: CBCentralManager?
  private var isScanning = false
  private var targetSensorName: String?
  private var targetSerial: String?
  private var lastExpiryCheck: Date?
  private var isAppActive = true

  private override init() {
    super.init()
  }

  func applicationDidFinishLaunching() {
    loadStoredTarget()
    isAppActive = UIApplication.shared.applicationState == .active
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(applicationDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(applicationDidEnterBackground),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    refreshScanState()
  }

  func configureTarget(sensorName: String, serial: String?) throws {
    let normalizedName = sensorName.trimmingCharacters(in: .whitespacesAndNewlines)
    let normalizedSerial = serial?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .uppercased()

    let nextSensorName = normalizedName.isEmpty ? nil : normalizedName
    let nextSerial = normalizedSerial?.isEmpty == true ? nil : normalizedSerial
    try restrictedState.saveBackgroundTarget(
      sensorName: nextSensorName,
      serial: nextSerial
    )
    targetSensorName = nextSensorName
    targetSerial = nextSerial
    refreshScanState()
  }

  func clearTarget() throws {
    var persistenceError: Error?
    do {
      try restrictedState.clearBackgroundTarget()
    } catch {
      persistenceError = error
    }
    targetSensorName = nil
    targetSerial = nil
    stopScan()
    if let persistenceError {
      throw persistenceError
    }
  }

  private func ensureCentralManager() {
    guard centralManager == nil else {
      return
    }
    centralManager = CBCentralManager(
      delegate: self,
      queue: bluetoothQueue,
      options: [
        CBCentralManagerOptionRestoreIdentifierKey: stateRestoreIdentifier,
        CBCentralManagerOptionShowPowerAlertKey: false,
      ]
    )
  }

  private func loadStoredTarget() {
    guard let target = try? restrictedState.backgroundTarget() else {
      targetSensorName = nil
      targetSerial = nil
      return
    }
    targetSensorName = target.sensorName
    targetSerial = target.serial
  }

  private var hasTarget: Bool {
    guard let targetSensorName, !targetSensorName.isEmpty else {
      return targetSerial?.isEmpty == false
    }
    return true
  }

  private func refreshScanState() {
    guard hasTarget, shouldMonitorInCurrentAppState else {
      stopScan()
      return
    }
    ensureCentralManager()
    guard let centralManager, centralManager.state == .poweredOn else {
      return
    }
    startScanIfNeeded()
  }

  private var shouldMonitorInCurrentAppState: Bool {
    !isAppActive
  }

  @objc
  private func applicationDidBecomeActive() {
    isAppActive = true
    refreshScanState()
  }

  @objc
  private func applicationDidEnterBackground() {
    isAppActive = false
    refreshScanState()
  }

  private func startScanIfNeeded() {
    guard !isScanning, let centralManager, centralManager.state == .poweredOn else {
      return
    }
    centralManager.scanForPeripherals(
      withServices: [aidexService],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
    )
    isScanning = true
  }

  private func stopScan() {
    guard isScanning, let centralManager else {
      return
    }
    centralManager.stopScan()
    isScanning = false
  }

  private func matchesTarget(name: String?) -> Bool {
    let candidate = name?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .uppercased() ?? ""
    if candidate.isEmpty {
      return false
    }
    if let targetSerial, !targetSerial.isEmpty, candidate.contains(targetSerial) {
      return true
    }
    if let targetSensorName,
       !targetSensorName.isEmpty,
       candidate == targetSensorName.uppercased()
    {
      return true
    }
    return false
  }

  // Advertisements can repeat and do not carry a verified observation time.
  // Use them only to check expiry. They must never create or refresh a value.
  private func checkActivityExpiry() {
    let now = Date()
    if let lastExpiryCheck, (0.0..<45.0).contains(now.timeIntervalSince(lastExpiryCheck)) {
      return
    }
    lastExpiryCheck = now
    GlucoseLiveActivityController.shared.expireBackgroundActivityIfNeeded()
  }
}

extension AidexBackgroundMonitor: CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    refreshScanState()
  }

  func centralManager(
    _ central: CBCentralManager,
    willRestoreState dict: [String: Any]
  ) {
    loadStoredTarget()
    isScanning = central.isScanning
    refreshScanState()
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    let localName = (
      advertisementData[CBAdvertisementDataLocalNameKey] as? String ??
      peripheral.name
    )
    guard matchesTarget(name: localName) else {
      return
    }
    checkActivityExpiry()
  }
}
