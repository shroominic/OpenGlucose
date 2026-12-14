# OpenGlucose app

This directory contains the Flutter reference app for the OpenGlucose CGM
packages. The historical directory name is `openhealth`; the product and Dart
package name are OpenGlucose and `openglucose`.

> [!CAUTION]
> This early-stage wellness/reference app is not a medical device. Do not use it
> for diagnosis, dosing, treatment, or emergency decisions.

## Dashboard

Choose **Explore sample data** to try the dashboard without a sensor. These
Flutter renders use synthetic readings and events in a 393 × 852 point iOS
layout. They omit the system status bar.

| Now in light mode | Now in dark mode | Design |
| --- | --- | --- |
| ![Light glucose chart with sleep, meal and exercise](../docs/images/glance-light.png) | ![Dark glucose chart with duration tracks](../docs/images/glance-dark.png) | ![Design preferences](../docs/images/glance-design.png) |

| Trends | Log | Add an event |
| --- | --- | --- |
| ![Time in range and daily profile](../docs/images/glance-trends.png) | ![Sample events and time spans](../docs/images/glance-log.png) | ![Six event types](../docs/images/glance-quick.png) |

- Tap or drag across **Now** to inspect a reading. **Back to latest** clears
  the selection. Gaps remain blank. The current value disappears during
  connection faults, after sensor expiry, and when more than ten minutes
  old. A hollow dot indicates a muted or provisional endpoint.
- Tap **+** to log an event at the selected time or the current time. Check
  both dates and times for sleep or exercise. Blue and violet bars show
  the part of each activity inside the chart window. Copper icons mark
  meals and coffee.
- Tap an icon above the chart or a duration bar for details. A dotted line
  points to the nearest recorded reading at the event start, or at the end
  if the start is offscreen. Groups, gaps and provisional data have no
  line. Open **Log** to edit an entry or confirm its deletion.
- Use **Trends** for 24 hours, 7 days or 14 days. The profile summarizes
  half-hour periods. Open **Details** for coverage, metrics and the weekly
  recap. A dash means there is insufficient coverage.
- In **Settings → Design**, choose System (default), Light or Dark. Change
  the text size, initial chart window, target shading, status colors, event
  visibility and event colors. Icons and times remain available with colors
  off. **Reset design** preserves glucose units, target limits and records.
  The gear in the sample dashboard opens Design directly. Appearance changes
  persist, while sample readings and events stay in memory.

See [privacy and data handling](../docs/privacy/data-handling.md) for journal
retention and device verification limits.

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
