# Sensor support in OpenGlucose 0.2.0

**AiDEX and LinX support glucose readings and history.** You can connect
one sensor at a time. Earlier wear sessions stay in **Settings → Sensor
archive**. Update in place to keep them. If an update fails, keep the
installed app and its data. See the [upgrade guide](release-notes/v0.2.0.md#keep-your-sensor-history).

## Where readings come from

| Platform | What you can use | Evidence and limits |
| --- | --- | --- |
| Android 8 or later | AiDEX/LinX live readings and history over Bluetooth | The Android setup change for already paired sensors still needs [checks on affected phones](release-notes/v0.1.8.md). |
| iPhone and iPad on iOS or iPadOS 14 or later | The same AiDEX/LinX driver | Simulator tests cannot verify pairing, reconnection or background delivery. |
| Apple Silicon Mac with macOS 11 or later | AiDEX/LinX live readings, history and a menu-bar display | [One Mac and one AiDEX on build 30](macos-preview.md#physical-test-coverage) demonstrated reconnect, history recovery and live updates. That test did not cover every revision or this release build. Sensor transfer is unavailable on Mac. |
| Apple Watch | [Smart Stack display](apple-watch.md) from a paired iPhone on iOS 18 or later, with watchOS 11 or later | The iPhone manages the connection. Paired-device verification remains open. |
| Web and sample mode | Simulated readings | These views cannot connect to a physical sensor. |

The platform versions above are minimum build targets. Compatibility can
vary by model, market, hardware and firmware. Seeing a sensor in a scan
does not confirm that it can connect or provide usable readings. The app
does not select a decoder from the language or region of your phone.
After reconnecting, the chart can show saved history while **Now** waits
for a fresh, confirmed reading.

## Find the right sensor

Open **Sensor compatibility** on the search screen or in Settings. Search
by brand or model to see [what the app can do](images/glance-guide.png).
The guide works offline and does not start Bluetooth.

Select **Find my sensor** and wait for the search to finish.
On [phone](images/glance-scan-phone.png) and [Mac](images/glance-scan-mac.png),
the bars update with the latest Bluetooth signal during the search.
More bars mean a stronger signal. A hollow icon means the signal is unknown.
Hover, long-press or use a screen reader for the description.
Sensors that can provide readings appear first. When several
sensors are nearby, compare the last four characters on the card with your
sensor or packaging. Tap **Connect** on the matching card. No typing is
required. Signal strength does not prove identity. When several results
share an ending, a result lacks a recognizable serial or Bluetooth
advertisements conflict, move away from other sensors and search again.
A new search invalidates the previous results.
Automatic reconnects use the saved sensor.

If a search fails or setup stops, open **Connection diagnostics**. Check
the step and follow the guidance. Review the [support summary](images/glance-diagnostics.png)
before using **Copy summary**. Nothing is sent automatically. Keep readings,
serial numbers, screenshots of personal data and Bluetooth addresses private.

## Move a sensor

Open **Settings → Current sensor** on the device that has the connection.

- [**Disconnect**](images/sensor-disconnect-ios.png) stops readings and automatic reconnection here. OpenGlucose
  keeps the Bluetooth pairing and archives the readings on this device.
- [**Move sensor to another device**](images/sensor-move-android.png) is available on supported, connected
  Android sessions. Review which pairings the sensor will remove. Some
  sensors can only release **all** paired devices. Cancel to keep them.
  Wait for OpenGlucose to confirm release. If the result is uncertain,
  follow the recovery message. Do not repeat the move or reset the sensor.
- [**How to move your sensor**](images/sensor-move-mac.png) explains the next steps when the app cannot
  perform a verified release, including on Mac, iPhone and iPad. Follow the
  manufacturer's instructions for the original receiver and sensor model.
  Removing a pairing in Bluetooth settings alone cannot verify sensor release.

After [release confirmation](images/sensor-move-complete.png), open
**Find my sensor** on the destination and check the
matching sensor before connecting. The new connection does not copy your
old device's archive. An Apple Watch uses the paired iPhone's connection.

## Beta discovery

Select **Find my sensor** with the display on. Android can defer an
unfiltered scan when the screen is off. A **Beta** card indicates a
possible match. If several devices match the same family, move away from
other sensors and scan again.

For SIBIONICS or Yuwell Anytime, **Check connection** asks for confirmation
each time. A brief connection can interrupt another receiver. Only check
your own sensor. The app inspects Bluetooth service and characteristic
properties and disconnects. A match does not confirm the model, enable
glucose readings or add a sensor to your history. Cancel leaves the sensor
alone. See the [implementation and tests](../packages/cgm_discovery/README.md).

| Family | What this build can do | Evidence from earlier work |
| --- | --- | --- |
| [SIBIONICS / CBio](https://github.com/shroominic/OpenGlucose/pull/209) | Detect the service shared by GS1 and GS3 and check the expected layout. | Configured GS1 builds received live raw records and history. Establishing the link needs vendor material absent from this build. The raw scale and units remain unverified. |
| [FreeStyle Libre](https://github.com/shroominic/OpenGlucose/pull/121) | Detect a possible family match. The signal cannot establish generation or receiver identity. | A [private Android test](https://github.com/shroominic/OpenGlucose/blob/28480b0/docs/testing/libre2-release-readiness.md#current-sensor-flow-capability-audit) displayed live Libre 2 Gen1 estimates after NFC setup and after restart. The receiver, durable counters and separate calibration decoder are outside this build. |
| [Yuwell Anytime](https://github.com/shroominic/OpenGlucose/pull/106) | Detect the advertised name and check the CT5 service layout. | The [documented Mac trial](https://github.com/shroominic/OpenGlucose/blob/28480b0/docs/testing/yuwell-anytime-5p-protocol.md#first-physical-observation) reached the firmware check. The private V1150 packed value still needs comparison with reference readings on that firmware. |

These features have synthetic test coverage. They need physical verification
on each platform. The app does not use experimental data for glucose charts,
summaries, alerts, exports or live displays.

## Before enabling another driver

The [native registry](../openhealth/lib/src/driver_factory_io.dart) shares
one scan across drivers. It discards ambiguous matches. The
[second driver in tests](../openhealth/test/integration/multi_sensor_platform_test.dart)
is synthetic. A new integration must keep each wear session separate,
preserve existing archives and reject unsupported variants before decoding
or issuing commands. Use the [driver verification matrix](architecture/sensor-drivers.md#evidence-before-enablement)
and [compatibility policy](compatibility.md) to document physical tests,
data recovery and the exact combinations checked.

OpenGlucose is for [wellness and reference](product-safety.md). Do not use
it for diagnosis, dosing, treatment decisions or emergency monitoring.
