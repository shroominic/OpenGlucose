# Compatibility and deprecation policy

This policy distinguishes the reusable Dart/Flutter package contracts from the
OpenGlucose application. A passing build is not proof of compatibility
with a sensor or operating-system behavior.

## Supported toolchain and platforms

The baseline development toolchain is Flutter 3.41.6, Dart 3.11.4, and Java 17.
The 1.0.0 phone build needs Android SDK platform 37 to compile Health Connect.
Manifests currently declare Dart `^3.11.4` and Flutter `>=3.35.0`; CI validates
the pinned baseline and should add an explicit compatibility lane before
claiming support for a wider range.

The current native project configuration targets:

- Android API 26 and newer; and
- iOS 14 and newer for the app, with iOS 16.1 and newer required for the Live
  Activity widget extension.

From 0.1.8, iOS 16.1 Live Activities show only redacted information. Showing
glucose requires iOS 16.2 or later for scheduled expiry and the user's opt-in.
The Android notification and iOS Live Activity require a recent reading from
the app. A cached value or a repeated background advertisement cannot renew it.

The [Apple Watch Smart Stack presentation](apple-watch.md) requires a paired
iPhone on iOS 18 or newer and Apple Watch on watchOS 11 or newer. It is an
iPhone Live Activity display, not a native Watch app or a direct sensor
transport. Physical paired-device verification remains required before a
release can claim Apple Watch compatibility.

These are build floors, not promises that every device, OS release, Bluetooth
stack, background mode, or sensor firmware has been exercised. Web is a demo
and UI-test surface, not a supported physical-CGM transport.

The next core minor version adds optional `CgmHistorySyncState.retryPending`
and `CgmHealthSnapshot.liveReadingRejected` flags. Both default to false.
The app uses them only during a live session. Stored vendor readings with
no explicit confirmation flag now load as provisional. This keeps them in
history without treating them as current or confirmed for export to a
health store. Explicit values and the on-disk format stay unchanged.

The next BLE minor version adds nullable `BleScanResult.connectable` and
optional `BleLocalConnectionLookup`. Existing adapters can omit both.
Unknown availability remains selectable under the existing identity rules.
Scan hints change no stored session format, platform floor or driver support.

The repository contains an ad-hoc-signed, non-notarized Apple-silicon `arm64`
macOS app with a macOS 11 deployment floor. The bundled `objective_c`
asset targets macOS 13. We recommend macOS 13 or later. Compatibility
with 11 and 12 is unverified. The original bundle identifier
preserves local state on upgrade. Intel Macs are excluded because a locked
native dependency does not produce a verified `x86_64` asset. One physical
setup demonstrated reconnect, history recovery and live updates. Other
hardware and firmware combinations remain unverified. The Darwin BLE plugin
does not expose system bond inspection or removal. On macOS and iOS the
experimental sensor-side unpair operation requires an authenticated link
and a full AiDEX or LinX transmitter name. The ten-character serial must
match both the saved selection and a fresh Device Information read. A
nameless advertisement cannot bypass a pending cleanup for the same
peripheral. Users check local Bluetooth settings separately. See the
[macOS limitations](macos-preview.md).

The optional `BleSensorBondRelease` capability permits a sensor-side request
without claiming local bond management. Existing transports retain their old
behavior. A `CgmBondTransferPlan` includes scope and the optional
`requiresManualCleanup` flag (default false). Changing either invalidates
confirmation. The existing `sensor-accepted` marker survives manual cleanup
deferral, even after archiving the session. No storage migration is required.
If this capability is withdrawn, keep the marker and recovery UI. Never replay
the request or discard archived readings during rollback.

Changes to a platform floor require a user-impact assessment, updated manifests
and docs, affected platform builds, and an entry in the root changelog.

## App language compatibility

From 0.2.0, System uses the first supported language in device order.
Spanish, German and French join English and Simplified Chinese. Regional
variants use the base language. All Chinese variants use Simplified Chinese.
The final fallback is English. Previously saved language choices still work.

The same local preference key accepts three more values, `es`, `de` and
`fr`. Older builds interpret these as System. To use the previous behavior,
select English or Simplified Chinese in Settings. No sensor record, export
format or unit changes. See [ADR 0008](architecture/adr/0008-additional-app-languages.md).

## Package contracts

The public API of a package is the surface exported from its top-level library:

