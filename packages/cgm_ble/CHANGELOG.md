## Unreleased

- Add nullable `BleScanResult.connectable` and the optional
  `BleLocalConnectionLookup` capability for positive, scan-scoped hints.
  Existing transports can omit both. Publish as a minor update.

- Add the optional `BleSensorBondRelease` contract for hosts that can request
  sensor-side unpairing but cannot inspect or remove a system pairing. Existing
  `BleConnection` implementations do not opt in automatically.

- Add identifier-free BLE failure categories, operations, retry policy, and
  metadata round-tripping for app-owned recovery presentation. This additive
  public API requires a minor version bump before independent publication.

## 1.0.0

- Initial version.
