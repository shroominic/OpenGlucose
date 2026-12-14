---
id: TASK-045
title: Verify OpenGlucose 0.1.8 sensor recovery and export fixes
status: In Progress
assignee:
  - '@shroominic'
created_date: '2026-12-14 13:47'
updated_date: '2026-12-14 13:59'
labels:
  - release
dependencies: []
references:
  - 'https://github.com/shroominic/OpenGlucose/issues/143'
  - 'https://github.com/shroominic/OpenGlucose/issues/181'
  - 'https://github.com/shroominic/OpenGlucose/issues/176'
  - 'https://github.com/shroominic/OpenGlucose/issues/34'
documentation:
  - docs/releases.md
ordinal: 45000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
R3 release. Limit build 33 to stability fixes, confirmed sample handling, and reviewed build patches. Keep 0.2.0 separate. No new device claims, vendor drivers, data recipients, or destructive commands.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Bound discovery and reconnect attempts and release owned BLE sessions. Keep a saved Mac sensor recoverable while the window is hidden.
- [x] #2 Distinguish history from a current reading and exclude unconfirmed data from Apple Health.
- [x] #3 Handle protected iOS startup and archive sharing failures without exposing private information.
- [ ] #4 Record local checks, device coverage, review, source, artifact hashes and release decisions in the release PR. Preserve 0.1.7 for recovery.
<!-- AC:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Release evidence and any owner decisions are recorded against the exact PR commit. The tests use synthetic sensor data. Retain the previous release and use a forward fix for upgrades.
<!-- SECTION:NOTES:END -->
