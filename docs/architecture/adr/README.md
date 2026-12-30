# Architecture decision records

Architecture decision records (ADRs) capture durable decisions and their
consequences. Accepted describes the agreed direction; it does not imply every
enforcement detail is already implemented.

| ADR                                     | Status   | Decision                                                                                |
| --------------------------------------- | -------- | --------------------------------------------------------------------------------------- |
| [0001](0001-package-boundaries.md)      | Accepted | Separate domain, BLE transport, vendor protocol, platform adapter, and app composition  |
| [0002](0002-local-first-health-data.md) | Accepted | Keep health data local by default and make movement explicit                            |
| [0003](0003-platform-release-model.md)  | Accepted | Build source-bound mobile artifacts and release only through fail-closed platform lanes |
| [0004](0004-app-localization.md)        | Accepted | Use a user-controlled English/Simplified Chinese language policy across app and live UI |
| [0005](0005-health-chart.md)            | Proposed | Keep Apple Health and Health Connect records in memory for the foreground chart         |
| [0006](0006-sensor-registry.md)         | Proposed | Share BLE discovery and isolate sensor profiles, commands and stored sessions by driver |
| [0007](0007-source-aware-import-identity.md) | Proposed | Reconcile source records and deletions locally while preserving older entries |
| [0008](0008-additional-app-languages.md) | Proposed | Add Spanish, German and French with ordered device preferences and offline overrides |
| [0009](0009-independent-signal-processing.md) | Proposed | Calibrate from meter checks and clean chart traces without vendor or GPL code |
| [0010](0010-android-health-sharing.md) | Proposed | Separate chart reads, manual Android glucose export and Wear OS display |
| [0011](0011-github-apk-updates.md) | Proposed | Restrict in-app APK installation to the direct GitHub distribution |
| [0012](0012-cloud-summary-selection.md) | Proposed | Separate cloud connection checks from optional ranking of local statistics |
| [0013](0013-local-erasure.md) | Proposed | Reset Android through the OS and erase Apple stores at cold start |

## Adding an ADR

Use the next four-digit number. Record the date, status, context, decision,
alternatives, consequences, and follow-up controls. An ADR is appropriate for a
durable, cross-cutting, costly-to-reverse, or cross-team choice. Routine
implementation detail belongs in code and contributor documentation.

Valid statuses are Proposed, Accepted, Superseded, and Rejected. A superseding
record must link both directions; do not rewrite the historical decision to
make it look current.
