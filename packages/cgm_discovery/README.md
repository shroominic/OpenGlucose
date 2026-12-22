# cgm_discovery

This unpublished Dart package classifies possible sensor families from a
`BleScanResult` supplied by the app. It can inspect an existing list of
`BleService` objects. It has no Bluetooth transport, storage, credentials or
network access. It cannot pair, send commands, activate a sensor or produce
glucose readings.

## What each check means

| Candidate | Advertisement evidence | Optional GATT layout check |
| --- | --- | --- |
| [SIBIONICS](https://github.com/shroominic/OpenGlucose/pull/209) | The [CBio classifier](../cgm_cbio/README.md) recognizes the FF30 service shared by GS1 and GS3. | FF31 supports notifications or indications. FF32 supports writes with response. |
| [Yuwell Anytime](https://github.com/shroominic/OpenGlucose/pull/106) | The exact case-sensitive name `Anytime` followed by ten ASCII digits. | The CT5 service has a notification or indication characteristic and a write characteristic. Either write mode is accepted. |
| [FreeStyle Libre](https://github.com/shroominic/OpenGlucose/pull/121) | FDE3 appears in the advertised service UUIDs or as a service data key. | None. Discovery alone cannot select a receiver or authorize a connection. |

A layout check inspects characteristic properties only. It rejects missing,
duplicate and mismatched entries, including competing beta services. A match
cannot establish the model, firmware, compatibility or accuracy of a sensor.

After a layout match, `deviceInformation` can supply a read plan for the
standard Device Information service (180A). The app may read a model number
(2A24), manufacturer (2A29) if present and firmware (2A26) for an explicitly
reported Anytime 5P. The plan excludes serial numbers and system identifiers.
It never substitutes the software revision for the firmware revision.

`BetaDeviceInformation.classify` accepts only whole, known labels. Unknown or
ambiguous model information leaves only the service layout available. The app
can show a reported GS1, GS3 or Anytime 5P model. It can distinguish V1140
and V1150 only if the 5P reports that exact firmware label. These are
self-reports, not proof of device identity or suitability for a decoder.
Real devices may omit these attributes entirely. The check makes no private
protocol query, glucose reading, pairing request or notification
subscription. If a device protects these attributes, the operating system
may ask to pair on its own.

## Caller responsibilities

Call `BetaSensorFamily.discover` once for each family. Discard observations
that match multiple classifiers, including any active driver. Use
`canCheck` to decide whether to offer an optional layout check.
`matchesServices` always returns false for Libre.

Every candidate has a separate `beta-check-` driver ID and all capabilities
disabled. The device ID and storage key are private, temporary routing data.
Do not log them, save the candidate as an active sensor, or use its key to
resume a wear session. Keep existing sessions and archives unchanged.

## Verify locally

Run these commands in this package with the repository's pinned Dart SDK.

```sh
dart pub get
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
dart test
```

The tests use synthetic advertisements, service tables and model labels.
