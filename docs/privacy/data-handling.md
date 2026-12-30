# Privacy and data handling

OpenGlucose is local-first, not data-free. This document separates required
policy from the checked-in implementation status and outstanding verification.
Platform store disclosures and applicable legal obligations require an assigned
privacy owner before public distribution.

## Classification and flows

| Class                  | Examples                                                                              | Required handling                                                                                                                    |
| ---------------------- | ------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| Restricted health data | glucose values/times, calibrations, health events, derived metrics, imported source application/device identifiers, AI inputs/outputs | Local by design; no automatic upload; native backup, logging, export, and deletion controls require the verification described below |
| Sensitive device data  | sensor serial/device ID, BLE advertisements, diagnostics, firmware                    | Minimize, keep on device, redact from filenames/logs/lock screen                                                                     |
| Secret                 | API keys, signing keys, store credentials                                             | Platform secret store, session memory for Mac API keys, or ephemeral release environment. Keep secrets out of code, preferences and logs. |
| Operational            | app version, non-sensitive error class, check result                                  | May be retained only when documented and stripped of health/device identifiers                                                       |

Native persistence is implemented to keep sensor identity and glucose history
in versioned, dedicated application-support files. Dart writes use serialized,
transactional snapshots with interrupted-commit recovery. On first launch they
migrate restricted legacy preference keys and remove them only after the new
file is durable. Schema-three history blobs use deterministic SHA-256 filenames
instead of reversible base64 storage keys. Startup atomically renames
schema-two blobs, resumes mixed pre/post-rename states, and preserves both
copies while failing closed if an unexpected conflict prevents safe migration.
The same check applies to sensor data in preferences, embedded histories and
the restricted directory. Legacy archive entries that share the active slot
receive separate copies in that directory before the index changes. Startup
validates archived readings locally. Recovery messages omit paths, readings
and identifiers. The Trends display window does not limit data retention.

Version 0.2.0 can retain the observed model, protocol family, variant,
market, revision and security generation with the session start, warm-up,
expected wear duration and sampling interval. The restricted selection and
archive store these descriptions for display and history recovery. A saved
description cannot authorize a live profile. The app never derives the
sensor market from the phone language. The compound key for a new driver
is sensitive even when encoded. The on-disk filename remains a digest.
Activation permission and the resume buffer stay out of the saved selection.
The active selection may retain a session start and minute to reject
delayed readings after a sensor fault. Keep that record in restricted
storage only. It is excluded from discovery, archived descriptions,
diagnostics, sharing and the AI summary.

The optional package scan uses the camera only while its window is open. The
app analyzes frames in memory and does not save, log or send images or codes.
On Android and iOS the system photo picker can supply one image for local
decoding without access to the whole library. The selected provider may
retrieve a cloud photo. OpenGlucose neither uploads nor retains the photo.
A scanned or typed serial selects one sensor from a new search and is then
discarded. Manual entry masks the serial by default. If you reveal it,
the app masks it again when it loses focus. The Android NFC model check
runs only after the user starts it. No tag identifier or response leaves the
Android layer. Dart receives a fixed result such as "Libre 2 Gen1".

The foreground sensor search receives unfiltered Bluetooth
advertisements for up to six seconds. It ignores unrelated devices. The app
keeps beta candidate routing IDs in memory and displays only the possible
family and a signal icon. Consent applies to one check. The check inspects
service and characteristic properties. Supported checks can read optional
model, manufacturer and firmware fields before disconnecting. An unavailable
optional field leaves the service match intact. The app does not copy candidate data to the archive, health
stores, menu bar, notifications, exports, AI summaries or a server.

The live search masks a recognized serial except for the last four characters.
The user can reveal it on the card. It is masked again when the app leaves
the foreground. During discovery the app compares results with prior
disconnected sessions, system pairings on Android or devices connected to
the sensor service on Apple platforms. System hints stay in memory for the
current scan. Normal storage of the selected sensor identity still applies. The offline
compatibility guide does not send searches anywhere. **Connection diagnostics**
previews the app version, platform, setup phase and status. Only **Copy
summary** puts these fields on the system clipboard, which other apps may
be able to read. The summary excludes raw errors, logs, identifiers and readings.

