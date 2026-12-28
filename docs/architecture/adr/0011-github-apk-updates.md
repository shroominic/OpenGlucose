# 0011. Updates for the GitHub Android APK

- Date 2026-12-28
- Status Proposed

## Context

Direct Android installs need an update path that preserves local history.
The store distribution has its own update channel. The
[Google Play permission policy](https://support.google.com/googleplay/android-developer/answer/12085295)
restricts self-updates.

## Decision

Only the GitHub workflow opts into the Android implementation and its
installer permission. The default variant has no update channel. The app
can check the public Latest endpoint on launch or resume after onboarding,
once per day, or on request. Automatic checks can be turned off. The user
starts each download and Android confirms installation.

Native code selects one newer stable release and constructs the expected
asset path. It checks size and digest, then verifies the archive package
name, version, build number and single current signer against the release
and installed app. Flutter can request only the version on offer. Remote
metadata cannot supply arbitrary install targets or intents.

## Alternatives and consequences

A browser link would require a separate download and manual file selection.
Enabling an installer in all builds would also grant that capability to the
store distribution. Separate sources require testing both variants. The
digest checks transfer integrity. The installed signer anchors continuity.
Certificate rotation, multiple APKs or a change in GitHub hosting can
require a reviewed manual upgrade.

## Follow-up controls

Follow the [signed update rehearsal](../../releases.md#in-app-updates-for-github-apks)
before release. See [privacy](../../privacy/data-handling.md) for retention and
network destinations. Removing the workflow flag disables future offers
in newly built versions without a data migration.
