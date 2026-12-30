# OpenGlucose for Mac

Use an Apple Silicon Mac. We recommend macOS 13 or later. The app targets
macOS 11, but a bundled native asset targets macOS 13. Compatibility with
macOS 11 and 12 is unverified. The app is
ad-hoc signed. Apple has not notarized it. Gatekeeper can block the download.
Keep your Mac’s security settings enabled. Do not use OpenGlucose for
diagnosis, dosing, treatment, emergency monitoring, or other medical decisions.

## Upgrade from OpenGlucose Preview

Quit the old app with **Command-Q** before installing **OpenGlucose.app**.
Start the new app from Applications. Both names use the same sandbox and
sensor selection. Keep only one copy running. Once you have checked your
history, you can move the old app bundle to the Trash. Keep the app data.

## Verified in the repository

- Flutter builds one Apple-silicon `arm64` application bundle. Every bundled
  Mach-O must contain an `arm64` slice before the Mac package is created.
- The release sandbox permits the camera for the optional package scan,
  Bluetooth and outgoing connections for
  optional cloud AI. It has no network server entitlement.
- Release startup sets `flutter_blue_plus` logging to `none` before storage or
  BLE work and stops startup if that setting fails.
- The Mac package is bound to one source commit, contains the MIT license,
  dependency notice material, build metadata, and a separate SHA-256 file.
- CI verifies the ad-hoc signature and rejects `get-task-allow` in the release
  app.
- The ad-hoc app has no Keychain access group. It cannot save an API key
  between launches.

The locked `flutter_blue_plus` Darwin implementation exposes CoreBluetooth
scan, connect, service discovery, characteristic read/write, and notification
operations on macOS. A platform build proves only that these operations compile
and link.

## Physical test coverage

On 14 December 2026, a check with one Mac and one AiDEX sensor on build 30
confirmed that the saved session reconnected, missing history appeared, and
fresh live readings advanced. The menu bar displayed a current reading.
This check does not establish general firmware compatibility. Broader
verification still needs to cover the following cases.

- a verified `x86_64` native-assets build and real Intel launch before any
  Intel-compatible artifact or universal label;
- discovery with a named Mac model, macOS version, sensor model, and firmware;
- first pairing and the system authorization prompt;
- encrypted vendor handshake, live notifications, and history sync;
- confirmed unpairing, Bluetooth cleanup and history sync on a second device;
- disconnect, app restart, reconnect, stale-data, and out-of-range recovery;
- sleep, wake, display lock, and long-running session behavior; and
- local-state recovery and deletion on a real Mac user account.

In **Settings → Current sensor**, **Disconnect** stops live updates and
automatic reconnection. Your pairing and saved history stay on this Mac.
[**Unpair sensor**](images/sensor-unpair-actions.png) is experimental.
It sends one confirmed request to a supported sensor and disconnects.
Check which pairings the sensor will remove before you confirm.
The Darwin plugin does not expose bond state or removal for the Mac itself.

After the sensor accepts and disconnects, open **System Settings → Bluetooth**.
If the sensor is still paired, forget it there. On the new device, select
**Find my sensor**, check the package label and select **Connect**. The new
device syncs readings still on the sensor. If the response is unknown, do
not retry or forget the pairing. Follow the recovery message in OpenGlucose.

## Data and platform limits

Restricted sensor state stays in the app's sandboxed Application Support
container. Backup exclusion is not verified on macOS, so the user must review
the Mac's Time Machine and other backup policy. Apple Health export, iOS Live
Activities, Android live notifications, and mobile background behavior are not
macOS capabilities.

The disk image contains an ad-hoc-signed app without Developer ID signing
or notarization. Do not disable system security or remove quarantine attributes.
The 0.1.7 release decision applies only to build 31. Future public packages
require Developer ID signing and notarization or a new release decision.

## Optional cloud AI

Cloud AI is off at launch. In the main app, open **Settings → AI & models
→ Custom cloud provider** and turn on **Enable cloud AI**. Enter the HTTPS
URL of a provider you trust, the model and your API key. Keep credentials
out of the URL and model fields. The app can remember those settings.

