---
id: TASK-044
title: Build and verify the macOS reviewer app launch
status: Done
assignee:
  - Codex
created_date: '2026-12-10 18:56'
updated_date: '2026-12-10 19:23'
labels:
  - macos
dependencies: []
documentation:
  - docs/macos-preview.md
ordinal: 44000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Deliver a reproducible path from a clean checkout to a usable OpenGlucose window on Apple Silicon. Exercise real Flutter startup in isolation from user data and preserve the existing local reviewer distribution model. The app and release owner is @shroominic.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 One documented command builds and opens the release preview on Apple Silicon after bootstrap.
- [x] #2 Native automation detects a startup failure before the first usable Flutter screen and uses isolated test data.
- [x] #3 The release bundle launches on a Mac and the pull request records test and packaging results.
- [x] #4 A first-time Mac user can explore the sample dashboard without pairing a sensor, in either supported language.
- [x] #5 While the Mac app runs, a menu-bar item opens its window and displays the eligible current reading in the selected unit. Expired, unavailable and sample readings stay hidden.
- [x] #6 An Apple Silicon reviewer DMG can be mounted, checked and used for drag-to-Applications installation. Public release uses the repository’s Apple signing and notarization requirements.
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Build the merged reviewer preview on Apple Silicon, provide a release launch target and a localized first-run route to sample data, then verify real Flutter startup in a separate test container. Run the repository checks, launch the packaged app locally, and record results in the PR.

Add and verify the native menu-bar lifecycle, Dart live reading eligibility and expiry, an installable reviewer disk image, and the corresponding privacy and distribution notes.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Built and opened the Apple Silicon release on macOS 26.5.2. All three release-mode native tests passed in an isolated sandbox. Verified the welcome layout on the native Flutter renderer. The PR records package and repository checks.

The existing mobile release and tag stay in place. See the macOS preview guide for build, install and verification commands.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Apple Silicon reviewer app now has a localized first-run sample dashboard, a menu-bar reading that expires and clears when unavailable, and a drag-to-Applications DMG. Native tests cover launch, window reopening, expiry and private-session redaction. The reviewer packager checks the read-only image, code signature, source commit and checksums. Public distribution is pending Developer ID signing, notarization and release approval.
<!-- SECTION:FINAL_SUMMARY:END -->
