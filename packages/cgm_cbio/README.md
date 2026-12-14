# cgm_cbio

This unpublished Dart package lets contributors test candidate discovery
and inspect synthetic GS1 frames offline. The app reuses its FF30 classifier
through [cgm_discovery](../cgm_discovery/README.md). The app never registers
the offline session driver. See [sensor support](../../docs/supported-sensors.md).

## What the package can establish

- `CbioDiscovery.mapScanResult` accepts an existing `BleScanResult`. A
  matching `FF30` service and a nonempty device ID identify a candidate.
  GS1 and GS3 share that service. A match leaves the model unverified
  and all capabilities disabled.
- `CbioSensorDriver` has no transport. Both `scan` and `connect` fail with
  `CbioProtocolUnavailableException`, including for a restored selection.
- `parseCbioPlaintextFrame` checks complete plaintext acknowledgements and
  packed records. Separate parsers inspect raw records, storage, time,
  activation state and specific acknowledgements. Unsupported layouts,
  invalid lengths, checksums and counter overflow raise `CbioFrameException`.
  A matching acknowledgement alone cannot establish success or freshness.
- Payload and processed words are separate. `isUnitVerified` is always
  false. No field establishes a glucose value, a unit or a wall-clock
  time. The package cannot produce a `CgmReading`, send commands,
  authenticate, decrypt data or activate a sensor.

Use synthetic fixtures only. A discovery result retains the caller's
device ID and storage key in memory. Keep identifiers and raw data out
of logs, issues and commits.

## Verification

Run the following commands in this directory with the repository's pinned
Dart SDK, or run `make check` at the workspace root.

```sh
dart pub get
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
dart test
```

The package uses only the local `cgm_ble` and `cgm_core` contracts at
runtime. No live sensor or credential is needed. The fixtures test byte
handling and failure behavior. They do not verify hardware compatibility.
