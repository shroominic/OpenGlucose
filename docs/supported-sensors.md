# Sensor support in OpenGlucose 0.2.0

**AiDEX and LinX share the only enabled Bluetooth driver.** You can connect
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

## Other sensors under development

The following work is separate from the app's enabled drivers. None of
these families can supply live readings or history to the 0.2.0 app.

The source tree includes an [offline GS1 package](../packages/cgm_cbio/README.md)
for synthetic tests. It has no Bluetooth transport, and the app does not
register it. It cannot pair, activate a sensor or produce readings.

| Family | What the research shows | What still needs verification |
| --- | --- | --- |
| [SIBIONICS / CBio GS1](https://github.com/shroominic/OpenGlucose/pull/209) | GS1 and GS3 share an advertised service. The service alone cannot identify either model. Raw records have no verified glucose scale. | Identify the model and firmware, verify values and units against a reference, and demonstrate complete history and recovery after reconnect and restart. |
| [FreeStyle Libre 2](https://github.com/shroominic/OpenGlucose/pull/121) | Receiver and NFC work exists on a development branch. Its setup and recovery tests are incomplete. | Resolve the reported app test failures and verify each supported generation, NFC history, Bluetooth reconnect and receiver handoff on physical devices. |
| [Yuwell Anytime 5P](https://github.com/shroominic/OpenGlucose/pull/106) | A Bluetooth handshake on one unit did not establish a verified glucose decoder. Firmware variants require separate checks. | Verify calibration and decoding against reference readings for each revision, including warm-up, reconnect and the transition from history to live data. |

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
