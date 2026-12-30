# Changelog

Notable repository-level changes are recorded here. Package-specific public API
changes must also be recorded in the package's own `CHANGELOG.md`.

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html) for package
contracts. The pre-1.0 application may still change rapidly; compatibility
expectations are defined in [docs/compatibility.md](docs/compatibility.md).

## [Unreleased]

### 1.0.0 preview

- Require a verified sensor clock and current sample after reconnect or a
  reported fault. Keep earlier readings on the chart while waiting. Hide
  fasting, activity prompts and the rise inspector during verification.
- Show sustained rises within the default 70–120 mg/dL reference range.
  Preserve saved limits, mixed chart cadence, candle ranges and gaps.
  Add gap summaries to Trends and improve screen-reader controls.
- Group Apple Health choices, protect the app switcher, offer personal
  Files exports for Apple Health activities and retry writes consistently.
- Add confirmed local deletion and separate cloud connection checks from
  optional summaries. Reject refusals and ambiguous provider results.
- Improve Android package scanning and NFC handoff. Update the phone's
  compile SDK, Health Connect, coroutines, Guava and the app's Dart crypto
  dependency. Keep the minimum OS versions unchanged.
- Check iOS binary platforms before installation and upload. See the
  [candidate notes](docs/release-notes/v1.0.0.md) and [pending device
  checks](docs/runbooks/app-store-review-1.0.0.md#device-evidence-for-build-48).

## [0.2.2] - Build 41

### Added

- The GitHub Android APK offers newer stable releases in the app. Use
  **Settings → Check for updates** to check now or turn off daily checks.
  Android asks you to confirm installation.
- Sensor setup can show a full advertised serial and highlight a known
  sensor. Enter a serial or choose a photo of the package code on your phone
  to find one exact match.
- Set the date and time before logging an activity. Exercise and sleep
  have duration shortcuts. Tap a grouped sleep session to see time asleep
  and gaps on one timeline.

### Fixed

- The chart and fasting estimate now include sustained in-range climbs,
  repeated rises and climbs still in progress. Tap a question mark to
  review a possible meal. **I didn’t eat** removes that estimate.
- Rise questions are easier to see and tap. Choose **Meal**, **I didn’t
  eat** or **Exercise** directly, or open **More** for other labels. A
  brief rebound during the same rise keeps your answer.

## [0.2.1] - Build 40

### Added

- Turn on [Guided experiments](docs/guided-experiments.md) to compare two
  meals across different days. Choose from five plans in **Trends**, follow
  the next step in **Now** and review the two curves together. **Morning
  review** shows repeated dips during sleep you logged. Both are off by default.
- **Now → Activities** shows the start and end times of sleep, workouts
  and mindfulness sessions from Apple Health or Health Connect.
- Android adds Samsung Health setup through Health Connect, manual
  glucose export with separate permission and an optional Wear OS
  complication for the current reading. Each option starts off.
- **Include activities in CSV** adds time-matched journal entries and available
  health activities to a current or archived sensor file. It starts off.
- The first day of a sensor has a short reminder that readings can vary.

### Changed

- Sustained rises within the reference range can restart the optional fasting
  estimate. The chart shows at most three questions. Answering is optional.
- Nearby sleep stages appear as one session. Breaks do not add to sleep time.
- We recommend macOS 13 or later on Apple silicon. macOS 11 and 12 remain
  unverified.

### Fixed

- A second sustained rise can restart the fasting estimate even when the
  readings stay above the upper limit between peaks.
- Provisional backfill no longer hides confirmed rises at the same time.
- Routine connection progress no longer inserts a diagnostics button.
- Preserve a Bluetooth service match when optional device details are
  unavailable. Recheck the selected sensor after a package scan.
- Reuse the cleaned chart trace while inspecting an unchanged history.

## [0.2.0] - Build 39

### Added

- Tap the question mark on a glucose rise to log what happened. The time
  starts 30 minutes before the peak and can be adjusted.
- Set an eating window to see it on the chart, with the time since your last
  food and an estimated fat-burning level. Off by default.
- Show controls on Now and in Log only when they are useful. Edit the
  reference range in Trends or Settings.

- Choose **Remove spikes** or **Smooth** under **Settings → Glucose & display →
  Signal cleanup**. Cleanup is off by default and changes only the drawn line or
  dots. Selected readings, statistics and exports keep the original values, and
  low values are never changed.
- Add an independent MIT-licensed calibration engine for raw sensor signals. It
  uses the user's own meter checks. No sensor uses it yet.

- Scan the QR or Data Matrix code on a sensor package to find the exact
  matching AiDEX or LinX sensor nearby. Nothing connects until you confirm.
  Camera images stay in memory on the device. Manual selection still works
  without a camera.
- Check a FreeStyle Libre sensor model with NFC on Android. The check reads
  the model only and does not start or change the sensor.
- Show the model and firmware label that a SIBIONICS or Yuwell Anytime sensor
  reports during a beta connection check.

- Separate **Disconnect** from **Unpair sensor**. Show which pairings will
  be removed. Keep readings in the local archive and explain how the next
  device syncs from the sensor. Apple support is experimental and requires
  a separate check of the old device's Bluetooth settings.
- Read separate device firmware, hardware and software fields when available.
  Add exact, manufacturer-specific decoder selection for drivers with
  reviewed revision tables. Existing AiDEX/LinX sessions retain their shared
  decoder. This change adds no new sensor compatibility claims.

- Export the current sensor's original readings as CSV, TXT or XLSX from
  **Settings → Export raw readings**. You can keep using
  the sensor while you save the file.
- See nearby sensors with signal bars that update during a search.
  Sensors with glucose support appear above beta devices.
- Search the offline sensor guide before pairing. When several sensors
  are nearby, select the matching serial ending without typing. Review
  connection progress and copy a short, redacted support summary.
- Log a meal name, calories, carbohydrates, protein and fat. Star a favorite
  or copy a previous manual meal into an editable entry.
- Show reading age, change and a one-hour trace in the Mac menu panel
  when fresh data is available. Keep Appearance in **Settings → Design**.
- Snap the chart cursor to visible dots and candle centers. Selecting
  a candle shows its closing reading and the actual time of that reading.
- Select Spanish, German or French in **Settings → Language**. The app,
  Android notifications, iOS Live Activities and Mac menu-bar panel follow
  the choice. System uses the first supported device language.
- Reject conflicting warmup and reading fields on the lock screen.
- The local repository can reconcile repeated activity, sleep and heart-rate
  records by source. Existing rows stay intact. The chart still keeps Apple
  Health and Health Connect records in memory only.

- Register Bluetooth sensor drivers through one scanner. The app routes each
  connection and its saved history by driver. AiDEX/LinX supplies glucose.
  New drivers can specify a sensor profile, lifetime, warm-up and cadence.
- Document [sensor support](docs/supported-sensors.md). Add an offline
  GS1 package for testing synthetic frames without connecting to a device.
- Show possible SIBIONICS, Yuwell Anytime and FreeStyle Libre sensors.
  Offer a read-only Bluetooth service check for the first two families
  after confirmation. Keep experimental data out of glucose sessions.
- Show progress toward the readings, days and elapsed time required for
  each Trends window. Trends opens before pairing and during warmup.
- Include the 0.1.8 fixes for reconnects, live readings, export and iOS startup.
- Use a sidebar on Mac and iPad. Keep the chart window selected when
  the sidebar collapses to icons.
- Keep separate Now and Trends periods across tab changes. Announce a stale
  or unavailable connection to screen readers. Use filled and outlined
  status marks when range colors are off.
- List the events in the visible chart period and filter Log by type.
  Open a logged meal to review confirmed readings before and after it.
  Sparse or conflicting windows do not produce a comparison.
- Click the Mac menu-bar item to see a compact reading panel. Open the
  full window from the panel. Settings hides unsupported Mac integrations.
- Use optional cloud AI on Mac without Keychain access. Confirm the use of
  a session-only key and review the provider before sending a summary.
- The default chart range is 70–120 mg/dL. Upgrades keep saved ranges.
  Select the range in Trends or open Settings → Glucose & display to edit it.
- Preview **Line**, **Dots** and **Candles** in Display settings. Dots stay
  separate on dense charts. Candles show the first, last, lowest and highest
  readings in each interval. Trends uses the same style for its daily profile.
- **Now** shows the latest eligible glucose reading, direction, age and a
  chart you can inspect. Selecting a gap shows the time and a dash.
- **Trends** shows the percentage of eligible readings in range and a
  half-hour profile for 24 hours, 7 days or 14 days when enough readings
  are available. **Details** includes coverage and access to a weekly recap.
- **Settings → Design** controls system, light or dark appearance, text size,
  the initial chart window, range shading and status and event colors.
- **Log** lets you add, edit and delete meals, coffee, exercise, sleep, moods
  and notes on this device. Activity icons sit below the glucose trace.
  Sleep and exercise have editable start and end times. Vertical bands
  and duration bars mark those intervals. Sample entries are temporary.
- **Now** can show records from Apple Health on iPhone or Health Connect
  on Android. Choose from 19 categories, including sleep, workouts, food,
  calories, steps and heart rate. Each starts off. Tap **View records** in
  the integration settings to inspect the last 24 hours. The app refreshes
  the records in memory while active. Health Connect access is read-only.
- **Food & calories** shows available food names, calories, carbohydrates,
  protein, fat, sugar and fiber. Activity totals and heart and breathing
  rate averages appear by hour without a line to a single glucose reading.

### Changed

- Confirm every optional cloud summary. The provider sees the configured
  limits and aggregates and can only select statistics calculated locally.
  Re-enter older mobile keys to bind them to the provider and authentication
  scheme. See [privacy and data handling](docs/privacy/data-handling.md#ai).
- Format staged Dart files in the correct package. Verify automatic internal
  TestFlight group membership when checking the intended audience.
- Show available time ranges in one row below the Now chart. On narrow
  screens, the last button opens the remaining ranges and shows your choice.
- Updated the archive package to 4.5.2 for ZIP compatibility fixes in
  spreadsheet exports.

### Fixed

- Wait for iOS to open the share sheet when exporting readings from an
  active or archived sensor. A second tap keeps the first export open.
- Keep export errors beside the retry button. Use the copy icon to get a
  support code without showing technical details over the chart.
- Declare approximate location alongside fine location on Android.
  The app makes no additional location request.
- Show one progress indicator during sensor sync and keep the chart
  period selector visible at the default Mac window size.
- Keep saved sensor histories on upgrade, sensor replacement and reconnect
  when a device requests activation. Check earlier archives before reuse.
  Stop and show recovery guidance if saved copies conflict or are incomplete.
- Include eligible readings from earlier sensors in the selected Trends
  window, including when the new sensor is warming up.

## [0.1.8] - 2026-12-14

### Fixed

- A Bluetooth search now ends after six seconds even if the radio never
  signals completion. Results stay visible while the scanner shuts down.
- Reconnect attempts back off after a lost link. Mobile users can retry
  after four attempts. An open Mac app checks for the saved sensor every
  five minutes after those attempts, including with the window closed.
- Closing a session releases its Bluetooth connection. Foreground checks
  pause when a mobile app is hidden. Existing background sessions stay open.
- AiDEX skips a redundant read on an already bonded Android device and
  releases pending pairing listeners if the connection or write fails.
- The dashboard and live displays wait for a fresh reading after reconnect.
  Restored history stays available in charts.
- Restarting Android notifications and receiving repeated iOS background
  advertisements no longer refresh saved values. The iOS 16.1 Live Activity
  stays redacted because scheduled expiry requires iOS 16.2 or later.
- Apple Health export skips unconfirmed, raw, calibration and future samples.
  Confirmed replacements can be retried without resending later readings.
- iOS startup waits for protected data. A failed launch can be retried
  without exposing private paths. Archive sharing now checks the active
  presenter and recovers from interrupted share sheets.

### Changed

- Updated the Android Kotlin plugin to 2.4.21 and the pinned GitHub artifact
  actions to upload 7.0.2 and download 8.0.2.

## [0.1.7] - 2026-12-14

### Added

- OpenGlucose for Apple Silicon now uses the project logo in Finder and the
  Dock. It keeps the saved sensor and local history when upgrading from
  OpenGlucose Preview. Build and open the app with
  `make run-macos` and explore sample data directly from the welcome screen.
- The Mac menu-bar item displays a fresh sensor reading and reopens the app
  window. `make package-macos` creates a drag-to-Applications DMG
  and a checksum for the image.

### Fixed

- AiDEX sensors that send a zero high byte in a glucose sample can now
  populate the live display and History after warmup. A delayed history
  page keeps the live reading for the same minute.
- On macOS, the app can find the saved sensor again after a restart or
  time out of range. It retries the connection and fills gaps in History
  from records the sensor still has, even if a live reading arrives first.
- When an AiDEX sensor reports an empty history after warmup, automatic
  catch-up waits for the next poll. A new reading can still arrive immediately.
- While waiting for a first reading, the dashboard shows the connection state
  and explains an empty history. On macOS the Xcode test app has a distinct
  name and can only start under XCTest.

## [0.1.6] - 2026-08-31

### Added

- OpenGlucose now supports English and Simplified Chinese across the app,
  Android live notifications, and iOS Live Activities. The app follows the
  device language by default and includes a manual language selector.

### Fixed

- Archived sensor export now opens the native iOS share sheet from the routed
  sensor-detail screen. The app shows preparation and sharing progress,
  prevents concurrent export attempts, removes partial files after failures,
  and reports identifier-free stage codes when export cannot complete.
- Device-language resolution now honors the configured locale priority. An
  English-first device no longer selects Chinese because Chinese is listed as
  a secondary language.

## [0.1.5] - 2026-08-31

### Fixed

- Archived sensor exports now open a native iOS share sheet reliably on
  iOS 26. The iPhone path no longer uses popover presentation configuration;
  iPad keeps its required anchored popover behavior.

### Changed

- The repository now includes a protected, tag-bound TestFlight delivery
  workflow. A release owner selects each upload, external-review, and tester
  notification phase explicitly; publishing a GitHub Release does not start
  TestFlight delivery.
- Android build tooling is aligned with Gradle 9.7 (#65). This maintenance
  update does not change Android app behavior.

## [0.1.4] - 2026-08-22

### Added

- The iPhone Live Activity now has an Apple Watch Smart Stack presentation for
  iOS 18 and watchOS 11. It shows privacy-gated glucose, trend, reading age,
  stale state, and warmup. The iPhone remains the only device with sensor
  Bluetooth ownership.
- Add a source-bound, ad-hoc-signed Apple-silicon macOS reviewer preview with a
  read-only CI/package lane and explicit in-app hardware limitations. macOS is
  not part of the stable release and remains unsupported until physical AiDEX,
  Intel-native-assets, privacy, signing, and notarization gates close.

### Changed

- The connected dashboard and live glucose surfaces now use the OpenGlucose
  brand instead of exposing the connected sensor name. Sensor identity remains
  available in Settings.

## [0.1.3] - 2026-08-16

### Changed

- Android GitHub releases now build, verify, and attach the APK while hidden,
  then publish one stable Latest release only after the download is complete.
- Android sensor transfer is now an explicit, confirmed action. Normal
  Disconnect preserves the pairing; Move sensor releases the current
  sensor-side pairing, waits for the link to close, and then removes the old
  phone's local bond.

### Fixed

- Android AiDEX setup now stops scanning before connection, performs discovery,
  bonding, protected notification setup, and vendor authentication in the
  required order, and avoids unnecessary reconnects for healthy bonds. A
  service-discovery or notification disconnect can use one bounded fresh-link
  recovery; a second failure stops automatic retries. Recovery cannot repeat
  sensor activation or silently remove a pairing.

## [0.1.2] - 2026-08-15

### Changed

- During the sensor's initial 60-minute warmup, the dashboard now hides
  History, Patterns, and Weekly recap. Warmup readings remain retained for a
  complete disclosed archive export but are excluded from displayed history,
  wellness analytics, and Apple Health export.

### Fixed

- Android sensor setup now stops active Bluetooth scanning before every
  connection attempt, refreshes already-paired GATT sessions before discovery,
  and avoids an unused Service Changed subscription that could interrupt setup
  on stricter Android Bluetooth stacks.
- Android live notifications and iOS Live Activities can again show ongoing
  post-warmup glucose updates after the user explicitly opts in from current
  sensor settings; the default remains redacted and disabling fails closed.
- iOS Live Activities now start during sensor warmup and continue showing the
  private countdown until the first post-warmup reading is available.
- Sensor discovery now presents a safe Bluetooth-off state with enable and
  retry guidance instead of exposing native exception types or an unrelated
  no-sensors message.

## [0.1.1] - 2026-08-14

### Fixed

- Android setup now establishes the OS BLE bond before subscribing to
  protected sensor notifications, allowing the system pairing prompt to appear
  on phones that do not auto-pair from a notification request. Permission,
  Bluetooth, pairing, timeout, and possible other-phone contention failures now
  show identifier-free recovery guidance and pause automatic retry when user
  action is required.

## [0.1.0] - 2026-08-13

### Added

- Reproducible engineering baseline documentation, ownership, contribution,
  security, support, architecture-decision, compatibility, and dependency
  policies.
- MIT license for OpenGlucose-owned source.
- Dedicated native restricted-health-state storage with migration tests for
  legacy sensor selection and glucose-history preferences.
- Repository-wide command, hook, CI, dependency-reporting, and secret-scanning
  configuration.
- Isolated demo mode with staged sensor scenarios, first-run onboarding, sensor
  lifecycle guidance, and contextual in-app messaging.
- Strict health-event/sample models, local journal and insight persistence,
  explainable glucose metrics, and weekly recap views.
- Explicit, write-only Apple Health glucose export with protected progress
  state, plus optional BYO-key AI insights over disclosed 24-hour aggregates.
- Durable session-keyed archive snapshots with CSV, TXT, and XLSX export
  through a one-file, previewed share flow.
- A clearly labeled sample dashboard for first-time users without retained
  glucose history.

### Changed

- External TestFlight builds no longer self-declare an unreviewed export-
  compliance exemption. The Account Holder must explicitly classify the build,
  and the release owner must record that determination before external beta
  approval and tester notification.
- Restricted glucose-history blobs now use deterministic SHA-256 filenames
  that do not embed reversible sensor storage keys. Schema-two filenames are
  migrated crash-safely at startup, interrupted migrations resume, and
  conflicting copies fail closed without discarding either history.
- Dart-owned sensor selection and glucose history move from ordinary platform
  preferences into an application-support file; those legacy values are removed
  only after the replacement is durable. iOS native lock-screen payloads are
  purged before migration, and background targets are purged on migration
  failure, preferring a recoverable rescan over backup exposure.
- Android backup and device-transfer configuration excludes application data.
  iOS code requests and checks the backup-exclusion resource attribute for the
  restricted file; physical-platform verification remains outstanding.
- Lock-screen surfaces redact glucose values by default; final native-platform
  verification remains a release prerequisite.
- Android release builds now require explicit release-signing environment
  variables instead of falling back to debug signing.
- TestFlight automation now requires an explicit source commit and release
  approval inputs, and uses temporary credential material.
- Settings now use a full-screen information architecture, active sensor
  lifecycle detail is kept out of the primary dashboard, and archived-session
  recap views anchor to their actual reading windows.
- Sensor restore, activation, expiry, archive persistence, and history
  deduplication fail closed around incomplete or stale sessions.
- The Android beta release lane builds from the immutable release-event commit
  SHA, revalidates its tag before and after upload, requires a dedicated signing
  identity, verifies the APK identity and version, creates build provenance,
  and attaches only the verified bytes.

### Security

- Startup removes identifier-bearing legacy
  `openhealth_<sensor-id>_<timestamp>.csv` cache exports using an exact filename
  and regular-file check, while preserving unrelated cache entries.
- Release startup sets `flutter_blue_plus` Dart/native logging to `none` before
  storage initialization or any BLE operation and fails closed if the plugin
  cannot confirm the setting.

### Known limitations

- Complete all-data/recovery export, delete-all, and configurable retention
  flows are not implemented; this beta exports one archived sensor session at
  a time, and the Apple Health integration remains a separate opt-in write-only
  path.
- The web demo stores `shared_preferences` data in origin-scoped browser
  `localStorage`; it is not a supported private health-data store.
- Automated physical-device end-to-end coverage is deferred and must not be
  inferred from demo integration or platform build checks.

## [0.0.1+10] - 2026-06-05

### Added

- Initial tagged development snapshot of the OpenGlucose Flutter app and CGM
  package workspace.

The historical Git tag is named `v0.0.1+10`, while the tagged
`openhealth/pubspec.yaml` declares `version: 0.0.1+9`. The tag is retained as
published history; do not infer an app artifact build number of 10 from the tag.

[Unreleased]: https://github.com/shroominic/OpenGlucose/compare/v0.2.2...HEAD
[0.2.2]: https://github.com/shroominic/OpenGlucose/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/shroominic/OpenGlucose/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/shroominic/OpenGlucose/compare/v0.1.8...v0.2.0
[0.1.8]: https://github.com/shroominic/OpenGlucose/compare/v0.1.7...v0.1.8
[0.1.7]: https://github.com/shroominic/OpenGlucose/compare/v0.1.6...v0.1.7
[0.1.6]: https://github.com/shroominic/OpenGlucose/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/shroominic/OpenGlucose/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/shroominic/OpenGlucose/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/shroominic/OpenGlucose/releases/tag/v0.1.3
[0.1.2]: https://github.com/shroominic/OpenGlucose/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/shroominic/OpenGlucose/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/shroominic/OpenGlucose/compare/v0.0.1%2B10...v0.1.0
[0.0.1+10]: https://github.com/shroominic/OpenGlucose/tree/v0.0.1%2B10
