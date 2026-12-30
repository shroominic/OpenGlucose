# ADR 0013. Erase local app data

- Proposed 2026-12-30
- Owner @shroominic

## Context

History, the journal, AI insights, platform preferences, provider keys and
temporary shares have independent writers. Deleting a file from a live
session could leave an open database handle or a queued write that recreates
the data. A sensor transfer can require a durable recovery record.

## Decision

Offer a separate, confirmed delete action in Privacy & data on installed apps.
Require acknowledgement and a final destructive button. Refuse the request
during a health export or an unresolved transfer on any sensor. Never
send an unpair or reset command. Clear no external health records.

Use [Android's app reset](https://developer.android.com/reference/android/app/ActivityManager#clearApplicationUserData())
from the foreground. On Apple platforms, flush a versioned, path-free intent
inside the dedicated product directory and commit by rename. Detach the app
and require a full restart. Only erase at cold start, before opening the
stores. The iOS background monitor also checks the intent after unlock.
Verify cleanup before removing the intent. Retry on failure and reject
unknown intent formats. See the [runbook](../../runbooks/data-recovery.md).

## Alternatives and consequences

Clearing history alone leaves other stores intact. Uninstalling can leave
credentials. Deleting on every failed startup would destroy recoverable data.
The explicit flow costs a restart but requires no new plugin or permission.
Deletion is irreversible. It does not promise physical overwriting of flash,
recall of shared files, deletion on a watch, or removal from backups.

Only roll forward if a device has started erasing. For a rollback, remove
the entry point and retain startup handling for existing requests. Rehearse
on disposable installs and verify key removal, recovery, lock-screen state
and background relaunch before distribution.
