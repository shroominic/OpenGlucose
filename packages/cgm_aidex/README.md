# cgm_aidex

Pure Dart AiDEX/LinX CGM protocol and driver implementation for OpenGlucose. It
uses the platform-neutral `cgm_ble` transport and publishes sensor-neutral
state through `cgm_core`.

> [!CAUTION]
> This reverse-engineered, early-stage interoperability code is for wellness
> and reference use. It is not endorsed by a sensor vendor and must not be used
> for diagnosis, dosing, treatment, or emergency monitoring.

## Capabilities

- sensor discovery from names, service UUIDs, and manufacturer data;
- encrypted vendor handshake and characteristic orchestration;
- standard and vendor glucose measurements;
- history and optional raw-history synchronization;
- calibration and diagnostic access; and
- explicitly isolated unsafe administration operations.

Unsafe administration can reset, unpair, clear, or modify a sensor. Never make
those operations implicit, automatic, or reachable without a specific warning
and confirmation in the consuming application.

## Workspace use

```yaml
dependencies:
  cgm_aidex:
    path: ../packages/cgm_aidex
```

```dart
import 'package:cgm_aidex/cgm_aidex.dart';
import 'package:cgm_ble/cgm_ble.dart';
import 'package:cgm_core/cgm_core.dart';

Future<DiscoveredSensor> discoverFirstSensor(BleTransport transport) async {
  final driver = AidexSensorDriver(transport);
  return driver
      .scan(timeout: const Duration(seconds: 15), allowDuplicates: false)
      .first;
}
```

Consumers should use the generic `CgmSession` interface and capability flags.
Connection code must subscribe before inspecting `currentSnapshot`, bound its
wait for a ready/error/disconnected state, and disconnect in `finally`. Pass
structured fields through an app-owned, privacy-reviewed presenter; never print
unclassified status text, device names, or identifiers.
Protocol-specific parsing helpers are public only when exported from
`lib/cgm_aidex.dart`; other `lib/src/` details may change.

### Live readings and history

After warmup, the driver requests a live broadcast before the first history
range. It checks for another broadcast at minute intervals between history
commands, including retries. The commands share one queue. A slow command
can delay a poll until that command finishes.

If a page does not cover the requested minute, the driver keeps the partial
history and retries from that minute after a minute. A page with sample
slots but no usable readings still covers those slots. Neither case supplies
a confirmed live value. A successful history check alone does not establish
that the sensor is sending current readings.

If a complete live response fails the decoder's quality or value checks,
the app keeps the link, reports that the sample could not be verified and
continues polling. The response cannot advance the session clock. An
accepted current sample clears the flag. Unknown auto-update status does
not authorize a write. After enabling a known disabled setting, the
driver reads it back before reporting success.

The diagnostics screen reuses its broadcast reply with the same live checks.
When setup cannot read the auto-update setting, a missing or stale live
stream can trigger two more checks at least a minute apart. An explicit
setting change stops these checks. A write whose result is unknown is
never repeated automatically on that connection.

A rejected value alone cannot establish a sensor fault. For sensors that
advertise malfunction detection, the driver also checks the standard
[CGM Status](https://www.bluetooth.com/wp-content/uploads/Files/Specification/HTML/CGMS_v1.0.2/out/en/index-en.html)
on setup and after rejected samples. Only a CRC-verified, in-session status
can report or clear the malfunction bit. A clear status still needs a
confirmed reading at or after that minute to restore the live display.

While a status read is pending, the driver temporarily holds at most eight
measurement minutes. It discards held packets if the status is missing,
malformed, stopped, faulted or too old to cover them. It keeps a pending
fault boundary in memory across reconnects to the same sensor and wear.

For restart recovery, the host can retain the ready snapshot's optional
`faultBoundaryV1` metadata value for the selected sensor only. Return it
unchanged in that sensor's connection metadata. This restricted JSON object
has two fields, `startUtcMs` for the CRC-verified GATT session start and
`minute` for the minimum recovery counter. Both are integers except that
an explicit null start keeps the minimum when the first start check fails.
A subsequent verified start adopts that minimum. A different verified wear
can only discard a hint with a known start. A hint never authorizes a reading.
If the wear cannot be verified while a hint exists, setup
stops before replacing the saved selection. Remove the hint when a ready
snapshot omits it after verified recovery or a different wear. Keep this
value out of discovery, logs, diagnostics and exports.

For the same selected sensor, the host may also pass its previously stored
session start as decimal UTC milliseconds in `resumeOriginUtcMs` during
connection only. Without a pending fault this must match the verified GATT
start exactly. While a fault is pending, an earlier origin within one day
limits the apparent freshness of a sample even if the first start CRC failed.
A later origin requires both a matching wear and corroborating history.
If only the boundary is available, the verified GATT start supplies the
origin. Delayed status and vendor replies cannot move an established origin
forward. A stale reading cannot clear a pending malfunction boundary.
New sessions still use the usual clock and time zone checks.

### Unpairing

Use `CgmBondTransferSession.inspectBondTransfer()` on a ready, authenticated
link. Show the exact scope to the user, including whether all LE pairings
will be removed. Record an uncertain outcome durably before calling
`executeBondTransfer` after confirmation. Persist acceptance in the callback.
Never repeat an uncertain or accepted request. The driver uses only the
advertised Bluetooth Bond Management Service procedure for this operation.
It does not invoke vendor administration or reset the session.

On hosts without local bond controls, the transport must explicitly opt in.
The driver checks the full advertised serial against the selection and a
fresh Device Information read. When `requiresManualCleanup` is true, success
means the sensor accepted the request and the app disconnected. The caller
must retain the pending state until the user checks the system pairing.
Physical verification is still required for each sensor and platform.

### Firmware-specific decoding

The default `AidexSensorDriver` uses the existing AiDEX/LinX decoder.
When distinct firmware needs a different implementation, pass
`firmwareRouter: CgmFirmwareRouter<AidexReadingDecoder>(profiles)`.
The driver reads Device Information on each GATT link before enabling
vendor notifications with a configured table. It rejects a missing or
ambiguous match. A single selected decoder handles measurements, broadcast
polling and history. Keep decoders stateless. They cannot grant additional
permissions or authorize a transfer. See the [driver guide](../../docs/architecture/sensor-drivers.md#select-a-revision-specific-implementation)
for compatibility and rollout requirements.

## Development

From the repository root, run `make check`. To exercise this package alone:

```sh
cd packages/cgm_aidex
dart pub get
dart analyze
dart test
```

Protocol changes require captured behavior to be represented as redacted test
fixtures or constructed bytes, deterministic handshake/session tests, failure
and disconnect coverage, and a package changelog entry. Never commit a sensor
serial, device identifier, personal glucose history, vendor binary, key, or
credential. See [`CONTRIBUTING.md`](../../CONTRIBUTING.md).