Review the warning before accepting the key. OpenGlucose keeps the key in
memory for this session only. **Save provider** sends nothing.
**Test connection** asks before sending your key, model and a fixed
prompt with no health data to an OpenAI-compatible service.
To share statistics, choose **Generate summary** and check the provider address
before you confirm. The provider receives your key for authentication and
a 24-hour glucose summary. Individual readings and note text stay on the
Mac. The provider's retention policy applies to the information it receives.

Choose **Remove key**, turn off cloud AI, or quit with **Command-Q**
to clear the session key. Closing the window leaves the app running in the
menu bar. Removing the key does not revoke it with the provider.

![Mac session key confirmation with a masked example key](images/glance-ai-session.png)

## Build, launch and verify

From a clean checkout on the pinned macOS toolchain:

```sh
make bootstrap
make run-macos
make test-macos-native
```

`make run-macos` opens the release bundle at
`openhealth/build/macos/Build/Products/Release/OpenGlucose.app`.
Use `make build-macos` for a build without opening the app.

On first launch, choose **Explore sample data** to open the in-memory sample
dashboard. Go back to return to the welcome screen. **Continue to OpenGlucose**
completes setup and opens the app. Subsequent launches use the usual home screen.

![Earlier Mac welcome screen showing both first-run actions](images/macos-welcome.png)

The screenshot shows the earlier welcome text. Build 31 updates the sensor
compatibility notice and keeps both actions.

### Use the menu bar

Click the menu-bar item to show a compact panel. Click outside it to
dismiss it. Choose **Open app** to show the full window, including
after closing or minimizing it. Choose **Quit** or press **Command-Q** to quit.

The [panel](images/glance-menu.png) shows reading age and, when available,
direction and change. The chart covers the hour ending at the reading time.
Gaps stay empty. A short session can have a reading without a trace.

The item shows a current sensor reading in the selected unit on your unlocked
desktop. Anyone viewing that display or a screen share can see it. The number
is labeled **Adjusted** when a display calibration is applied. A dash replaces
the number when there is no eligible reading, including during warmup, after a
disconnect, or ten minutes after the last reading. The sample dashboard cannot
populate the menu bar.

Both the native test command and Xcode’s **Product > Test** launch **OpenGlucose
Launch Tests** and wait for the welcome screen’s **Continue to OpenGlucose**
button. This test app runs only under XCTest and uses its own sandbox. For
sensor sessions, open **OpenGlucose** from Applications.

### Reconnect after time away

Leave OpenGlucose open and bring the saved sensor back within Bluetooth range
of the Mac. From 0.1.8, the app waits 3, 6, 12 and 24 seconds between attempts
after a temporary connection failure. It then checks every five minutes for
the saved sensor, even with the window closed. Choose **Try again** to retry
sooner. Bluetooth permission and pairing errors need your attention.
After the link returns, check that a fresh reading appears and that
**History** fills the gap
with records the sensor retained. These are separate checks. A menu-bar dash
can remain until the app receives an eligible current reading.

If the app shows a Bluetooth permission error, allow OpenGlucose in
**System Settings > Privacy & Security > Bluetooth**, then use **Try again**.
For a routine reconnect, keep the existing sensor selection and pairing.

### Install a locally built disk image

From a clean, committed checkout, run `make package-macos`. The command prints
the paths to the DMG, ZIP and their checksums under `openhealth/build/macos/`.
Open the DMG, drag **OpenGlucose** to **Applications**, and eject the
disk image. The packager verifies the app signature and checks the contents of
the read-only mounted image. The app and disk image include
`THIRD-PARTY-NOTICES.txt`. It contains the FlutterBluePlus license, which has
separate terms for commercial use, and the notices for the bundled components.
These packages use ad-hoc signing.

The `macOS Preview` workflow builds and packages pull requests but uploads a
downloadable workflow artifact only after a manual run against an existing
strict `vMAJOR.MINOR.PATCH` tag. It has read-only repository permissions and
cannot create or modify a GitHub Release.
