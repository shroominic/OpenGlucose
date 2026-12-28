# ADR 0005 — Keep mobile health records in memory for the chart

- Status — Proposed
- Date — 2026-12-14
- Owner — `@shroominic`

The chart reader remains read-only. [ADR 0010](0010-android-health-sharing.md)
proposes independent opt-ins for Android glucose export and Wear OS display.

## Context

People want to see food, activity, sleep and other records alongside
glucose. Copying provider data into the editable journal would make it
unclear which app owns an entry and how to handle a correction, deletion
or loss of permission.

## Decision

Keep the integration in the app. Use native HealthKit and Health Connect
readers behind one Flutter interface. Request read access only when a
person enables a category. Keep all 19 switches independent even where
the system shares permissions. Preserve the separate iPhone glucose
export flow and request no Health Connect writes.

Send only category, times, optional metric and value and an optional
sanitized food name to Flutter. Show the provider, time and units. Draw
duration bars for sleep, workouts and mindfulness. Keep hourly totals
and averages separate from individual measurements. A guide from an
hourly value to a single glucose reading could imply false precision.

Replace each category in full on a foreground refresh. Persist only
switch choices. Clear chart records when the app becomes inactive, enters
sample mode or stops reading a category. Leave editing to the provider.
Keep the records out of the journal, analytics, AI, network requests
and live surfaces. From 0.2.1, a separate choice for each CSV can add
available activities within the selected sensor window. This does not
request permissions, query the provider or retain an import. See the
[data flow and limits](../../privacy/data-handling.md#health-records-on-the-chart).

## Alternatives

- Saving a copy would require source identifiers, conflict handling,
  deletion tracking, retention decisions and migration tests.
- Background delivery would need separate lifecycle, privacy and battery
  checks. The foreground chart can refresh when it becomes visible again.

## Consequences

The app can show only the last 24 hours of accessible records. It cannot
reconstruct earlier periods or use the records for long-term analysis.
Manual entries can overlap provider data. An empty iPhone result cannot
establish whether the user granted access. The two platforms differ in
how they measure distance, exercise, resting calories and heart rate
variability. See [provider differences](../../compatibility.md#health-records-on-the-chart).

## Follow-up controls

Check permission changes, partial food access, edits and deletions, sample
isolation and backgrounding on both platforms. Check shared Android
permissions, missing providers and independent iPhone glucose export.
Review privacy and storage again before adding durable import, more
categories or background queries.
