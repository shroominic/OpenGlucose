# OpenGlucose product foundations

- Status: Active implementation plan
- Updated: 2026-12-14
- Scope: sensor truth, archive, Settings, contextual health data, and optional AI

## Product contract

OpenGlucose must never imply that cached, sample, or imported data is a live
sensor reading. Every glucose surface has a visible provenance and one of these
states:

1. **No sensor, no history:** connect a sensor or explore the clearly labelled
   sample dashboard. Sample journal edits last for the preview session.
2. **No active sensor, history retained:** show historical glucose and ask the
   user to connect a new sensor.
3. **Connecting or reconnecting:** cached history may remain visible, but the
   status is never `Connected` and connection errors remain visible.
4. **Live:** `Connected` requires a ready driver session and a fresh,
   timestamped reading.
5. **Expired or stopped:** archive once, stop reconnecting and background
   surfaces, clear the active sensor, retain every reading, and prompt for a new
   sensor.
6. **Sample:** keep a visible sample label throughout the preview. Keep
   sample readings and events in memory and separate from personal history.
   The preview must never operate BLE, access HealthKit or Health Connect,
   send notifications or start Live Activities. Appearance settings can persist.

Derived analytics must independently qualify the selected time window. A
non-empty list is not evidence of a pattern. Every result should carry reading
count, active days, observed span, and later cadence coverage and largest gap.

## Settings information architecture

Settings is a full pushed page with inset grouped sections, available in every
sensor state:

```text
Settings
├── Sensor
│   ├── Current sensor / Connect a sensor
│   └── Sensor archive
├── Preferences
│   ├── Design
│   ├── Language
│   └── Glucose & display
├── Data & integrations
│   ├── Apple Health on iPhone or Health Connect on Android
│   ├── AI & models
│   └── Privacy & data
├── App
│   └── About OpenGlucose
└── Advanced (debug/demo or explicit future unlock)
    ├── Diagnostics
    ├── Calibration internals
    └── Mock scenarios
```

Custom cloud AI configuration is nested inside `AI & models` under an
`Advanced` disclosure. On-device models are the intended normal AI path.

## Durable sensor archive

The first corrective tranche uses durable, session-keyed, backup-excluded
history snapshots plus an archive manifest. Its session identity combines
driver, hardware storage key, and inferred/confirmed session start so repeated
hardware keys cannot overwrite older sessions.

The production persistence milestone is SQLite schema v2:

```text
sensor_sessions
  id, driver_id, hardware_key, serial, model, firmware,
  started_at, ended_at, end_reason, origin, archived_at

cgm_readings
  session_id, recorded_at, sensor_minute, value_mgdl, source,
  qualifier, raw_value
  UNIQUE(session_id, recorded_at, sensor_minute, source)

active_sensor_session
  singleton_id, session_id
```

Migration copies and verifies every legacy `openHealth.history.*` blob inside
one transaction before removing it. Archive deletion remains distinct from
disconnect or replace.

## Health records on the chart and future import

