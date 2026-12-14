# OpenGlucose app

This directory contains the Flutter reference app for the OpenGlucose CGM
packages. The historical directory name is `openhealth`; the product and Dart
package name are OpenGlucose and `openglucose`.

> [!CAUTION]
> This early-stage wellness/reference app is not a medical device. Do not use it
> for diagnosis, dosing, treatment, or emergency decisions.

## Driver selection

- iOS and Android builds create `AidexSensorDriver` with the
  `FlutterBluePlusTransport` platform adapter.
- The macOS app uses the same driver. A saved session reconnected and
  received live and historical readings on one physical setup. It cannot remove a local
  Bluetooth bond or run the confirmed sensor-transfer action.
- Web builds and widget tests create `DemoCgmDriver`, allowing UI development
  without Bluetooth hardware.
- A successful demo run does not validate a physical sensor or native
  background behavior.

## Run locally

Use the repository-approved Flutter toolchain. Bootstrap the entire workspace
from its root first:

```sh
make bootstrap
```

For a hardware-free demo:

```sh
cd openhealth
flutter run -d chrome
```

For a connected mobile target:

```sh
cd openhealth
flutter devices
flutter run -d <device-id>
```

Mobile operation depends on Bluetooth availability, granted platform
permissions, and a supported sensor. Never add provisioning profiles, signing
keys, `.env` files, sensor exports, or identifiers to the repository.

For Mac installation and hardware limitations, see
[`docs/macos-preview.md`](../docs/macos-preview.md).

### Find and reconnect a sensor

A search takes up to six seconds. Keep the sensor nearby. If you need to
retry, start a new search. The previous search cannot add late results.

After a temporary link failure, the app waits 3, 6, 12 and 24 seconds
between retries. On a phone, use **Try again** after the last attempt.
The Mac menu bar continues checking for a saved sensor every five minutes.
Pairing or permission errors need user action. Keep the existing selection
and wait for a new sensor reading. The chart can already show saved history
while the main value is unavailable.

### Android pairing recovery

Allow OpenGlucose access to **Nearby devices** and **Location**, and keep the
phone's system Location setting on while scanning. Keep the phone close to the
sensor and accept Android's pairing prompt when it appears.

If pairing reports that the sensor became unavailable, it may be out of range
or another phone may still be connected or bonded. OpenGlucose does not claim
that one sensor supports concurrent direct-BLE readers. Stop the other phone's
connection, if applicable, and retry explicitly. Do not reset or unpair an
active sensor as a generic recovery step; the app does not do either
automatically.

### iPhone startup and exports

Unlock the iPhone to let OpenGlucose open protected storage. If startup
fails, use **Try again** after unlocking. Keep your app data.
When sharing an archive, keep the app open until the system share sheet
appears. Cancel the sheet before you start a different export.

## Verify changes

Run the shared checks from the repository root:

```sh
make check
```

For app-only iteration:

```sh
cd openhealth
flutter analyze
flutter test
flutter build web
```

The repository-wide `make check` covers formatting, static analysis,
unit/widget tests, the deterministic demo lifecycle integration test, Android
and web builds, and the negative Android release-signing gate. On macOS it also
runs the unsigned iOS build and `RunnerTests` on the pinned simulator, plus the
ad-hoc-signed macOS app and native macOS tests. Physical-device end-to-end
automation is still deferred.

Focused native iteration can use `make build-android`, `make build-ios`,
`make test-ios-native`, `make build-macos`, or `make test-macos-native`.
User-interface changes require behavior checks and screenshots on the affected
form factors; see [CONTRIBUTING.md](../CONTRIBUTING.md).

## Architecture and support

- [Workspace architecture](../docs/architecture/README.md)
- [Compatibility policy](../docs/compatibility.md)
- [Dependency policy](../docs/dependencies.md)
- [Support](../SUPPORT.md)
- [Security reporting](../SECURITY.md)

The application is not a substitute for the sensor manufacturer's supported
software, medical advice, or emergency services.