Only the GitHub Android APK checks for updates. After onboarding it can
request the public latest release from `api.github.com` on opening the app,
at most once a day. **Settings → Check for updates** allows manual checks
and turning off daily checks. Tapping **Update** can download the selected
APK from `github.com` and `release-assets.githubusercontent.com`. HTTPS
requests reveal the network address and use the fixed user agent
`OpenGlucose`. The app sends no installed version, credentials, readings,
identifiers or diagnostics. Preferences store the last check time, automatic
check setting and skipped version. The temporary APK is removed after
verification and staging or failure. A later attempt clears partial files
left in the private cache after process termination.

iOS-native background sensor state and the redacted Live Activity payload use
a separate excluded directory/file instead of
`UserDefaults`. The upgrade purges an old raw Live Activity payload before
loading native state; it migrates the target transactionally, and purges the
target even on failure so a recoverable rescan is preferred to backup exposure.
Android configuration disables backup/device transfer and excludes app domains;
final device verification remains release evidence. On iOS, the implementation
requests `NSURLIsExcludedFromBackupKey`, reads the attribute back, and fails the
restricted-store startup if it is not confirmed. Local tests exercise the
storage behavior. Physical app-container inspection on `Shroominic` confirmed
the current restricted directory and files were backup-excluded in build 17 on
2026-08-14; a full backup/restore rehearsal remains separate evidence. These are
implementation and device-check claims, not proof of store enforcement.

Starting with 0.1.8, a cold launch on iOS waits for protected data before
reading Flutter preferences or migrating native state. The app verifies
backup exclusion on the shared OpenGlucose directory and repairs its
protection to allow access after first unlock. This repair does not change
child files. The separate SQLite directory, database and sidecars retain
complete protection. The simulator cannot verify iOS Data Protection.
The startup error screen offers a retry and omits native error details.

The dedicated file is JSON and is not encrypted by OpenGlucose itself. It
relies on the application sandbox and operating-system at-rest protections;
their device-state behavior and threat-model sufficiency remain verification
work. Backup exclusion is not encryption.

The local health SQLite store can retain platform-owned import identities,
source application/package, source name/device, recording method, revision, and
deletion tombstones for deterministic reconciliation. These are restricted
health metadata. They are not included in the current archive export, default
timeline, analytics or production logs. The foreground chart readers do
not supply these identifiers to the repository.

Display-only preferences may remain in platform preferences. In an actual web
build, `PreferencesHealthStateStore` delegates to `shared_preferences`, whose
web implementation uses origin-scoped browser `localStorage`; browser clearing,
profiles, extensions, origin access, and browser sync/backup behavior are
outside the mobile controls. Unit/widget tests instead use mocked in-memory
preferences. The web build is a demo/test surface and must not be represented
as a private or supported health-data retention surface.

Lock-screen implementations default to redacted glucose on Android and iOS.
On iOS launch, previous Live Activities end even if sensitive display was
enabled. Background advertisements cannot supply glucose or renew a reading.
On iOS 16.1, Live Activities stay redacted because this version cannot schedule
expiry. From iOS 16.2, the app sets a stale date ten minutes after the reading.
Android stores only the notification language for a service restart. The
service requires a new, timestamped payload before it can show glucose again.
The current-sensor settings provide an explicit opt-in for showing
glucose, trend, and update time in the Android live notification or iOS Live
Activity, with a warning that anyone who can view the lock screen may see the
health data. Disabling the setting rebuilds or removes the existing surface
before a redacted update is published. Final device verification remains
outstanding.

The macOS app shows the current sensor value and its unit in the unlocked
desktop menu bar, including while the main window is closed. The native status
item receives display text, reading and expiry times, optional direction
and change, and up to 61 normalized chart positions from the last hour.
These are sensitive even without raw glucose values. AppKit uses them
only in memory. The change has its own expiry. The reading and trace
clear on expiry or session loss and hide when the Mac is locked or the
user session is inactive. Screen sharing can expose the panel.

## Manual journal

