## Unreleased

- Hold measurements that race a status read. Reject inconclusive results.
  Carry a pending malfunction boundary across reconnects for the same
  wear session, including an unknown start after a bad CRC. Accept optional
  `faultBoundaryV1` and `resumeOriginUtcMs` hints. Keep delayed readings
  historical across reconnects. Check status before accepting samples at
  the end of warmup.

- Require a verified, nonregressing status counter to adjust the session
  clock. Apply malfunction reports at warmup completion and keep delayed
  samples historical until the new link confirms its current minute.
  Retry one status read if a measurement overtakes setup and keep the
  time origin fixed once the link is ready.

- Check supported CGM malfunction reports independently of vendor quality
  flags. Wait for a confirmed reading after a fault clears. Apply live
  validation to diagnostic replies and retry inconclusive auto-update
  checks without repeating a write.

- Distinguish rejected live samples from a disconnection, keep a ready
  session ready during refresh, and verify auto-update after enabling it.

- Check for live readings before downloading history and between long
  requests. Keep the missing minute for a later retry when the sensor
  returns an empty or unrelated page.

- Support explicit sensor-side unpairing on opted-in transports without
  local bond controls. Recheck the authenticated peer, matching live serial,
  procedure and cleanup mode before a single write with response. Require a
  unique Bond Management Service. Keep `sensor-accepted` after disconnect
  when the system pairing requires manual cleanup.

- Read optional firmware and hardware revisions separately from software on
  each link. Select one `AidexReadingDecoder` for measurements, live polling
  and history. A configured firmware table requires a unique match before
  vendor authentication. Keep the existing shared codec without a table.

## 1.1.0

- Recognize full Bluetooth CGM service UUIDs and service data. When a shared
  scan omits both, require a transmitter name and manufacturer frame.

- Expose `AidexDiscovery` and `AidexSensorDriver.capabilities` so a shared BLE
  scan can use the same advertisement matching and storage keys as a standalone
  driver. Sessions report the expected lifetime and sample interval. They
  record the model and software revision read from Device Information and
  preserve the legacy `firmware` field.

- Skip the diagnostic pairing-state read when Android already has a bond.
  Release the pending vendor handshake on failed writes, disconnection or
  cancellation. Preserve the existing pairing and activation safeguards.

- Decode the packed glucose word in connected broadcasts and calibrated
  history, including samples with a zero high byte. Failed or incomplete
  broadcasts preserve the last live minute. Backfill keeps a live measurement
  when the same minute also arrives in provisional history.

- An interrupted BLE link ends pending vendor reads and history work. The old
  connection ignores late notifications, and a new session can resume cached
  history. Backfill starts at the first unread vendor page and keeps a newer
  live reading visible while older records arrive.

- Pace automatic history retries when a completed sync finds no new records.
  Empty ranges preserve cached and live readings and skip history page reads.
  Live updates and explicit sync remain available while the driver waits.

- Subscribe only to the two pre-authentication AiDEX channels before the
  vendor handshake, then enable the remaining channels after authentication.
  A notification timeout or disconnect gets one bounded fresh-GATT recovery
  with full listener cleanup, bond verification, fresh discovery, and
  connection-scoped reauthentication. The recovery never removes a bond,
  resets a sensor, or repeats sensor activation.
- Defer history-range and catch-up requests while the sensor-reported elapsed
  time is still inside AiDEX's 60-minute warmup, preventing the expected lack
  of history from becoming a session-wide `StateError`. Deferred work resumes
  automatically at the warmup boundary, while genuine post-warmup protocol
  failures still become safe session errors.
- Discover the GATT table before starting Android bonding, refresh GATT and
  rediscover when setup creates a new bond, and keep an existing healthy bond
  on its initial connection. A typed discovery timeout or disconnect gets one
  bounded fresh-GATT retry after the failed operation finishes, without
  removing the bond or repeating sensor activation. Exhausting that recovery
  stops automatic session retries. Timing profiles can override the recovery
  close gap and post-connect settle for deterministic tests. A safe pre-bond
  sensor-state read now distinguishes a sensor-side pairing that Android no
  longer retains, without changing either side automatically.
- Tear down a failed setup link after preserving its structured error, so a
  later user retry starts with a fresh GATT client instead of an occupied
  connection. Cleanup never removes the Android bond or closes session data
  controllers.
- Retain only privacy-safe BLE failure metadata and closed setup phases.
  Initialization no longer removes a local bond automatically after an
  unclassified setup error.

## 1.0.0

- Initial version.
