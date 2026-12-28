## Unreleased

- Keep connectability changes when suppressing duplicate advertisements.
  The optional `BleLocalConnectionLookup` reports Android bonds or Apple
  system connections only for exact scan matches. It initiates no connection.

- Opt iOS and macOS into sensor-side bond release with manual system
  cleanup. Report an unknown local bond on unsupported hosts. Reject
  characteristic handles that belong to another service or peer and
  reject disconnect completion if the plugin still reports a live link.

- Preserve the exact advertised name during unfiltered scans. Ignore cached
  platform names and keep updates that add name or service data evidence.
  Service-filtered scans retain their existing name fallback.
- End discovery at the requested deadline, even when the native scanner
  stalls during startup or omits its stop event. Bound cancellation, isolate
  replacement scans and release the macOS lookup on a stalled start or stop.
- Bound Android bond-state and pre-connect scan waits. Use the native plugin's
  timeout for characteristic reads so setup recovery waits for its lock.

- On macOS, rediscover a saved CoreBluetooth peripheral by its exact identifier
  when the system lookup misses. A bounded scan and one connection retry let a
  verified sensor return to range while preserving active discovery.

- Give notification subscriptions a timeout owned by FlutterBluePlus, so a
  failed CCCD write releases the plugin operation mutex before setup recovery.
- Observe Android bond transitions before starting `createBond`, so an
  immediate bonding rejection is not lost when the GATT link disconnects.
- Give service discovery a dedicated 30-second timeout owned by
  FlutterBluePlus. This prevents an earlier Dart timeout from returning while
  the plugin still holds its BLE operation mutex.
- Stop active FlutterBluePlus scans before every connection attempt and avoid
  the unused Service Changed subscription during discovery, improving setup on
  Android Bluetooth stacks that cannot connect reliably while scanning.
- Translate `flutter_blue_plus`, platform-channel, adapter-state, and timeout
  failures into privacy-safe `BleFailure` values without retaining native
  descriptions or device identifiers.

## 1.1.0

- Add a fail-closed helper for setting `flutter_blue_plus` Dart/native logging
  to `none` before release BLE operations.

## 1.0.0

- Initial version.