- `package:cgm_core/cgm_core.dart`
- `package:cgm_ble/cgm_ble.dart`
- `package:cgm_aidex/cgm_aidex.dart`
- `package:cgm_cbio/cgm_cbio.dart` (unpublished, offline only)
- `package:cgm_discovery/cgm_discovery.dart` (unpublished, classification only)
- `package:cgm_signal/cgm_signal.dart` (unpublished)
- `package:cgm_ble_flutter/cgm_ble_flutter.dart`

Declarations below `lib/src/`, unexported helpers, test fixtures, and diagnostic
text are not public contracts. Observable wire behavior, serialized formats,
storage keys, time/unit semantics, error types, and capability meanings may be
contracts even when they are not Dart declarations.

Packages use Semantic Versioning independently:

- patch: compatible corrections and implementation changes;
- minor: backward-compatible additions; and
- major: breaking API or behavior changes.

Until packages are independently published, path dependencies make integration
atomic in this repository, but callers and future publishing still require the
same compatibility discipline.

## Deprecation and breaking changes

Prefer additive changes and capability negotiation. A deprecation must include
an annotation when Dart supports it, package changelog entry, replacement and
migration example, and a target removal release. Keep a deprecated public API
for at least one minor release and 90 days after a tagged replacement release,
unless retaining it creates a documented security or safety risk.

A breaking change requires:

1. a linked issue or ADR explaining impact and alternatives;
2. contract tests for old and new behavior when coexistence is possible;
3. coordinated version updates for affected packages;
4. package and root changelog entries plus migration guidance; and
5. explicit maintainer approval.

Security and product-safety fixes may remove unsafe behavior faster. Document
the exception, affected versions, mitigation, owner, and reason normal notice
was unsafe.

## Data and protocol compatibility

Persisted data changes require a versioned migration, forward/backward
expectations, representative fixtures, roll-forward/recovery behavior, and
tests for interrupted or repeated migration. Preserve unknown fields or values
when practical so newer data is not destructively downgraded.

Time values must preserve an unambiguous instant and sufficient precision;
display-zone conversion happens at the UI boundary. Unit conversions must be
explicit and tested at rounding and threshold boundaries.

Sensor compatibility claims require a documented model/firmware/platform
combination, redacted physical-device evidence, expected capability gaps, and a
last-verified release/date. A shared name, service UUID, or demo-driver result
alone is not compatibility evidence. Protocol changes should remain tolerant
of unknown data while failing safely on malformed or unauthenticated input.

### Cloud summaries in 0.2.0

