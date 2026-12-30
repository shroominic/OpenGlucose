# Third-party notices

OpenGlucose source is licensed under the [MIT License](LICENSE). That license
applies only to material owned by OpenGlucose contributors.

The application and packages depend on Flutter, Dart packages, CocoaPods,
Android libraries, and operating-system frameworks that retain their own
copyrights, licenses, and notice requirements. The MIT License does not
relicense those components. A distributor is responsible for preserving every
applicable third-party notice in source and binary distributions.

Before publishing an artifact:

1. resolve dependencies from the committed manifests and application
   lockfiles;
2. generate or inspect the license inventory for that exact resolved graph;
3. review packages whose license is missing, nonstandard, reciprocal, or
   incompatible with the intended distribution;
4. include required copyright and attribution text in the distributed app or
   accompanying material; and
5. retain the inventory with the source commit and release evidence.

See [docs/dependencies.md](docs/dependencies.md) for the repository's dependency
review and update policy.

OpenGlucose is independent community software. Product and company names may
be trademarks of their respective owners. References to sensor vendors or
platforms describe interoperability and do not imply endorsement, affiliation,
or a license to vendor branding or proprietary materials.

## Android and Wear OS companion

The Android phone build includes the AndroidX Health Connect client, Kotlin
coroutines and Guava. Preserve their Apache 2.0 licenses and notices with
the [resolved runtime inventory](docs/dependencies.md#android-chart-access).

The phone and watch use Google Play services for Wearables 20.0.1 and the
Play services Base, Basement and Tasks libraries. Google publishes these
components under the [Android Software Development Kit License](https://developer.android.com/studio/terms.html).
Review the applicable SDK terms and preserve the required third-party
attributions in each distribution.

The watch uses AndroidX Watch Face Complications 1.3.0 (data source, data
and complications) and ProtoLayout 1.0.0 (expression, expression pipeline
and proto) from the Android Open Source Project. Include the
[Apache License, Version 2.0](https://www.apache.org/licenses/LICENSE-2.0)
and retain applicable upstream copyright and NOTICE text. See the
[Wear OS dependency review](docs/dependencies.md#wear-os-complication)
for the resolved versions and audit scope.