The native app stores manual event types, times, durations, notes, moods
and optional meal names, nutrition and favorites in
`OpenGlucose/HealthDatabase/openhealth_journal.db`
under Application Support. Each entry has a random ID. The chart and Log use
these records locally across sensor changes. The journal is separate from the
optional AI database. Entries do not go to AI providers, Apple Health,
Health Connect, notifications or platform preferences. A separate
[CSV option](#sensor-files) can include activity times and meal amounts.
Copying a meal fills a draft with the name and nutrition. Saving creates
a separate event with its own time and ID. Search and copy use only
manual journal entries.

Now calculates completed peaks from the selected session in memory.
The peak view uses the same event visibility setting and temporary health
records as the main chart. The app saves only entries the user confirms in the journal.
It stores no peak identifier, inferred cause or link to an imported record.
Removing the peak view needs no migration. Existing entries remain editable
in Log.

The optional eating window stores an on/off choice, an opening time and a
length in platform preferences. The time since food uses the journal, the
selected sensor and enabled nutrition records, even while chart
events are hidden. It stays in memory. See the
[fasting evidence contract](../architecture/fasting-evidence.md).

The journal uses the existing SQLite repository. Before opening it on iOS,
the native storage gate must confirm protection and backup exclusion. If open
or read fails, Log offers a retry. There is no fallback to unprotected storage.
The Android backup policy still applies. Physical backup and restore checks
for this new file and sidecars remain open, including macOS backup behavior.
The app supplies no additional database encryption. Sample and demo events,
including web events, stay in memory and disappear when that session ends.

Entries remain until individually deleted in Log or the app data is removed.
Sensor disconnect, cache clearing, event visibility and design reset leave
them in place. Confirmed deletion removes a row, with no promise of secure
erasure from filesystem copies. There is no automatic journal retention limit.

## Guided experiments

The [opt-in feature](../guided-experiments.md) keeps only the visibility
switch in platform preferences. The local journal holds the plan type,
references to manual meals and activities, the reminder choice and the UTC
start of an activity in progress. These are restricted health data.
The app calculates comparisons and sleep summaries in memory from the
current session and manual entries.
It does not use imported records or send results to AI, exports or a server.
Sample and web trials stay in memory and cannot schedule reminders.

For an optional walk or meditation reminder, the operating system receives
a time 20 minutes after the second meal starts and a fixed message in the
selected language. The timing can reveal a routine. The message contains
no meal, activity, reading or identifier.

Turning off guidance cancels the reminder and hides progress. The journal
retains progress until **Stop experiment** or **Remove comparison** clears
the selected links. Delete saved meals, activities and notes separately in
**Log**. Deleting an entry can leave an unusable link until you remove it.

## Retention and deletion

Local history, archives, journal data, experiments, saved summaries, integration
progress and preferences have no automatic expiry. They remain until removed.
Disconnecting can archive a session. The chart window never controls deletion.
The owner must approve retention and verify the reset on disposable devices
before distribution.

**Clear cache** removes the selected sensor's saved history. It leaves the
journal, health integration switches and export progress in place.
**Settings → Privacy & data → Delete local data** requires acknowledgement
and a separate confirmation. It covers app stores, the native background
target, temporary shares, settings, local credentials and reminders. Android
uses a system reset. On Apple platforms, quit fully and reopen to complete
the [pending erase](../architecture/adr/0013-local-erasure.md). Copies
already written to Apple Health or Health Connect must be managed in the
provider and any apps that received them. Remove the watch complication
and disable watch sharing to stop the display.
See the [recovery runbook](../runbooks/data-recovery.md).

Device evidence for complete erasure remains open. Previously shared files,
provider requests, system backups and watch caches lie outside this operation.

## Health records on the chart

The iPhone app reads from Apple Health through HealthKit. The Android app
reads from Health Connect. These optional records appear on **Now** and in
**View records**. **Now → Activities** lists sleep, exercise and mindfulness
periods from the same in-memory records. On Android, Samsung Health can
contribute records through Health Connect alongside other authorized apps.
All [19 chart categories](../../openhealth/README.md#show-health-records-on-the-chart)
start off. Each has a separate switch. On iPhone you can also select a
group or tap **Allow all**. One read-only request covers only the newly
selected categories. Expand a group to change individual choices.
Glucose export has a separate permission. Refreshing never opens a
permission prompt.

If the system does not answer a permission request within 90 seconds,
the app leaves the requested categories off. A late reply cannot enable
them. Check system permissions and retry. Opening the sample dashboard
also cancels a pending opt-in.

### What the phone permits

- On iPhone, **Food & calories** requests six quantities together. You can
  choose which to share. Other switches request one type each. HealthKit
  can return an empty result for missing records or denied access. The app
  cannot infer read permission from completion of the system prompt.
- Android uses 17 Health Connect read permissions. **Food & calories** and
  **Caffeine** share Nutrition. **Workouts** and **Exercise minutes** share
  Exercise. The system can grant access to a whole record type. OpenGlucose
  uses only the fields for enabled switches. It checks permission again
  before each read. Chart access excludes glucose writes, routes, extended
  history and background access.

### What the chart receives

The native readers pass category and times to Flutter, plus a metric and
value for quantities. Food records may include a name. The readers remove
or replace control and formatting characters, trim the name and limit it
to 80 UTF-16 code units. Names may still reveal personal information.
Record IDs, device identifiers, source app names, routes and free-text
notes do not cross the chart channel. The chart identifies the provider.
Neither reader requests glucose from the provider.

| Data | Treatment in the chart |
| --- | --- |
| Sleep, workouts, mindfulness | Sleep stages up to 30 minutes apart share a bar. Duration counts each asleep minute once and excludes breaks. Matching start and end times for workouts or mindfulness sessions appear once per category. |
| Food, water, caffeine | Available calories, carbohydrates, protein, fat, sugar and fiber appear with food. Water and caffeine have separate controls. |
| Active and resting calories, steps, distance, exercise minutes, flights climbed | Hourly totals |
| Heart rate, breathing rate | Hourly averages |
| Resting heart rate, heart rate variability, blood oxygen, weight, body fat | Individual measurements |

Quantities with the same category, times and optional food name appear
together. The app preserves repeated values in the group. It does not add
them together. Manual entries stay separate. See
[provider differences](../compatibility.md#health-records-on-the-chart)
for sleep stages, estimates and units.

### Refresh, retention and removal

OpenGlucose checks the last 24 hours when you enable a category, open or
resume the app, tap **Refresh chart** or pull to refresh the dashboard.
It also checks every five minutes while active. Each refresh replaces one
category in memory. Empty results, errors, a 30-second read timeout or
more than 4,096 returned rows clear that category. Edits and deletions at
the source appear on the next successful refresh.

Only the switch choices persist in app preferences. The chart does not
write these records to the journal, Trends, AI requests, notifications or
Live Activities. Including activities in a CSV is optional. OpenGlucose makes no network requests
to read or display them. On Android, **Open Health Connect** may open the
provider's Play Store listing for installation or an update. The link
contains no health records. Each provider manages its own storage and
sharing.

The app clears these records when it leaves the foreground or opens the
sample dashboard. Sample and demo sessions do not request personal
records. Turning off a category stops new requests, removes its records
and discards late responses. **Show events on chart** in Design changes
visibility only. Manage system permissions and original records in Health
or Health Connect. If the app cannot save a switch change, revoke system
access before reopening OpenGlucose.

## Sharing and export

### Glucose export

Apple Health and Health Connect each have a separate opt-in and write
permission for glucose. The app checks write access again after the
permission sheet closes and on each manual sync, even if no samples are
pending. A sync cannot request new permission. Only
**Sync now** sends eligible glucose values and timestamps. The app uses the
original sensor values in mg/dL and skips simulated, provisional, raw,
calibration, invalid and future-dated readings. Apple Health's privacy,
retention, backup and deletion behavior applies to iPhone exports.

On iPhone, each new HealthKit sample carries a sync version and an opaque
identifier derived from its timestamp and original value. These fields
let HealthKit recognize an identical retry if the app closes before it
can save progress. Treat the identifier as sensitive. It contains no
sensor identity, and the writer requests no glucose read access.

Android requests only glucose **write** access for this action. It sends
up to 500 readings per batch, with time, local offset, original mg/dL and
interstitial sample type. It chooses the last confirmed sample per epoch
millisecond and derives an opaque retry ID from that millisecond. A retry
uses the same ID and version. Health Connect stores the records and can
share them with apps you authorize, such as Samsung Health. A successful
write confirms delivery to Health Connect only. Revoke access and manage
prior copies in Health Connect and each receiving app.

On each phone the backup-excluded restricted store holds the last-sync time and
the latest timestamp for which all eligible samples were written. It remembers
up to 32,768 of the newest unresolved timestamps. These include provisional
readings and missing minutes between visible readings when newer readings
are exported.
Export progress contains no glucose values or sensor identifiers.
On a later **Sync now**, only an actual confirmed reading visible at a saved
time can be exported. Completed timestamps leave the retry list. Older gaps
outside the observed interval, timestamps dropped at the limit and corrections
to samples already exported can be missed.

Turning off export or receiving a write denial clears the retry list after a
successful save. The app keeps the last-sync time and export position to
limit duplicate writes. If saving the off switch succeeds but cleanup is
interrupted, the app must remove the old retry list before it can save a
new opt-in. Manage system access and previously exported samples in Health.
An interrupted write from an older iPhone version can still repeat because
those samples have no sync identifier. The app cannot match or change them.

### Wear OS display

**Glucose on Wear OS** is a separate Android opt-in. It defaults to off.
Only the choice persists on the phone. While the phone app runs, it can
send the current displayed glucose, unit, trend, reading time and expiry
to all nearby paired watches with an active OpenGlucose complication.
This includes any adjustment selected for display. No history, sensor
identifier, journal or imported activity accompanies the reading.
[Google Play services](https://developer.android.com/training/wearables/data/overview)
manages transport and may relay messages through Google servers.

The watch app stores active slot numbers and keeps readings in memory.
It declines new readings while locked. A face can still show a cached
reading while locked or disconnected. Each reading expires at its original
deadline, at most ten minutes after measurement. Turning off sharing stops
updates and requests a clear. Delivery of a clear requires a connection.
Remove the complication to hide it. If the phone cannot save the change,
retry before restarting the app. A saved opt-in can resume after restart.

### Sensor files

**Settings → Export raw readings** opens a preview for your current sensor.
For an earlier session, use **Sensor archive → Export data**. The preview
shows the dates, how many readings the file contains, how many come from
warmup (if any) and which identifiers are excluded. Expand **File details**
to review the fields. Tap **Share CSV**, **Share TXT** (tab-delimited) or
**Share Excel** (XLSX) to open the platform share sheet. A CSV with Apple
Health activities opens Files instead.

Every format contains glucose values/times, units, record source,
sensor-relative minute, available raw values and qualifiers, provisional
state and session timing. Only an archived session has an archive reason
and an end time. XLSX files use numeric measurement cells.

The app copies the current sensor's retained history in memory when you
open the preview. This includes warmup and provisional readings before
any chart filtering or display adjustments. A sync can add or correct
readings after the preview opens. Start a new export to include those changes.
If the session ends or reconnects before sharing, review a new preview.
Export sends no sensor commands. It excludes Bluetooth packets, diagnostic
logs and readings from other sessions.

**Include activities in CSV** starts off for each file. It appears when the
preview has matching activities. Only that CSV can include Log entries and
available activities from the foreground health chart. Each category is
limited to its last successful 24-hour query, even for sessions that
started earlier. This action does not read more data from the provider. The app
checks the approved selection again before sharing. A changed selection
requires a new preview. Excel and TXT always omit activities.

If matching Apple Health records are available, the option reads **Include
Apple Health and Log activities in my CSV**. Select it and tap **Save CSV
to Files** to save a personal copy. Choose **On My iPhone** or **On My iPad**
for local storage. Files can also show iCloud Drive and other providers.
If you choose one, that provider can store and sync your copy. OpenGlucose
does not select a destination, upload the file or keep the destination path.
It never sends a CSV with Apple Health rows to the general share sheet,
even if Files is unavailable. Leave the option off to share readings alone.

The file includes the activity type, source, UTC times and available meal
calories, carbohydrate, protein and fat amounts. Activity types can include
meals, exercise, sleep, coffee, mood, notes, walking, squats, mindfulness,
water and caffeine. Names, free text, vital signs, inferred meals and source
identifiers stay out. Activities are limited to the overlap of session
dates and dated readings. Partial meals omit nutrient totals. Ambiguous
nutrient values stay blank. Imported sleep uses separate asleep intervals
so gaps remain visible. An entry in both Log and a health provider can
appear twice with different sources. See the [CSV fields](../compatibility.md#optional-activity-rows-in-021).

Stable session IDs, storage keys, serials, device IDs, display names, model,
firmware, and driver IDs are omitted. The filename is neutral. On Android
each share receives a new random filename suffix. Native exports
use one scoped temporary directory, delete their source file when the share
sheet or Files picker finishes, and remove stale OpenGlucose/share-plugin cache
copies at the next launch. The app-owned iOS export bridge accepts only readable
regular files in immediate `openglucose-export-*` children of the app cache;
resolved paths cannot escape that scope. It configures popover presentation
only on iPad; iPhone uses the standard activity-sheet presentation. Startup
also removes the exact legacy
`openhealth_<sensor-id>_<timestamp>.csv` regular-file shape that older builds
wrote into the platform cache; near-matches, other extensions, directories,
and unrelated cache entries are left untouched. Cleanup is best effort because
platform share targets and operating systems may retain copies under their own
terms. Export never starts automatically; the destination is user-controlled
and its privacy and retention terms apply.

These files are user-readable data exports, not recovery/restore backups.
Recovery exports remain planned: they must be encrypted, versioned, integrity
checked, and restored only after an explicit preview.

## Logs, analytics, and incidents

Policy requires production logs to omit health values, sensor identity, BLE
payloads, notes, prompts/responses, API keys, and signing credentials. Release
startup makes its first BLE-plugin call a fail-closed request for
`flutter_blue_plus` log level `none`, before storage initialization or any BLE
operation. This suppresses the plugin's Dart and native runtime BLE logs; debug
and profile builds retain local diagnostics. Other console and in-app
diagnostic paths still require a complete production/device audit; do not treat
them as redacted or safe to share. No hosted crash/analytics
processor is approved by this baseline. Any such collection remains off until
its fields, processor, retention, consent, and deletion path receive privacy
review. Follow
`docs/runbooks/privacy-security-incident.md` for suspected disclosure.

## AI

Cloud AI is off by default. iPhone and Android use platform secure storage
for the API key. The ad-hoc Mac app has no Keychain access group. It warns
before accepting a session key and keeps it in memory only. The provider
URL, model and authentication scheme can persist in preferences. On Mac,
**Remove key**, turning off cloud AI or quitting the app clears the
session key. Closing the window leaves the app running. Cloud AI starts
off on the next launch.

On iPhone and Android the app stores a key with its resolved destination
and authentication scheme in secure storage. A key saved by an older
version must be entered again. The app does not infer its destination
from display preferences. **Remove key** also clears the old credential.

**Save provider** makes no request. **Test connection** asks you to
confirm saving the provider and sending the key, model and a fixed
request for an “OK” reply. It sends no health data and stores no insight.
**Generate summary** requires separate confirmation of the destination,
model and reference limits before each send. The app checks
for sufficient glucose coverage and sends the key in an authentication
header to the selected HTTPS provider. It rejects redirects, credentials
in URLs, query parameters and fragments.

The prompt covers 24 hours. It contains the reading count, unit, mean,
minimum, maximum, standard deviation and percentages below, within and
above the selected dashboard range. The provider receives both reference
limits in mg/dL. New profiles use 70–120 mg/dL. Event counts for meals,
exercise and notes and any carbohydrate total come from the separate AI
database. The request excludes individual
readings, note text, Log entries and records from Apple Health or Health
Connect.

The provider can choose two or three statistics from a fixed set. The app
rejects other output, including prose and provider-supplied values. It saves
the locally computed summary, limits, model and time window in the separate
AI database. See the [summary contract](../architecture/ai-summary-evidence.md).
Removing a key does not delete prior insights, revoke the provider
credential or withdraw
data already sent. Provider retention terms apply. Before public distribution,
the prompt, model and policy still require representative medical and dosing
adversarial evaluation and an accountable privacy and safety owner.
