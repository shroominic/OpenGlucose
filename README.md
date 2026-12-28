# OpenGlucose

OpenGlucose is an open-source, local-first Flutter workspace for exploring
continuous glucose monitor (CGM) data. It includes a reference mobile app, a
sensor-agnostic domain API, reusable Bluetooth Low Energy (BLE) contracts, and
an AiDEX/LinX protocol driver.

> [!CAUTION]
> OpenGlucose is early-stage wellness and reference software. It is not a
> medical device and must not be used for diagnosis, medication or insulin
> dosing, treatment decisions, or emergency monitoring. Confirm important
> readings with the sensor manufacturer's supported product and seek qualified
> medical help when appropriate.

## Workspace

| Path                                                     | Responsibility                                                          | Runtime |
| -------------------------------------------------------- | ----------------------------------------------------------------------- | ------- |
| [`openhealth/`](openhealth/)                             | OpenGlucose reference app and demo experience                           | Flutter |
| [`packages/cgm_core/`](packages/cgm_core/)               | Sensor-neutral readings, capabilities, snapshots, and session contracts | Dart    |
| [`packages/cgm_ble/`](packages/cgm_ble/)                 | Platform-neutral BLE transport interfaces                               | Dart    |
| [`packages/cgm_aidex/`](packages/cgm_aidex/)             | AiDEX/LinX protocol, session, history, calibration, and diagnostics     | Dart    |
| [`packages/cgm_cbio/`](packages/cgm_cbio/)               | Offline GS1 discovery and frame tests with synthetic inputs            | Dart    |
| [`packages/cgm_discovery/`](packages/cgm_discovery/)     | Beta sensor family and Bluetooth service checks                        | Dart    |
| [`packages/cgm_signal/`](packages/cgm_signal/)           | Calibration from meter checks and optional chart cleanup               | Dart    |
| [`packages/cgm_ble_flutter/`](packages/cgm_ble_flutter/) | `flutter_blue_plus` adapter for the BLE contracts                       | Flutter |

The package dependency direction and extension rules are documented in the
[architecture overview](docs/architecture/README.md). Mobile builds use the
real BLE-backed driver. Web and widget tests use a deterministic demo driver;
the web build is not evidence of hardware compatibility. See the
[sensor support guide](docs/supported-sensors.md) for enabled drivers,
platform requirements and the limits of experimental work.

## Android updates

If you use a GitHub release from 0.1.0 through 0.2.1, install the first
[GitHub APK](https://github.com/shroominic/OpenGlucose/releases/latest)
that includes the updater over your existing app. Keep the app installed to
preserve local history. After that, the GitHub build checks for a newer
stable release when you open the app, at most once a day. Select **Update**
and confirm in Android. **Later** skips the automatic offer for that version.
Use **Settings → Check for updates** to get it later or turn off daily checks.
The old debug-signed 0.0.1+10 build cannot update in place. Keep it
installed to preserve its local history.

## Development

The approved toolchain is Flutter 3.41.6, Dart 3.11.4, and Java 17. From a
clean checkout:

```sh
make bootstrap
make hooks
make check
```

`make hooks` installs the pinned repository hooks in the current worktree.
Hooks are fast local feedback; `make check` and CI remain authoritative.

On an Apple Silicon Mac, we recommend macOS 13 or later. Compatibility with
macOS 11 and 12 is unverified. Run `make run-macos` after bootstrap to build and
open OpenGlucose. Choose **Explore sample data** on first launch to
try the dashboard without a sensor. Click the menu-bar item to see the
reading, its age and a recent trend when available. Choose **Open app**
to show the full window. Use `make package-macos` to create a
DMG. See the [macOS installation guide](docs/macos-preview.md).

Useful focused commands include:

```sh
make format
make format-check
make lint
make typecheck
make test-unit
make test-integration
make test-e2e
make test
make build
```

The device end-to-end lane is explicitly deferred and currently reports that
status instead of claiming hardware coverage. `make check` runs tooling,
formatting, analysis, Dart/Flutter tests, Android and web builds, the negative
Android release-signing gate, and—on macOS—the unsigned iOS build plus native
Runner tests, the ad-hoc-signed macOS app, and its native tests. Focused
build targets remain available for iteration. The controls register assigns
the physical-device gap to `@shroominic`; the baseline-default approval records
a time-bounded exception through 2026-11-30, with redacted manual device
evidence still required for affected R2/R3 changes.

Run the demo UI without BLE hardware:

```sh
cd openhealth
flutter run -d chrome
```

Open **Sensor compatibility** on the search screen or in Settings to
check a model before pairing. See the [sensor guide](docs/supported-sensors.md)
for sensor selection and connection diagnostics.

Mobile development requires the platform Bluetooth permissions and a supported
sensor. See the [app README](openhealth/README.md) and
[compatibility policy](docs/compatibility.md) before interpreting hardware
results.

## Explore the dashboard

Use **Now** to inspect the glucose chart, **Trends** to compare readings
across a day or several days, and **Log** to add meals, exercise, sleep,
coffee, moods and notes. **Settings → Design** controls appearance, text
size and chart options. See the [screenshots and app guide](openhealth/README.md#dashboard).

Open **Settings → Apple Health** on iPhone or **Settings → Health Connect**
on Android to show sleep, workouts, meals, calories and other records beside
glucose. Choose from [19 optional categories](openhealth/README.md#show-health-records-on-the-chart).
OpenGlucose refreshes the last 24 hours while active and keeps the records
in memory. In the development build, open **Now → Activities** for
times and details. For a Galaxy
Watch, [connect Samsung Health](openhealth/README.md#samsung-health-and-galaxy-watch)
on the phone. Glucose export requires separate permission and a manual
sync. The optional Wear OS complication has its own switch.

## Product boundaries

- Core use remains available without an account or mandatory cloud service.
- Normalized domain models do not depend on a particular sensor vendor.
- Protocol logic stays separate from the native BLE plugin boundary.
- [Export raw readings](openhealth/README.md#export-raw-readings) from the
  current sensor or one archived session. Complete data export and deletion
  remain unverified. See
  [privacy and data handling](docs/privacy/data-handling.md).
- Analytics must remain explainable, and optional AI must not become a dosing
  or emergency-decision path.

On native platforms, the baseline moves restricted sensor state to a dedicated
application-support file. The web demo continues to persist its
`shared_preferences` values in the browser's origin-scoped `localStorage`; it is
not a private, encrypted, backup-excluded, or supported health-data store. The
[Mac app](docs/macos-preview.md) is ad-hoc signed and has limited physical
device coverage. Check the Mac guide before installing it.

The current implementation is not yet a production-readiness claim. Consult
the [architecture decisions](docs/architecture/adr/README.md) for accepted
direction and explicit implementation gaps.

## Contributing and support

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Use the
[issue tracker](https://github.com/shroominic/OpenGlucose/issues) for
reproducible bugs and feature proposals, but never attach glucose history,
sensor identifiers, credentials, or other private health information.

The project-wide risk classes, Definition of Done, and controls register are in
[the engineering standards](docs/engineering/standards.md).

Security vulnerabilities should follow [SECURITY.md](SECURITY.md). General
support expectations are in [SUPPORT.md](SUPPORT.md). This community project
cannot provide medical, emergency, or sensor-manufacturer support.

## License

OpenGlucose source is available under the [MIT License](LICENSE). Dependencies
and platform components retain their own licenses; see [NOTICE.md](NOTICE.md)
and the [dependency policy](docs/dependencies.md).
