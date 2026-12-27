#!/usr/bin/env bash
# After make bootstrap, set OPENGLUCOSE_REPLAY_CSV to newline-separated local
# paths outside the checkout. Never put exports or paths in build arguments.
set +x
set -euo pipefail
umask 077
inputs=${OPENGLUCOSE_REPLAY_CSV-}
unset OPENGLUCOSE_REPLAY_CSV
if [[ ${1-} != --build-only && -z "$inputs" ]]; then
  echo 'Select local exports with OPENGLUCOSE_REPLAY_CSV first.' >&2
  exit 1
fi

# Use a disposable build tree and a different sandbox from the installed app.
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/openhealth/tool"
ln -s "$PWD/../packages" "$work/packages"
git ls-files -z -- assets lib macos ios/Runner/SensorQRChannel.swift l10n.yaml pubspec.lock pubspec.yaml |
  tar -cf - --null -T - | tar -xf - -C "$work/openhealth"
cp tool/export_replay.dart tool/replay_dashboard.dart "$work/openhealth/tool/"
cd "$work/openhealth"
id=com.openglucose.local.replay
printf '\nPRODUCT_BUNDLE_IDENTIFIER = %s\n' "$id" >> macos/Runner/Configs/AppInfo.xcconfig
for capability in device.bluetooth device.camera network.client; do
  /usr/libexec/PlistBuddy -c "Delete :com.apple.security.$capability" macos/Runner/Release.entitlements
done
flutter pub get --offline --enforce-lockfile >/dev/null
flutter build macos --release --no-pub --target=tool/replay_dashboard.dart
app=build/macos/Build/Products/Release/OpenGlucose.app
codesign --verify --strict --deep "$app"
[[ $(plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist") == "$id" ]]
codesign -d --entitlements :- "$app" > "$work/permissions.plist" 2>/dev/null
[[ $(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.app-sandbox' "$work/permissions.plist") == true ]]
[[ ${1-} != --build-only ]] || exit 0

# Only the explicitly launched process gets the CSV stream. Suppress file
# system messages and runtime diagnostics that could contain private data.
send_exports() {
  while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    [[ -f "$file" && -r "$file" ]] || return 1
    cat < "$file"
    printf '\0'
  done <<< "$inputs"
}
if ! send_exports 2>/dev/null |
  OPENGLUCOSE_REPLAY_STDIN=1 "$app/Contents/MacOS/OpenGlucose" >/dev/null 2>&1; then
  echo 'Unable to replay the selected exports.' >&2
  exit 1
fi
