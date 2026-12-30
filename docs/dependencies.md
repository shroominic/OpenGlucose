# Dependency policy

Dependencies increase maintenance, privacy, security, licensing, build, and
compatibility risk. OpenGlucose uses Dart Pub, CocoaPods, Gradle, Flutter SDK
components, and platform frameworks; preserve those native ecosystems rather
than adding a competing package manager.

## Ownership and approval

The author proposing a dependency owns its initial evidence. `@shroominic` is
the current accountable dependency and release owner. A manifest change must
explain:

- the user or engineering problem and why existing code/dependencies do not
  solve it;
- packages, native transitive components, permissions, network destinations,
  background behavior, code generation, and build scripts introduced;
- maintenance activity, supported platforms, release cadence, and exit cost;
- license and notice obligations;
- security advisories and provenance of the selected release; and
- data accessed or transmitted, retention, credentials, and failure behavior.

Dependencies touching health data, BLE, native permissions, cryptography,
network/AI providers, secure storage, signing, analytics, or background
execution are high risk and require the relevant privacy/security or platform
review.

### GitHub APK and label photos

The updater uses Android HTTPS and PackageInstaller APIs. Only the GitHub
APK adds `REQUEST_INSTALL_PACKAGES` and an unexported result receiver.
The system photo pickers and existing local barcode decoders require no
new library or broad photo permission. There is no new dependency, lockfile
change, scheduled job or platform floor. See [data flows](privacy/data-handling.md)
and the [distribution decision](architecture/adr/0011-github-apk-updates.md).

## Version and lockfile policy

- Pin the repository's supported Flutter toolchain and Java version.
- Commit the application lockfile (`openhealth/pubspec.lock`) so app builds use
  a reviewed dependency graph.
- Keep library-package Pub lockfiles uncommitted so packages are tested as
  libraries against their declared constraints. Test lower or wider bounds
  explicitly before claiming that support.
- Commit the iOS `Podfile.lock` for the application and keep Gradle wrapper and
  plugin versions under review. Pin the Gradle distribution URL with its
  official `distributionSha256Sum`; update both in the same review.
- Dependabot covers Pub, GitHub Actions, and the Android Gradle manifests.
  Gradle-wrapper distribution updates remain an explicit maintainer review
  because the wrapper URL is executable build infrastructure.
- Use frozen/enforced resolution in CI after bootstrap and fail on unexplained
  lockfile drift.
- Avoid Git, path-outside-workspace, unbounded, prerelease, or mutable-source
  dependencies without an explicit, time-bounded exception.

Generated lockfiles and manifests must change together in a focused commit.
Never hand-edit a resolved lockfile to imitate a package-manager result.

## Adding or updating a dependency

1. Start from a clean isolated worktree and record the current dependency graph.
2. Review the direct package and important transitives using primary registry,
   repository, advisory, and license sources.
3. Prefer the smallest maintained dependency with a compatible license and no
   unnecessary permissions, services, telemetry, or build-time downloads.
4. Update through the native package manager; inspect manifest, lockfile,
   platform project, permission, entitlement, and generated-registration diffs.
5. Run package-wide checks plus affected native builds and integration tests.
6. Exercise timeout, denial, unavailable-service, malformed-input, and rollback
   behavior for third-party integrations.
7. Update documentation, license inventory/notice material, compatibility notes,
   and changelogs as appropriate.
8. Record the rollback version and any migration constraint in the pull request.

Do not combine a dependency upgrade with unrelated behavior or broad formatting.

## Sensor packages in 0.2.0

The app resolves the local `cgm_core` and `cgm_aidex` path packages at
1.1.0. The registry
uses existing BLE and Dart libraries. It adds no plugin, SDK or network
service. The Kotlin 2.4.21 pin comes from the 0.1.8 base. Revert the app
composition, local package versions, generated lock and notice rows together
if withdrawing the registry. Preserve the restricted history directory.

