# Health-data recovery and erasure

The data owner and privacy reviewer must verify erasure on disposable installs.
OpenGlucose has no full backup or restore feature.

## Recovery

For a failed upgrade, keep the existing installation and app data.
Never recommend uninstalling, clearing storage or deleting a conflicting
file. The first Android APK (`v0.0.1+10`) used an incompatible signer.
Defer an upgrade of that APK if its data is needed. See
[Android release history](../releases.md).

Restart once to resume an interrupted copy. If the recovery message persists,
record the build and platform only in public reports. Keep all original
copies for private recovery. The app stops when it cannot verify a complete
archive. A forward fix must reconcile the copies before resuming writes.

For an iPhone development install, check the exact installed bundle with
[`make verify-ios-device`](../../openhealth/README.md#verify-an-iphone-build-before-installation)
before assuming data damage. A simulator library can prevent access to
Application Support even when the app opens and its signature verifies.
Rebuild for the device and verify the replacement. Install in place with
the same identity. Check the active selection and archived sessions.

1. Preserve the original app container or user export read-only where possible.
2. Record app/schema version, platform/OS, sensor identity needed for matching,
   time zone, and failure symptom without copying health values into tickets.
3. Never restore by editing live preferences or a production database. Work on
   a copy with approved tooling.
4. Validate structure, schema/version, timestamps/offsets, units, stable IDs,
   counts, and integrity before showing a preview.
5. Require explicit user confirmation, import idempotently, and reconcile
   duplicates/partial writes. Keep rollback evidence until verification passes.
6. Verify relaunch, representative dates, latest/stale state, metrics, and
   deletion. Securely remove temporary plaintext copies.

A future recovery bundle must be encrypted, authenticated, versioned, portable,
and tested across supported schema versions. OS cloud backup remains disabled
for Android health data. On iOS, verify that restricted state remains in the
dedicated application-support file and that startup confirms its
backup-exclusion resource attribute. A failed migration or exclusion check is
a release blocker.

For [guided experiments](../compatibility.md#guided-experiments), preserve
the journal and its sidecars together. An unreadable plan must not block
access to the rest of the journal. Turn off guidance to cancel pending
reminders before rollback. On a compatible build, check the linked entries
and confirm that resuming an activity does not add a duplicate.

## Erasure

Never use deletion for a recovery or pairing problem. Test only on a
disposable installation. Create a sample archive, a Log entry and a test
credential. Check cancellation before confirming **Delete local data**.
Android closes the app and removes permissions. On Apple devices, quit
fully and relaunch. Closing a Mac window keeps the app running.

On Apple platforms, the presence of a committed `erase-v1.pending` intent
requires a compatible forward build. Do not downgrade or remove that marker.
Check a locked launch, a failed credential removal, interrupted file cleanup
and repeat launch. Retry after unlock. An invalid intent must block access
without authorizing deletion. A staging file alone cannot start deletion.

Stop sensor/background writers first. Remove all sensor histories, selected
sensor, native background target/payload, notifications/live activities,
journal/database, AI artifacts/key, exports, preferences, and caches. Relaunch
offline and verify that no record is restored. Document any OS/provider copy
outside app control and the user action required there.
