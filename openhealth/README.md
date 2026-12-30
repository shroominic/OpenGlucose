# OpenGlucose app

This directory contains the Flutter reference app for the OpenGlucose CGM
packages. The historical directory name is `openhealth`; the product and Dart
package name are OpenGlucose and `openglucose`.

> [!CAUTION]
> This early-stage wellness/reference app is not a medical device. Do not use it
> for diagnosis, dosing, treatment, or emergency decisions.

## Upgrade without losing sensor history

Update the existing installation. **Do not uninstall or clear app data**
if an update fails. Keep the old app, especially on Android builds signed
with a different key such as `v0.0.1+10`. See the
[upgrade and recovery instructions](../docs/release-notes/v1.0.0.md#protect-your-data).

Open **Settings → Sensor archive** to view past sessions. **Trends** includes
eligible readings from previous sensors in the selected period. The 14-day
chart limit does not delete older history.

## Export raw readings

1. Open **Settings → Export raw readings**. This option appears when the
   app has readings from your current sensor. You can stay connected.
2. Check the dates and tap **Share CSV**, **Share Excel** (XLSX) or
   **Share TXT**. On iPhone, choose **Save to Files** to keep a copy.

Tap **File details** to see which fields the file contains before you share it.

The file includes the original readings available when you opened the
preview, including warmup and provisional readings. Chart filters and
display adjustments have no effect. To include readings that arrive later,
open a new preview. If a sync is in progress, wait for it to finish for
the most complete file.

For a previous sensor, open **Settings → Sensor archive**, select a session
and tap **Export data**. Both exports contain private glucose data.
When matching activities are available, select **Include activities in CSV**
to add the activity types, times, sources and available meal amounts. This
uses the Log and the current 24-hour health chart. Older sessions may have
only Log entries. Names and note text stay out. The option resets for each file.
See [which fields are included](../docs/privacy/data-handling.md#sensor-files).

| Settings | File preview |
| --- | --- |
| ![Export raw readings in Settings](../docs/images/current-sensor-export.png) | ![Export preview with synthetic session dates](../docs/images/current-sensor-preview.png) |

See the [wide screen preview](../docs/images/current-sensor-preview-wide.png).

## Choose a language

Open **Settings → Language** and choose **English**, **简体中文**, **Español**,
**Deutsch** or **Français**. To follow your device again, select the first
option. The app uses the first supported language in your device list and
falls back to English. Your choice stays on this device.

The app, Android notifications, iOS Live Activities and Mac menu-bar panel
use the same language. The operating system chooses the language for system
permission prompts and standard Mac menus.

| Español · Registro | Deutsch · Jetzt | Français · Tendances |
| --- | --- | --- |
| ![Spanish log with sample events](../docs/images/glance-es.png) | ![German chart with sample readings](../docs/images/glance-de.png) | ![French trends with sample readings](../docs/images/glance-fr.png) |

## Dashboard

Choose **Explore sample data** to try the dashboard without a sensor.
On Mac and iPad, use the sidebar. When space is limited, the sidebar
shows only icons. Phones keep their tabs at the bottom.

| Mac dashboard | Waiting for the first reading |
| --- | --- |
| ![Now with sidebar and time controls](../docs/images/glance-mac.png) | ![A single progress ring during sync](../docs/images/glance-sync.png) |

| Mac Settings | Reference range |
| --- | --- |
| ![Sensor, preferences, data and app options](../docs/images/glance-settings.png) | ![Units, reference limits and chart style](../docs/images/glance-display.png) |

These Flutter renders use synthetic readings and events. The phone views
below use an iOS layout without the system status bar.

| Now in light mode | Now in dark mode | Design |
| --- | --- | --- |
| ![Light glucose chart with sleep, meal and exercise](../docs/images/glance-light.png) | ![Dark glucose chart with duration tracks](../docs/images/glance-dark.png) | ![Design preferences](../docs/images/glance-design.png) |

| Trends | Log | Add an event |
| --- | --- | --- |
| ![Readings in range and daily profile](../docs/images/glance-trends.png) | ![Sample events and time spans](../docs/images/glance-log.png) | ![Six event types](../docs/images/glance-quick.png) |

| Dots over 24 hours | Candles over 24 hours | Trends with Candles |
| --- | --- | --- |
| ![Separate dots for observed readings](../docs/images/glance-dots.png) | ![First and last readings with high and low wicks](../docs/images/glance-candles.png) | ![Half-hour medians with percentile boxes](../docs/images/glance-trend-candles.png) |

| Events in this period | Glucose around a meal | Status and event colors off |
| --- | --- | --- |
| ![Chart events in time order](../docs/images/glance-events.png) | ![A saved meal with enough confirmed observations](../docs/images/glance-meal.png) | ![A filled square beside the in-range status](../docs/images/glance-mono.png) |

| Add a meal | Copy a meal | Inspect a candle |
| --- | --- | --- |
| ![Meal name, calories, macros and favorite](../docs/images/glance-meal-editor.png) | ![Search favorites and recent meals](../docs/images/glance-meal-copy.png) | ![Cursor on a candle with its closing reading](../docs/images/glance-selection.png) |

| Rises to answer | Choose what happened | Eating window and fasting |
| --- | --- | --- |
| ![Question marks on two rises and a shaded eating window](../docs/images/glance-peak.png) | ![Adjustable time with six event types](../docs/images/glance-peak-event.png) | ![Time since the last food, goal and eating window](../docs/images/glance-fasting.png) |

- Tap or drag across **Now** to inspect a reading. **Back to latest** clears
  the selection. Gaps remain blank. The current value disappears during
  connection faults, after sensor expiry, and when more than ten minutes
  old. A hollow dot indicates a muted or provisional endpoint.
- Choose a time range below the chart. A longer range appears
  only when it would show more readings. If the row is full, select **…** for more ranges.
  The last button shows your selection. Tap it again to change the range.
  Now and Trends remember their periods separately while you switch tabs.
  Changing sensors resets both. Changing the default window resets Now.
- The chart and Trends start with a **70–120 mg/dL** reference range
  (3.9–6.7 mmol/L). Updates keep your saved limits. Tap the range on
  **Trends** to edit it, or open **Settings → Glucose & display**.
  **Use default** resets only the limits. Tap **Save settings** to apply them.
- Choose **Line**, **Dots** or **Candles** and tap **Save settings**. On
  Now and in the archive, each dot is an observed reading. The chart skips
  overlapping dots. Each candle groups readings over a time interval that
  adjusts to the chart width and sample rate. Its body spans the first and
  last readings. Hollow means a rise, solid means a fall, and a dash means
  little or no visible change or just one reading. Wicks extend to the
  lowest and highest readings. Candles that include provisional readings
  appear in gray. The cursor selects visible dots or candle
  centers. Each candle shows its closing reading and that reading’s time.
- Choose **Meal** to save a time alone or add a name, calories, carbohydrates,
  protein and fat. Star an entry for quick access. **Copy previous meal**
  shows favorites and recent manual meals with a name or nutrition.
  Edit the draft and save it at the selected time. The original stays intact.
- Select **Add event** or **+** and check the date and time before choosing
  an activity. For exercise or sleep, choose a duration or set the start and
  end yourself. A duration shortcut keeps the end time fixed. Vertical bands
  and matching bars show the part of each activity in the chart window.
- Tap **?** above a rise on **Now** to log what happened. This is optional.
  The chart shows up to three questions for the last day. Tap another
  ring to see its entries or add one. If there is more than one
  peak, use the arrows to move between them. The peak chart always uses a
  line. It widens to keep the event time in view, and you can pinch to zoom.
- A rise can stay in range. The chart checks confirmed readings for a
  sustained climb and also marks excursions over your limit. A question
  can appear while the rise is still in progress.
  Missing or conflicting readings can interrupt detection. Backfill can
  change the result. A first-day note flags possible variation. It never
  changes the readings.
- The time starts 30 minutes before the peak. Use **−** and **+**, or drag the
  marker on the chart, to change it in five-minute steps up to the peak. Then
  choose **Meal**, **I didn’t eat** or **Exercise**. **More** shows the
  other labels and keeps your time. **Coffee** and **I didn’t eat** save
  at once, with **Undo**. Other types open for review first. For exercise and sleep, the
  time sets the end. Timing alone cannot establish a cause or confirm a fast.
- Open **Settings → Fasting** to set an eating window. With a current
  reading, the chart shades the window. **Now** shows the estimated time
  since your last food or the time left in the last hour of the window.
  Tap the timer to see the last recorded or possible meal. An unanswered
  rise counts as food until you answer its **?**. The timer hides during
  history downloads, when current data is missing or when glucose is
  below your range.
  [How this works](../docs/architecture/fasting-evidence.md).
- Tap a chart icon or duration bar for details. When events share a
  marker, tap it to choose between them. The list button on the right then
  also shows all events in this period, newest first.
- Open **Log** to edit an entry or confirm deletion. From eight entries, you
  can filter them by type. The filter changes only the list. Open a saved meal to compare the average
  over the preceding 30 minutes with the highest reading over the next two
  hours. The app uses confirmed readings from the current sensor and withholds
  results if coverage is insufficient. [How this works](../docs/architecture/meal-response-evidence.md).
- Use **Trends** for 24 hours, 7 days or 14 days. The range percentage counts
  eligible readings, so periods with more readings carry more weight. Gaps
  contribute no readings. The profile groups readings into half hours. In
  the multi-day view, each day contributes one median per half hour. Open
  **Details** for coverage, metrics and the weekly recap. Before a summary
  is available, the bars show how many readings and days count and the
  time from the first reading to the last. You can open Trends before
  pairing and during warmup. [See an example](../docs/images/glance-coverage.png).
- In **Trends**, the line or dots show half-hour medians. With **Candles**,
  the center marks the median. Boxes show the middle 50% and whiskers the
  middle 90% of readings for 24 hours or of daily medians for 7 or 14 days.
- In **Settings → Design**, choose System (default), Light or Dark. Change
  the text size, initial chart window, range shading, status colors, event
  visibility and event colors. Icons and times remain available with colors
  off. With status colors off, a filled square marks an in-range reading.
  An outline marks a reading outside the limits. The text shows which side.
  **Reset design** preserves glucose units, target limits and records.
  The sample dashboard keeps changes to the unit, reference range and chart
  style in memory with the sample readings. Appearance changes persist.

### Show health records on the chart

These Flutter renders use simulated providers and synthetic records.

| Separate read and export controls | Chart periods | Read-only detail |
| --- | --- | --- |
| ![Apple Health options](../docs/images/glance-apple-health.png) | ![Sleep and workout intervals](../docs/images/glance-apple-periods.png) | ![Apple Health sleep detail](../docs/images/glance-apple-detail.png) |

| Health Connect | Nutrition on Android | Nutrition on iPhone |
| --- | --- | --- |
| ![Health Connect options](../docs/images/glance-android-health.png) | ![Health Connect meal detail](../docs/images/glance-android-nutrition.png) | ![Apple Health meal detail](../docs/images/glance-apple-nutrition.png) |

1. Open **Settings → Apple Health** on iPhone or **Settings → Health
   Connect** on Android. Under **Show on chart**, turn on the categories
   you want. All 19 start off. On iPhone, tap **Allow all**, check a group,
   or expand it to select individual items. Choose what to share when your
   phone asks. Glucose export stays separate.
2. Open **Now**. Tap an icon or duration bar to see the source, time and
   available values. Tap a group to choose a record. To see records outside
   the visible chart window, return to the integration settings and tap
   **View records**. This action appears when data is available.
3. Use **Refresh chart** to check for changes. The app checks the last
   24 hours when you enable a category, open or return to the app and
   every five minutes while active.

| Setting | Available records |
| --- | --- |
| Sleep and Workouts | Periods on the chart. Workouts appear as exercise. |
| Food & calories | Food name when available, calories eaten, carbohydrates, protein, fat, sugar and fiber |
| Water & caffeine | Water and caffeine amounts |
| Movement & energy | Active calories, resting calories, steps, distance, exercise minutes and flights climbed |
| Body & mindfulness | Heart rate, resting heart rate, heart rate variability, breathing rate, blood oxygen, weight, body fat and mindfulness sessions |

**Food & calories** shows only the nutrients the source recorded and shared.
On iPhone you can grant access to each of the six nutrients. On Android,
food and caffeine share the Nutrition permission. Workouts and exercise
minutes share the Exercise permission. Each chart switch still works
independently.

Movement and energy show hourly totals. Heart rate and breathing rate show
hourly averages. Their icons have no dotted guide because a whole period
cannot be assigned to one glucose reading. The first and last hours can
be partial. Sleep, workouts and mindfulness show duration bars. Sleep
stages up to 30 minutes apart share one bar. Tap the session to see the
timeline, total time asleep and gaps. Overlapping stages count once.
Breaks do not add to sleep time.

If a record is missing, check the time window and **Settings → Design →
Show events on chart**. Check the source app and its permissions. HealthKit
can return an empty result when there are no records or access is off.
On Android, **Open Health Connect** opens settings or helps you install or
update the provider on a supported device.

Hiding events changes only the display. To stop reads and remove a category,
turn it off in the integration settings. Edit or delete source records and
manage system access in Health or Health Connect. These records stay in
memory and out of **Log**. The app clears them when it leaves the foreground
or opens the sample dashboard. On either phone, open **Now → Activities**
to see start and end times for sleep, workouts and mindfulness. The button
appears when events are visible and at least one session is available.
Glucose export has a separate switch and requires **Sync now**.

See [platform differences](../docs/compatibility.md#health-records-on-the-chart)
and [privacy and data handling](../docs/privacy/data-handling.md#health-records-on-the-chart)
for limits on availability, data access and retention.

### Samsung Health and Galaxy Watch

The setup guide, **Activities** list, Android glucose export and watch
companion are in the development build. Build 39 supports chart reads.

1. In **Samsung Health → Settings → Health Connect** on the Android phone,
   allow Samsung Health to write **Sleep** and **Exercise**.
2. In **OpenGlucose → Settings → Health Connect**, turn on **Sleep** and
   **Workouts**. Allow read access. Open **Now → Activities**.

If a watch session is missing, pull down in Samsung Health to sync the
watch. Then tap **Refresh chart** in OpenGlucose. Other apps can also
contribute records through Health Connect. See the
[Samsung sync instructions](https://developer.samsung.com/health/health-connect-faq.html).

| Setup | Now | Activities |
| --- | --- | --- |
| ![Samsung Health setup](../docs/images/samsung-health-setup.png) | ![Activities on Now](../docs/images/health-activities-now.png) | ![Sleep and exercise times](../docs/images/health-activities-list.png) |

These screenshots use synthetic sessions.

To share glucose in the other direction, enable **Export to Health Connect**
and allow glucose writes. Tap **Sync now** to send confirmed readings.
Allow Samsung Health to read blood glucose in Health Connect if you want
it to receive those records. Access and display depend on Samsung Health.

#### Optional Wear OS complication

Install matching OpenGlucose builds on the Android phone and a paired
Wear OS 3 or later watch. Add OpenGlucose to a short or long text slot
on the watch face. Turn on **Glucose on Wear OS** in the phone's
**Settings → Health Connect**. This works independently of health records.

While running, the phone can send the current display value, unit, trend
and times to all nearby paired watches with an active slot. Google Play
services may relay messages through Google servers. A face can keep a
reading visible for up to ten minutes from the reading time, even while
locked or disconnected. Remove the complication to hide it immediately.
Physical Galaxy Watch and Samsung Health verification is still pending.

### Optional cloud AI

Open **Settings → AI & models → Custom cloud provider** in the main app.
On iPhone and Android, re-enter a key from an older version to bind it
to your provider. The Mac preview keeps your API key in memory until you
remove it, disable cloud AI or quit. Closing the window keeps the app running.
Use an OpenAI-compatible chat completions endpoint. **Test connection**
asks before saving the provider and sending a fixed prompt with no health
data. Before each **Generate summary** request, check the destination,
model and range. The provider selects statistics. The app computes their values.
See [what the provider receives](../docs/privacy/data-handling.md#ai).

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

### Replay local CSV files privately

For chart review, select OpenGlucose sensor CSV files outside the checkout.
Set `OPENGLUCOSE_REPLAY_CSV` in your local shell to their absolute paths,
one per line. Run the following from the repository root after bootstrap.
Never put paths or data in build arguments, CI, screenshots or commits.

```sh
(cd openhealth && flutter test --no-pub test/export_replay_test.dart)
bash openhealth/tool/replay_macos.sh
unset OPENGLUCOSE_REPLAY_CSV
```

The Mac tool uses an isolated sandbox and an in-memory journal. Each file
opens separately. Times shift together so the chart ends at the replay
clock. The tool skips warmup, untimed and diagnostic rows. Activity rows
are ignored. There are no generated meals or sleep entries. Only the
explicit local replay receives these files. Public examples and CI use
nonpersonal fixtures for repeatable checks.

Set `OPENGLUCOSE_REPLAY_AUDIT=1` for the local test to print aggregate
counts for each file. The [rise comparison](../docs/architecture/fasting-evidence.md#local-replay)
helps find possible misses and extra questions. It cannot tell whether a
person ate. Keep the output private.

### Find and reconnect a sensor

The 1.0.0 preview supports one active glucose session with AiDEX/LinX. It
also detects possible SIBIONICS, Anytime and FreeStyle Libre sensors.
The [beta check](../docs/supported-sensors.md#beta-discovery) can inspect
SIBIONICS and Anytime services after confirmation. On Android phones with
NFC, **Check Libre sensor** can identify some Libre models. These checks
do not provide glucose readings.
The [driver guide](../docs/architecture/sensor-drivers.md)
explains how other integrations can use the same screens and archive.
No additional hardware or regional variants are claimed as tested.

A search takes up to six seconds. Keep the screen on and the sensor nearby. If you need to
retry, start a new search. The previous search cannot add late results.

After a temporary link failure, the app waits 3, 6, 12 and 24 seconds
between retries. On a phone, use **Try again** after the last attempt.
Click the Mac menu-bar item for a [compact panel](../docs/images/glance-menu.png).
Choose **Open app**
to show the full window. Apple Health is unavailable on Mac.
The Mac app continues checking for a saved sensor every five minutes.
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
When exporting readings, keep the app open until the system share sheet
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

### Verify an iPhone build before installation

Run `make verify-ios-device` from the repository root immediately before
each manual install. It checks the existing
`openhealth/build/ios/iphoneos/Runner.app`. For a different build, use
`make verify-ios-device IOS_APP="/path/to/Runner.app"` with the exact
bundle you will install. This command only inspects the package. It does
not sign, install or launch the app.

An arm64 simulator framework can pass an architecture check and still
block startup on a phone. Flutter uses a shared `build/native_assets/ios`
directory. A simulator build can leave a framework there that cannot
open Application Support on a device.

If verification fails, stop before installing. Wait for any other builds
in that checkout to finish. Preserve any needed build artifacts, then
run `flutter clean` and `flutter pub get --enforce-lockfile` in
`openhealth`. Rebuild for a physical device and verify the new app.
Keep the app and its data on the phone. Use separate build directories
or checkouts for concurrent device and simulator work.

## Architecture and support

- [Workspace architecture](../docs/architecture/README.md)
- [Compatibility policy](../docs/compatibility.md)
- [Dependency policy](../docs/dependencies.md)
- [Support](../SUPPORT.md)
- [Security reporting](../SECURITY.md)

The application is not a substitute for the sensor manufacturer's supported
software, medical advice, or emergency services.
