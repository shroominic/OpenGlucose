# App Store review preparation for 1.0.0

**Hold submission.** The release owner must clear these items for the
exact distribution archive. A developer installation, TestFlight review
or earlier exception does not establish production readiness.

## Review notes draft

OpenGlucose displays readings from compatible external Bluetooth sensors.
The phone does not measure glucose. Users can compare their history with
activities and inspect rises. The reference band is customizable. A rise
is an observation and can have many causes. The optional eating window
uses an estimate that the user can correct. Do not use this app for
diagnosis, medication, treatment or emergencies.

No account is required. Finish onboarding, leave the sensor disconnected
and tap **Explore sample data** on the sensor search screen. Check
**Now**, change the chart time range and inspect a rise. Then open
**Trends** and **Log**. The sample dashboard uses simulated data and
cannot test sensor interaction or Apple Health. Return to the device
dashboard for real integrations. The app remains usable without an AI
provider or health permissions.

In **Settings → Apple Health**, choose a group or an individual item.
Read access is optional. Glucose writes use separate consent. In
**Settings → Privacy & data**, open **Privacy policy**. In the sensor
export preview, adding activities is optional for each CSV. Apple Health
rows use the Files picker for a personal copy. Cloud AI is off by default
and excludes Apple Health records. A user must choose a provider and
confirm the summary before transmission. **Test connection** uses a separate
confirmation and a fixed message with no health data. The local deletion
control explains scope and requires explicit confirmation. On iOS it runs
on the next cold launch.

## Candidate links after integration

Verify that these public pages load without authentication and match the
submitted archive before entering them in App Store Connect.

- [Privacy policy](https://github.com/shroominic/OpenGlucose/blob/main/openhealth/assets/privacy-policy.txt)
- [Help and private reporting options](https://github.com/shroominic/OpenGlucose/blob/main/SUPPORT.md)

## Device evidence for build 48

Use only disposable test records and a non-critical sensor. Record build,
platform, pass or fail and remaining limitations. Keep the operator's active
pairing, private recordings, identifiers and health data out of the evidence.

- [ ] Verify a fresh reading after warmup, reconnect and restart on iPhone.
      Check rejected samples, archived history and a gap across reconnection.
- [ ] Reconnect an already-bonded Android sensor after restarting the app
      and after loss of app state. Check the selected device and live history.
- [ ] Cancel a transfer and verify all pairings remain. On test hardware,
      transfer from Android and from Apple to a second phone. Verify new
      pairing, old-device cleanup and history. Unpair may affect all pairings.
- [ ] Test permissions, rotation, a code already in view, a photo, conflicting
      codes and an off-center Data Matrix. Verify NFC handoff on Android.
- [ ] Check VoiceOver and TalkBack with large text in setup, chart modes,
      the rise inspector, Trends, export, consent and deletion. Check locked
      background delivery and the app switcher with an active session.
- [ ] Rehearse [local erasure](data-recovery.md#erasure), interrupted cleanup
      and a fresh start without any restored data. Verify the provider key,
      native background state, watch, notifications and temporary shares.

## Evidence and decisions still required

1. **Verify hardware and sample quality.** Demonstrate setup, current
   readings, gaps, restart and recovery with the shipping app and supported
   sensor revisions. A successful connection or a filled chart cannot
   validate live data. Keep unrecognized sample flags excluded. Investigate
   the remaining case of a connected sensor sending unverified samples.
   Compare with manufacturer evidence and document supported formats,
   clocks, units, limitations and any accuracy claims. See
   [Apple guideline 1.4.1](https://developer.apple.com/app-store/review/guidelines/#physical-harm)
   and the [rise and fasting rules](../architecture/fasting-evidence.md).
2. **Supply a hardware video.** Film the physical iPhone pairing and
   interacting with the hardware. A screen recording alone is insufficient.
   Use a consented test setup with no personal history, device identifiers
   or secrets visible. Provide the video and any needed access instructions
   privately in App Review. See [Apple's review instructions](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/).
3. **Establish eligibility.** Confirm the submitting legal entity, sensor
   interoperability rights, licensing and any required regulatory evidence.
   Include activation and bond removal in the assessment. Removing a bond
   can affect all pairings. Check [Apple guidelines 5.1.1 and 5.2](https://developer.apple.com/app-store/review/guidelines/#privacy).
   For a qualifying Health & Fitness or Medical listing in the US, UK or EEA,
   provide the [regulated medical device status](https://developer.apple.com/news/?id=nyqbfz1y)
   and required supporting details in App Store Connect. Have the owner
   assess the actual features and intended use before choosing a status.
4. **Approve privacy disclosures.** Publish a working privacy policy URL
   consistent with the [in-app policy](../../openhealth/assets/privacy-policy.txt).
   Confirm the operator, retention and deletion procedure, support URL,
   private contact and App Privacy answers. Verify any AI provider's
   retention, training and data-use terms. Check SDK manifests and the
   archive privacy report, including required-reason APIs. Test revocation,
   interrupted exports, protected storage, app switcher and lock screen.
5. **Review personal exports.** The app suggests a local Files destination.
   The system picker can still expose cloud providers. Assess that path
   under [guideline 5.1.3](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research)
   and [the developer agreement, section 3.3.3](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/).
   If the distribution policy cannot cover it, exclude Apple Health rows
   from that build and update the preview and privacy copy together. Keep
   manual Log and sensor exports available. Do not change functionality
   based on reviewer identity.
6. **Validate the distribution build.** Follow the [release checklist](../releases.md)
   and resolve the expired physical-test exception. Run the platform check
   on the extracted app, verify signatures, entitlements, privacy policy,
   release settings and the absence of demo or diagnostic build flags.
   Record the Account Holder's encryption decision for this build, owner
   approval, review contact, territory, store metadata, representative
   screenshots and [rollback plan](release-rollback.md). Keep the last
   approved release available and use a forward update to protect existing
   installations.
