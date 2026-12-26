# ADR 0010 — Separate chart reads, glucose export and watch display

- Status — Proposed
- Date — 2026-12-26
- Owner — `@shroominic`

## Context

A person may want to see Galaxy Watch sleep sessions with glucose while
keeping all glucose on the phone. Others want to share readings with an
authorized Android health app or see a recent value on their watch face.
These choices have different recipients and retention rules.

## Decision

Use the existing [foreground chart](0005-health-chart.md) for data shared
by [Samsung Health](https://developer.samsung.com/health/health-connect-faq.html)
through Health Connect. Open the same read-only period list on Android
and iPhone. Keep imported records in memory for the last 24 hours.

Request glucose write permission separately. Send confirmed, unadjusted
sensor values only on **Sync now**. Use one timestamp-derived client ID
per epoch millisecond and commit progress after acknowledged batches.
Keep retry state in separate backup-excluded files. See the
[privacy and retention rules](../../privacy/data-handling.md#glucose-export).

Use an independent opt-in and a companion Wear OS complication for live
display. Send only the current display payload using short-lived
[Data Layer messages](https://developer.android.com/training/wearables/data/overview)
after checking proximity and active slots. Bind each display to the
original reading deadline. Disclose lock-screen visibility, multiple
recipients and possible Google relay before opt-in.

## Alternatives

A Samsung-specific SDK adds a second permission and distribution path.
Persisting imported sessions in the journal requires source ownership,
edit and deletion handling. Synced Wear data items can replay after a
disconnect. None is necessary for a foreground view or a recent reading.

## Consequences and controls

Provider sync may lag. A watch can miss an update or keep a cached value
until expiry. The app makes no availability guarantee. Keep shipping
approval separate from implementation. Before release, verify permission
loss, record edits and deletion with Samsung Health, and test the paired
watch while locked, disconnected and past expiry. Check the Play health
declaration and the matching phone and companion signing identities.

To withdraw, turn off each feature, revoke provider access and remove the
watch slot. Revert the companion and phone integration together. Older
builds ignore the new settings and files. Manage previously shared copies
in the receiving apps. See [compatibility](../../compatibility.md#health-records-on-the-chart).