In 0.2.0, Apple Health on iPhone and Health Connect on Android provide
[19 optional chart categories](../openhealth/README.md#show-health-records-on-the-chart).
Each switch starts off. People can see how recorded food, activity and
sleep line up with glucose without giving the app a permanent copy. The
chart shows time relationships only. It cannot establish cause and effect.

Native readers replace a rolling 24-hour view in memory when the app opens
or resumes, every five minutes while active and on manual refresh.
**View records** shows the accessible records even outside a shorter chart
window. Details identify the provider and distinguish hourly totals and
averages from individual records. These data stay out of the editable
journal, Trends and AI.

The development build adds **Now → Activities** for timed sessions from
either provider, including Samsung Health sessions shared with Health
Connect. Glucose export is a separate manual action on each platform.
The optional Wear OS display has independent consent. See
[privacy and data handling](privacy/data-handling.md#health-records-on-the-chart)
and [proposed ADR 0005](architecture/adr/0005-health-chart.md).

### Future persistent import

The local repository now supports optional source identity, revisions and
deletions for activity, sleep and heart rate. See [proposed ADR 0007](architecture/adr/0007-source-aware-import-identity.md).
Chart readers do not write to this store. Before enabling persistent imports,
review additional fields with the privacy owner, handle source overlap and
exclude glucose records exported by the app.

Keep imported raw samples separate and define source priority for each type
to avoid double counting overlapping Apple Watch, Whoop, Oura and iPhone
records.

An initial importer could requery a bounded window with the Flutter `health`
package and update records by HealthKit UUID. Incremental sync would require
native `HKAnchoredObjectQuery`, one saved anchor per type and handling for
deleted objects. Request permission only for the selected type. iOS can
make denied and empty reads indistinguishable, so the UI reports
`No accessible data` when a query returns no records.

References:

- [HealthKit authorization](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)
- [HKAnchoredObjectQuery](https://developer.apple.com/documentation/healthkit/hkanchoredobjectquery)
- [Health Connect](https://developer.android.com/health-and-fitness/guides/health-connect)
- [Flutter health package](https://pub.dev/packages/health)

## On-device AI and model catalog

Implement local inference behind the existing `AiProvider` seam. The first
physical-iPhone spike targets a pinned `llama_cpp_dart` release and matching,
checksummed llama.cpp XCFramework. This requires a reviewed Flutter upgrade
because current package main requires a newer Flutter toolchain than this
repository.

The initial runtime profile is deliberately conservative:

- 0.5–1.5B instruct GGUF;
- `Q4_K_M` weights, 2K context, compact KV cache;
- one loaded session and 256–512 maximum output tokens;
- unload on memory warning/background and stop at serious thermal state.

Compatibility uses live device signals—physical/available memory, Metal
working-set recommendation, disk, thermal state, and Low Power Mode—not a
hard-coded iPhone model table. Acceptance tests measure load time, first-token
latency, tokens/second, resident/Metal memory, thermals, battery, repeated
load/unload, background/resume, BLE coexistence, and jetsam logs.

The Hugging Face explorer begins as a curated catalog rather than an arbitrary
search surface. Each entry pins repository, immutable revision SHA, GGUF file,
LFS SHA-256, architecture, quantization, context, license URL, validated device
tiers, and benchmark evidence. Downloads use a temporary file, free-space
preflight, hash verification, atomic move, and backup exclusion.

References:

- [llama.cpp](https://github.com/ggml-org/llama.cpp)
- [llama_cpp_dart](https://github.com/netdur/llama_cpp_dart)
- [Hugging Face Hub API](https://huggingface.co/docs/hub/en/api)
- [GGUF on the Hub](https://huggingface.co/docs/hub/gguf)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

## Long-term evaluation

Do not invent a `bio-age`. The available observations do not validate an age
estimate, and an opaque health score would contradict the product's
explainability contract. Build a **Long-term glucose profile** instead:

- total and recent usable coverage with provenance;
- rolling average, variability, and range exposure;
- recent versus prior qualified periods;
- sleep/wake and workout-correlated observations;
- transparent metric definitions and missing-data warnings.

Data from months ago remains useful for baselines and qualified comparisons,
but never fills gaps in a selected recent window.

## Delivery order

1. Sensor truth, durable session-keyed archives, window sufficiency, richer weekly
   recap, full-page Settings, and sample dashboard.
2. SQLite v2 archive/readings migration and archive management/export.
3. Source-aware schema and bounded persistent import beyond the temporary
   mobile chart.
4. Anchored sync, deletions, and source normalization.
5. Flutter/toolchain upgrade and physical-iPhone llama.cpp spike.
6. Curated, license-reviewed model catalog and local insights UI.
7. Coverage-aware long-term glucose profile.

Each phase must pass static analysis, unit/widget/integration tests, rendered UI
review at iPhone widths, and a real-device smoke test before merge.