The `cgm_core` 1.1.0 summary service requires a JSON array of two or three
supported metric names from the provider. Existing method signatures and
stored insights remain readable. Arbitrary prose could contain fabricated
measurements or unsafe instructions, so the service rejects it immediately.
See the [compatibility and safety note](architecture/ai-summary-evidence.md#compatibility-and-safety)
for the migration example and review owner. The app uses the selected
dashboard range. Library callers that omit bounds retain 70–180 mg/dL.

Mobile keys from older versions have no trusted destination. Re-enter the
key to bind it to the selected endpoint and authentication scheme. Losing
or modifying provider preferences cannot redirect a stored credential.
The Mac preview continues to use only a temporary key.

### Dashboard data in 0.2.0

The dashboard adds two independent, optional stores. The versioned
`openHealth.design.v1` preference holds presentation choices only. Missing
or invalid fields use their defaults. The journal creates a separate SQLite
file using the existing health repository schema and event codec. Sleep is
a custom event tagged `journal.sleep` with a UTC `journal.end:` timestamp.
Exercise uses the existing duration payload. The start is a UTC instant.
Older builds ignore both stores. Neither store contains migrated sensor
readings. Preserve the app container when reverting and roll forward to
regain access to journal entries.

The separate `openHealth.fasting.v1` preference holds an optional eating
window. Missing or invalid data leaves the feature off. Older builds ignore it.

### Guided experiments

The [Guided experiments](guided-experiments.md) switch defaults to off.
The app stores it in `openHealth.experiments.enabled.v1`. On first use, the native
journal creates the optional `guided_experiments_v1` SQLite table without
changing the database schema version. Its single row holds versioned JSON
for the active plan and saved comparisons. A new journal entry and its
progress update commit together. Unreadable progress blocks further updates.

Only iOS and Android support reminders. Android uses an inexact alarm and
drops a reminder if it arrives 30 minutes or more after the scheduled time.

Before rollback, turn off guidance to cancel the reminder. Keep the journal
and its sidecars intact. Earlier builds ignore the table and switch, and
can show tagged activities as exercise. Return to a compatible build to
resume. Changes to linked entries can invalidate a comparison.

`@shroominic` owns this R2 change. Physical checks of notification
permission, delivery, cancellation, lock-screen privacy and journal backup
exclusion remain open. See [data handling](privacy/data-handling.md#guided-experiments).

### Local health repository

The local health SQLite repository schema two adds nullable source-platform and
external-record identity columns plus a local tombstone table. Schema-one rows
remain byte-for-byte JSON-compatible and are not retroactively assigned an
identity. The forward migration is additive and transaction-backed. A
schema-one binary can read the stored sample JSON after the upgrade, but cannot
preserve the identity columns when it writes new imports; do not continue
imports after a downgrade. Roll forward to a schema-two build before importing
again. A schema-one binary can lower SQLite's `user_version` while leaving the
additive schema-two columns in place. Schema two probes the table shape before
each additive migration, so a later schema-two launch restores the version
marker without duplicate-column failure. That recovery preserves existing rows;
it does not make schema-one writes source-aware.

The schema-two binary rejects an attempt to open a higher, unknown SQLite
schema version. It leaves that higher version marker unchanged rather than
silently relabelling an unrecognized schema as version two.

Existing `HealthRepository` implementations remain valid. Stores that
support deletion reconciliation implement `SourceAwareHealthRepository`.
The chart readers do not use this storage capability.

### Health records on the chart

The deployment floors remain iOS 14 and Android API 26. Health records on
the chart require an iPhone with HealthKit or a supported Android device
with Health Connect. Health Connect requires Android 9 (API 28) or later.
On Android 9 through 13, install or update the Health Connect app where
available. Android 14 and later include it in the system. The app checks
provider availability at runtime. Mindfulness also requires the provider's
mindfulness session feature. These integrations are unavailable on macOS
and web. Galaxy Watch sessions reach the phone through Samsung Health
and Health Connect. The chart does not connect directly to a watch.

The 19 category switches use `openHealth.appleHealthChart.v1.<kind>` or
`openHealth.healthConnectChart.v1.<kind>` boolean preferences, depending on
the provider. Missing choices default to off. Earlier releases ignore
these keys. Records, provider IDs and read positions stay out of app
storage. The switches are independent of glucose export on both platforms.
The iPhone group controls and **Allow all** only change these individual
switches. A new category still defaults to off after an upgrade.

Android glucose export uses a separate Health Connect write permission.
The new `openHealth.healthConnectExport.enabled` and
`openHealth.wearGlucose.enabled` preferences default to false. The
restricted store holds `openHealth.healthConnectExport.progress.v1` and
`openHealth.healthConnectExport.lastSyncedMs` in independent hashed files.
Earlier builds ignore the files. The metadata schema stays unchanged.
Android groups readings by epoch millisecond. Apple Health keeps its
existing microsecond cursor and deferred timestamps.

The optional watch app requires Wear OS 3 (API 30) or later, Google Play
services, a paired Android phone, matching package and signing identity,
and an active short or long text complication. It has no direct sensor
connection. Older Tizen watches cannot run it. A Galaxy Watch hardware
compatibility claim requires a paired-device test.

| Category | Apple Health | Health Connect |
| --- | --- | --- |
| Sleep | Asleep stages on iOS 16 and later, asleep category on earlier versions. Awake and in-bed samples are excluded. | Asleep stages when present. A session with no stages uses the full recorded duration, which may include awake time. |
| Food & calories | Six independently authorized quantities. Food name comes from available food type metadata. | Available fields and optional name from Nutrition. Caffeine uses the same permission with a separate switch. |
| Distance | Walking and running distance | Recorded distance across activities |
| Exercise minutes | Apple Exercise Time | Exercise duration. Workouts use the same permission with a separate switch. |
| Resting calories | Basal energy burned | Health Connect may estimate energy from basal metabolic rate. The chart starts at the first available rate measurement in the window. |
| Heart rate variability | SDNN in milliseconds | RMSSD in milliseconds |

SDNN measures the spread of beat intervals. RMSSD measures the variation
between successive intervals. These values are not interchangeable.
The chart uses kcal for energy, grams for nutrients, mL for water, mg for
caffeine, km for distance, kg for weight and percentages for blood oxygen
and body fat. It shows exercise duration in minutes, heart rate in beats
per minute and breathing rate in breaths per minute.

From 0.2.1, the display groups imported sleep intervals up to 30 minutes
apart. Duration counts the union of the asleep intervals. Breaks remain
excluded, overlapping stages count once and longer gaps split sessions.

The rolling window covers 24 elapsed hours. Completed records can retain
a start before the window. Duration bars are clipped to the displayed
range. Hourly totals and averages follow local clock hours, so the edge
hours can be partial. HealthKit includes only samples fully inside the
query window in hourly statistics. The providers can aggregate overlapping
sources differently. A badge for an hourly value has no duration bar or
guide to a single reading. See
[privacy and data handling](privacy/data-handling.md#health-records-on-the-chart).

### Current sensor files in 0.2.0

CSV, tab-separated TXT and XLSX use the same columns in each format.
The [current sensor export](privacy/data-handling.md#sensor-files) uses
`session_status` with value `active` and `reading_count` in place of the
archive's `archive_reason` and `archived_reading_count`. The count is the
number of readings in the preview. The status identifies the current
session even if its Bluetooth link is temporarily unavailable.
`session_ended_at_utc` is empty. `session_started_at_utc` and
`last_reading_at_utc` are populated when known.

Each row contains `recorded_at_utc`, `glucose_mg_dl`, `glucose_mmol_l`,
`source`, `sensor_minute`, `raw_value`, `qualifier` and `provisional`.
Timestamps use ISO 8601 UTC. Rows without a timestamp follow dated rows.
Missing fields stay empty. The mmol/L column uses mg/dL divided by 18
and rounded to three decimal places.

Archive files and saved history are unchanged. To withdraw current sensor
export, remove its button and leave the history and archive in place.
Copies already saved outside the app remain with the chosen destination.

### Optional activity rows in 0.2.1

The default CSV, TXT and Excel formats are unchanged. If you select
**Include activities in CSV**, the app appends `row_type`, `activity_type`,
`activity_source`, `activity_start_utc`, `activity_end_utc`, `meal_kcal`,
`meal_carbs_g`, `meal_protein_g` and `meal_fat_g`. Use `row_type` to
distinguish `reading` and `activity`. Each activity has its own row.
Missing amounts are empty. Times use UTC. A source can be `journal`,
`apple_health` or `health_connect`. See [data handling](privacy/data-handling.md#sensor-files)
for scope. To read a file with an older parser, leave this option off.
The choice resets on each preview. No stored history changes.

### Apple Health glucose export progress from 0.1.8

The iPhone app reads the existing millisecond export position on upgrade.
After an export completes a group of readings at the same timestamp, it saves
`openHealth.healthExport.progress.v1` as a separate backup-excluded file in
`HistoryBlobs`. Its name uses the same SHA-256 scheme as history files.
The JSON contains the last completed position (`watermarkUs`) and up to
32,768 earlier provisional timestamps (`deferredUs`), all in microseconds
since the Unix epoch. The app keeps the newest timestamps when the list
fills. It retries a confirmed reading at a saved instant on manual sync if
the reading is still visible. Successfully disabling export clears this
list and retains the position. If cleanup stops after the off switch is
saved, the app finishes cleanup before saving a new opt-in.

From 1.0.0, both providers also use the same bounded `deferredUs` list for
missing whole minutes between visible readings as the export position
advances. Where both sensor minutes are known, they must match the elapsed
time. Apple Health uses microseconds and Health Connect uses milliseconds.
Only a confirmed reading at a saved timestamp can fill a gap. The file
format and opt-out behavior stay unchanged. No migration is necessary.
An upgrade cannot reconstruct gaps already passed by an older build.
Earlier builds that support deferred timestamps can retry saved slots but
cannot remember new gaps.

Starting with 1.0.0, iOS sends the original epoch microseconds and mg/dL
value to a write-only HealthKit channel. The channel derives an opaque
`HKMetadataKeySyncIdentifier` from both fields. An identical retry keeps
the same identifier and `HKMetadataKeySyncVersion` of 1. Distinct values
at one instant remain distinct samples. The app does not issue updates
to existing samples. Older writes lack these identifiers and can still
repeat after a failed progress save or a downgrade. See Apple's
[HealthKit data synchronization guidance](https://developer.apple.com/videos/play/wwdc2020/10184/).

The app updates `openHealth.healthExport.watermarkMs` after saving the
precise position and retry list together. The schema-three metadata format
and sensor histories are unchanged. Version 0.1.7 ignores the separate file
and uses the millisecond position. It cannot retry deferred readings or
apply the new filters. Avoid syncing in an older app. A downgrade can
repeat writes if the position lost precision or the second save failed.
On return to 0.2.0, the app uses the later of the two positions. Unreadable
export progress disables export and preserves the file for recovery.

### Restricted sensor history

In 1.0.0 the active AiDEX selection can hold an optional `faultBoundaryV1`
record containing a session start in UTC milliseconds and a sensor minute.
If the start cannot be verified, an explicit null keeps the minimum minute
in force across restarts until the driver can verify the session and recover.
Older selections need no migration. A damaged boundary blocks
recovery. Older readers ignore this field and may drop it on save. Keep
the selection on a compatible forward build after an interrupted connection.
An [erase request](architecture/adr/0013-local-erasure.md) also requires a
compatible forward build until the request completes.

An in-place update from 0.1.7 or 0.1.8 keeps the app identity, restricted directory,
schema-three keys, selection and session-specific history files. Opening a
valid archive requires no rewrite. The app checks each indexed history for
readable records and at least the saved count before completing startup.
The 14-day Trends window controls display only. Older sessions remain in
**Settings → Sensor archive**.

Before upgrading a legacy archive entry that points to a mutable sensor
slot, the app checks all references, copies the original bytes to a
session-specific file and verifies the copy. It switches the index only
after all copies succeed. A retry reuses matching copies. Conflicting
copies, malformed records or missing indexed readings stop recovery
without replacing them with an empty archive. A newly scanned sensor
also protects a nonempty history left without a selection by older apps
before reusing that slot. An activation request on reconnect archives
the saved session before removing the selection.

Restricted health-state schema three changes history-blob filenames from a
reversible base64 storage key to `history-<sha256>.blob`. Schema-zero/one
embedded histories and schema-two filenames migrate automatically. The rename
is atomic within the restricted directory; a launch interrupted before the
metadata rewrite resumes from either old or new names. If both names exist with
different contents, startup preserves both and fails closed for manual recovery
instead of guessing which glucose history is authoritative.

Downgrading to a schema-two app after filename migration is unsupported: the
older app cannot locate schema-three blobs even though their bytes remain on
disk. Roll forward to a schema-three build and preserve the original app
container read-only for recovery; do not manually rename or edit live health
state. See [the recovery runbook](runbooks/data-recovery.md).

### Driver and wear-session identity in 0.2.0

The native foreground scan now includes [beta candidates](supported-sensors.md).
An unfiltered scan uses the local name in the current advertisement. A cached
platform name alone cannot identify a sensor. Existing service-filtered
transport callers keep the previous name fallback. Beta checks do not create
wear sessions, login counters or durable consent. Removing them requires no
data migration.

The public 1.1.0 additions to `cgm_core` and `cgm_aidex` preserve existing
constructors, standalone scans and the AiDEX storage key. The optional
`sessionInfo` field in the existing selection and archive contains timing
and descriptive variant data. Older rows stay readable. AiDEX falls back
to 15 days of wear and a 60-minute warm-up. An unknown wear duration for
another driver does not trigger expiry. The AiDEX software revision still
populates the older `firmware` display field for compatibility.

Device Information observations can include an optional manufacturer,
hardware revision (2A27) and firmware revision (2A26). Software revision
(2A28) remains separate. These are descriptive, restricted fields. Existing
archives without them remain readable and never select a decoder. No storage
key, wear session, permission or transfer marker changes. Withdrawing a
revision-specific decoder requires a forward update to its driver's profile
table. Leave existing readings and transfer markers intact.

New drivers use `openHealth.history.v2.<identity>` and
`openHealth.bondTransfer.v2.<identity>`. Identity is unpadded base64url
of the UTF-8 JSON array `[driverId, storageKey]`. A reusable transmitter
needs a distinct storage key per wear session. Only legacy drivers can
migrate a bare mutable history reference. A development archive under
`openHealth.history.normalized.v1.` must match the exact CBio driver,
storage key and archive ID. This does not enable that driver or import
raw protocol data.

Removing a registration disables reconnection. Keep the original store
and use a forward update for access to unsupported selections. An older
build may ignore new metadata and cannot operate another brand. See the
[driver guide](architecture/sensor-drivers.md) for release evidence.

## Application releases

The OpenGlucose app remains pre-1.0. User-facing behavior can change between
minor development releases, but data loss, silent semantic changes, reduced
platform support, or removed privacy/safety controls are never treated as
casual changes. Record them prominently with migration or recovery guidance.

Only the latest tagged release and `main` receive best-effort fixes. See
[SECURITY.md](../SECURITY.md) for security support and
[ADR 0003](architecture/adr/0003-platform-release-model.md) for release
traceability.