Two unpublished MIT-licensed packages from this repository join the app
lockfile. `cgm_discovery` 0.0.1 uses `cgm_cbio` 0.0.1 for FF30 matching.
Both use the existing local `cgm_core` and `cgm_ble` contracts. No external
package changes version. Neither package owns a transport, native component,
build step, permission, credential, persistent state or network destination.
The app uses its existing foreground BLE transport for the optional service
check. Review these packages with the app at the same source revision.
Their library lockfiles stay untracked. To withdraw the checks, revert the
app registration and UI, path dependency, app lockfile and notice entries
together. No stored data needs conversion.

The Android manifest now declares approximate location alongside the
existing fine location permission to satisfy Android's paired declaration
rule. The app adds no location collection, background location permission
or new runtime request. Reverting that declaration restores the
`CoarseFineLocation` lint error.

## Android chart access

The Android adapter uses the existing Health Connect client directly to
limit reads to the selected data, compute hourly values on the device and
cancel native work when access stops. It passes only the
[documented fields](privacy/data-handling.md#health-records-on-the-chart)
to Flutter. It uses the existing Kotlin plugin pin and does not change the
Android floor. The switch to FlutterFragmentActivity supports permission
results. The settings and provider installation links require a user action.

| Artifact | Version | Use | License |
| --- | --- | --- | --- |
| AndroidX Health Connect client | 1.2.0-alpha06 | Provider requests and aggregation | Apache 2.0 |
| AndroidX Fragment | 1.8.9 | Permission activity | Apache 2.0 |
| Kotlin coroutines for Android | 1.11.0 | Foreground cancellation | Apache 2.0 |
| Guava Android | 33.7.2-android | Transitive runtime constraint | Apache 2.0 |
| JUnit | 4.13.2 | Local JVM tests only | EPL 1.0 |

For 1.0.0 install Android SDK platform 37 for the phone build. The
[Health Connect client](https://developer.android.com/jetpack/androidx/releases/health-connect)
and its two protocol modules now use alpha06 in place of the existing
alpha02 prerelease. Review the prerelease choice with the owner before
distribution. The compile SDK change leaves target and minimum unchanged.
The [coroutines update](https://github.com/Kotlin/kotlinx.coroutines/releases/tag/1.11.0)
also updates the BOM, core, JVM and Guava adapters. The resolved Guava
version otherwise remains affected by [GHSA-xxph-c9ww-hj94](https://github.com/advisories/GHSA-xxph-c9ww-hj94).
Use a minimum patched Android version even when reverting the other updates.
These changes introduce no app permissions, endpoints or storage migrations.
To revert, restore alpha02, coroutines 1.9.0 and the Flutter compile SDK
together and retest access, denial, cancellation and unavailable providers.
AndroidX publishes to Google Maven. JetBrains and JUnit publish to Maven Central. Recheck pins,
licenses, provider availability and permission behavior with each plugin
upgrade. Remove the adapter, read permissions, rationale activity and direct
pins together to revert the Android integration. No Health Connect records
need migration.

## Dart hashing dependency in 1.0.0

The app uses the [Dart project crypto package](https://pub.dev/packages/crypto/changelog)
3.0.8 (BSD-3-Clause) for local digests. The patch updates the existing
runtime dependency and fixes chunked input handling. Flutter 3.41.6 resolved
only this package change. The Mac inventory follows the app lockfile.
No new platform access or data flows are required. Revert the manifest,
lock and Mac notice together to 3.0.7, then verify existing history lookup.

## Signal processing

`cgm_signal` 0.0.1 is a local MIT package without runtime dependencies. It adds
no external package, native component, permission or network destination. To
withdraw it, remove the display setting, the chart trace, the path dependency,
the lockfile entry and the notice entry together. An unknown saved setting falls
back to the original trace.

## Package code scanning

The optional package scan and NFC model check add these Android artifacts.
Apple platforms use the system AVFoundation and Vision frameworks.

| Artifact | Version | Use | License |
| --- | --- | --- | --- |
| AndroidX CameraX camera2, lifecycle and view | 1.4.2 | Foreground preview and frames | Apache 2.0 |
| ZXing core | 3.5.4 | Local QR and Data Matrix decoding | Apache 2.0 |

CameraX publishes to Google Maven and ZXing to Maven Central. Neither uses
Google Play services, a downloaded model or a network destination. The app adds
the Android `CAMERA` and `NFC` permissions with both hardware features
optional, an Apple camera purpose string and the Mac camera entitlement. The
camera prompt appears only when the user starts a package scan. To withdraw the
feature, remove the two native channels, the setup buttons, these pins,
permissions, purpose strings and the entitlement together. No stored data needs
conversion.

## Wear OS complication

Health Connect does not publish watch face complications. The Android phone
and the separate Wear OS 3+ app (API 30+) use the following stable Google
Maven releases. The phone floor stays at API 26. The watch uses the existing
Android and Kotlin plugins and JUnit 4.13.2 for local tests only. It adds no
Flutter plugin, code generator or runtime permission request.

| Direct runtime pin | Where | Purpose | Terms |
| --- | --- | --- | --- |
| [`com.google.android.gms:play-services-wearable:20.0.1`](https://developers.google.com/android/guides/releases) | Phone and watch | Data Layer discovery and messages | Android SDK license |
| [`androidx.wear.watchface:watchface-complications-data-source:1.3.0`](https://developer.android.com/jetpack/androidx/releases/wear-watchface#1.3.0) | Watch | System complication provider | Apache 2.0 |

The phone Gradle debug runtime graph gained four Play services artifacts,
including `play-services-base` 18.5.0, `play-services-basement` 18.9.0 and
`play-services-tasks` 18.2.0. The watch resolves the same four, plus AndroidX
`watchface-complications` and `watchface-complications-data` 1.3.0,
`protolayout-expression`, `protolayout-expression-pipeline` and
`protolayout-proto` 1.0.0 alongside the provider. A Maven
[OSV](https://osv.dev/) query on 2026-12-26 returned no listed advisories
for these ten versions. This check excludes other dependencies and the
device's Play services installation.

The phone switch and an active complication slot are both required. Both
apps check for a nearby connected peer. The unlocked watch must acknowledge
readiness before the phone sends the current display value, unit, trend and
timestamps. There is no history, sensor identifier, API key or new backend.
Google Play services controls [Data Layer routing](https://developer.android.com/training/wearables/data/overview)
and may relay end-to-end encrypted traffic through Google servers. The
[message API](https://developer.android.com/training/wearables/data/messages)
uses no persistent data item or offline retry queue. Missing services,
timeout or rejection count as failed delivery.

Background messages and connection changes can wake the watch and consume
battery. The watch app saves only slot registrations, excluded from backup.
It keeps the reading in memory. The system or watch face may keep a cached
value after lock or disconnection until the supplied expiry, at most ten
minutes from the sample and never past the sensor deadline.

Review Google Play services and AndroidX releases independently. Before
distribution, repeat the advisory and [notice review](../NOTICE.md) for both
release graphs, obtain platform and privacy review, and test pairing, lock,
disconnect and expiry on hardware. The [separate Wear OS build](https://developer.android.com/training/wearables/packaging)
requires the phone package and signing key. `:wear:bundleRelease` fails if
signing credentials are absent. The watch version code is 1,000,000,000
plus the phone code (1–999,999,999). Flutter phone builds stay separate.
To withdraw support, disable sharing, remove the complication and companion,
and revert the phone integration, Gradle pins, watch module and build tasks
together. No readings need migration.

## Automated updates and advisories

Automated dependency pull requests are review prompts, not automatic approval.
Group only changes with the same owner and verification path. Keep high-risk
native, cryptographic, BLE, storage, network, and release tooling updates
separate.

Dependency and secret scans should begin as visible reports with an accountable
owner. A vulnerability triage records reachability, severity, affected
versions, mitigation, upgrade/patch plan, and due date. Do not permanently
ignore an advisory without a documented owner, justification, compensating
control, and expiry.

## Licenses and distribution

The repository's MIT License covers OpenGlucose-owned source only. Before an
external binary or source distribution, generate the license inventory from the
exact resolved dependency graph and preserve all required notices. Review
missing, unknown, nonstandard, reciprocal, source-available, or platform SDK
terms with the intended distribution model; do not infer compatibility from a
package's popularity.

See [NOTICE.md](../NOTICE.md) for distribution guidance and
[docs/compatibility.md](compatibility.md) for dependency-related support-floor
changes.
