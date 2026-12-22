# Add a sensor driver in 0.2.x

The native app has one BLE scanner and one active session. AiDEX/LinX
provides live glucose in 0.2.0. The second session driver in the
[integration tests](../../openhealth/test/integration/multi_sensor_platform_test.dart)
is synthetic. Registering a package does not establish device support.

## Beta discovery

The native registry also runs the pure [candidate classifiers](../../packages/cgm_discovery/README.md)
during the same foreground scan. Yuwell can omit its service UUID, so this
scan accepts unfiltered advertisements. The adapter passes the advertised
name without a cached name fallback. The registry reapplies service filters.
AiDEX can use CGM service data or a full transmitter name with a manufacturer
frame when the list is absent. Conflicting matches invalidate the device in
this scan. A new scan invalidates older candidates.

Candidate IDs cannot register a live driver or restore a session. The
controller requires an idle app and explicit approval for each check.
The registry verifies an unambiguous current match again after approval
and scanner shutdown. The user must rescan after a minute. It serializes
connection, discovery and disconnect, and blocks retries on a peripheral
with outstanding cleanup. It never calls the glucose session controller
to switch, pair, activate, subscribe, write, archive or export.

To remove a family, remove it from the beta registration in the native
factory. A separate live registration still needs the evidence below.

## What to change

1. Add a pure Dart package under `packages/`. Implement `CgmDriver` and
   `CgmSession` from `cgm_core`. Inject the existing `BleTransport` from
   `cgm_ble`. Keep packet handling, authentication, clock conversion and
   vendor commands in the package. Exercise its standalone scan with the
   same pure discovery function used by the registry.
2. Add the path dependency, include the package in the workspace checks,
   resolve the app lockfile and update the license inventory. Record the
   support matrix and the package changelog.
3. Add a registration in
   [driver_factory_io.dart](../../openhealth/lib/src/driver_factory_io.dart)
   when the release evidence is ready. A typical BLE driver can use the
   existing scan page, dashboard, journal, Trends and sensor archive.

```dart
// Illustrative entry in the native registrations list.
// Construct exampleDriver with the same transport as the registry.
CgmDriverRegistration(
  driver: exampleDriver,
  scanServiceUuids: ExampleDiscovery.services,
  discover: exampleDriver.discovery.mapScanResult,
  // Defaults to manual reconnect, no activation and driver-managed history.
  policy: const SensorDriverPolicy(),
)
```

Use `prepareDiscovery` for bounded, read-only setup. If it fails or takes
over one second, the driver is excluded from this scan. Request an unfiltered
scan only when required by the protocol. The classifier must check its own
advertisement evidence. Return null for insufficient evidence or a foreign
packet. Ambiguous matches are discarded. Never display a scan packet as a
confirmed glucose reading.

## Identify the sensor and the wear session

- Keep `driverId` unique and stable. `deviceId` addresses the current
  connection. `storageKey` identifies a wear session across address changes.
  Give each new wear session on a reusable transmitter a new key. If the
  driver cannot prove continuity, stop before it reports ready or merges
  reset counters. Never use a phone locale or a mutable display name.
- Match a fresh `CgmSensorVariant` against reviewed
  `CgmSensorProfile<T>` entries with `matchCgmSensorProfile`. Require the
  protocol family, observation source and model or variant code. Specify
  every region, hardware, firmware, software or security constraint that
  affects decoding. Revisions are opaque. No match, multiple matches,
  missing required data or a restored description must leave commands and
  decoding disabled. An omitted field is unconstrained, so omit it only
  after review. The driver still owns authentication and setup.
- Preserve `driverId`, `storageKey` and the current `deviceId` on every
  snapshot. Report `ready` only for a verified session. Populate the
  warm-up explicitly, including zero when applicable. Use null for an
  unknown lifetime or sampling interval. Retain the same session info on
  terminal snapshots. Do not put serials, addresses, raw packets or secrets
  into a variant. Keep discovery metadata minimal and safe for restricted
  storage.

## Select a revision-specific implementation

The shared scan identifies one protocol family. Read the revision on the
same connection the driver will use. Feed a fresh observation to
`CgmFirmwareRouter<T>` with the family, manufacturer, model or variant code
and exact firmware revision. A software-only rule applies only when the
device has no distinct firmware field. A present but unreadable field must
stop selection. Treat revisions as opaque, including case and leading zeros.
The table may require both revisions, a specific region, hardware revision
or security generation. Multiple matches fail regardless of order.

Use the returned implementation on that link only. Repeat selection after
any GATT replacement and keep the same driver and wear keys on reconnect.
A failed match must stop setup before subscriptions, vendor commands,
activation and new readings. Do not try each decoder until a value looks
plausible. The [shared router tests](../../packages/cgm_core/test/firmware_router_test.dart)
cover identical model labels across vendors. The [app integration test](../../openhealth/test/integration/multi_sensor_platform_test.dart)
changes a synthetic revision on restart and checks history continuity.

For AiDEX/LinX the app still uses the established shared decoder. The
repository contains synthetic revision fixtures, without evidence for a
second production decoder or an exhaustive list of supported model numbers.
When that evidence exists, pass a reviewed
`CgmFirmwareRouter<AidexReadingDecoder>` to `AidexSensorDriver` at native
registration. The table then covers the whole driver. Include all previously
supported models and test upgrade and rollback before enabling it.
The [session tests](../../packages/cgm_aidex/test/aidex_session_test.dart)
exercise this path with two decoders and simulated Device Information.

## Readings, commands and integrations

Provide sensor timestamps and normalized mg/dL values. Leave `sensorMinute`
null unless it means elapsed minutes since insertion. Never put packet
sequence numbers there. Keep provisional, raw and calibration data distinct.
The controller retains confirmed timestamped samples from live-only drivers.
Historical data cannot establish freshness on reconnect.

Declare the actual capabilities at setup. A history-capable driver normally
receives a null start offset and owns its cursor. Only a driver implementing
the legacy minute-indexed resume contract may opt into
`HistoryResume.sensorMinute`. Automatic reconnect is opt-in. An automatic
attempt never grants activation. Honor the in-memory activation flag even
when a previous attempt was interrupted.

New background decoders, NFC setup, custom pairing, private credentials and
simultaneous live sessions require separate work. Native background services
remain specific to AiDEX. Apple Health export currently uses one progress
cursor. Review overlapping sessions and isolate progress before enabling
export from additional sources.

## Evidence before enablement

| Area | Required evidence |
| --- | --- |
| Device compatibility | Vendor, model, observed market and revisions, security generation, phone OS and platform. Mark untested combinations explicitly. |
| Protocol | Synthetic known, unknown, ambiguous and malformed fixtures. Verify units, timestamps, status, warm-up and expiry independently. |
| Routing | One scan, another driver with identical IDs, address rotation, wrong-session events and capability changes. |
| Recovery | Interrupted pairing, loss of signal, app restart, no silent activation, partial history, replay and restart after a failed write. |
| Upgrades | Pre-registry files, existing archives, transfer state, two wears on one transmitter and rollback without clearing local data. |
| Release | `make check`, independent review and redacted physical-device results for each supported combination. No identifiers or health records in the evidence. |

To withdraw a driver, remove its registration and preserve all stored data.
Restore access with a reviewed forward update. See
[ADR 0006](adr/0006-sensor-registry.md) and
[compatibility](../compatibility.md#driver-and-wear-session-identity-in-020).
