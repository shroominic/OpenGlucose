#!/bin/sh
set -eu

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_tool() {
  command -v "$1" >/dev/null 2>&1 || die "$1 is required"
}

require_file() {
  [ -f "$1" ] || die "required macOS bundle file is missing: $1"
}

require_directory() {
  [ -d "$1" ] || die "required macOS bundle directory is missing: $1"
}

[ "$#" -eq 5 ] || die \
  'usage: package-macos-preview.sh APP_PATH OUTPUT_DIR VERSION SOURCE_COMMIT SOURCE_REF'

app_input=$1
output_input=$2
version_record=$3
source_commit=$4
source_ref=$5
repo_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)

require_tool codesign
require_tool ditto
require_tool diskutil
require_tool file
require_tool git
require_tool grep
require_tool hdiutil
require_tool link
require_tool lipo
require_tool shasum

printf '%s\n' "$version_record" |
  grep -Eq '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\+(0|[1-9][0-9]*)$' ||
  die "version must be strict MAJOR.MINOR.PATCH+BUILD: $version_record"
printf '%s\n' "$source_commit" | grep -Eq '^[0-9a-f]{40}$' ||
  die "source commit must be a full lowercase SHA-1: $source_commit"

case "$source_ref" in
  "local:$source_commit"|"ci:$source_commit") ;;
  refs/tags/v*)
    app_version=${version_record%%+*}
    [ "$source_ref" = "refs/tags/v$app_version" ] ||
      die "source tag does not match app version: $source_ref"
    ;;
  *) die "source ref must identify the exact checkout commit or a strict version tag" ;;
esac

actual_source_commit=$(git -C "$repo_root" rev-parse HEAD)
[ "$actual_source_commit" = "$source_commit" ] ||
  die "source commit does not match the checkout: $actual_source_commit"
[ -z "$(git -C "$repo_root" status --porcelain --untracked-files=normal)" ] ||
  die 'source checkout is not clean; refusing to package unreviewed bytes'

app_parent=$(CDPATH='' cd -- "$(dirname -- "$app_input")" && pwd)
app_path="$app_parent/$(basename -- "$app_input")"
require_directory "$app_path"
[ "$(basename -- "$app_path")" = 'OpenGlucose.app' ] ||
  die "unexpected application bundle name: $(basename -- "$app_path")"

info_plist="$app_path/Contents/Info.plist"
executable="$app_path/Contents/MacOS/OpenGlucose"
notices="$app_path/Contents/Frameworks/App.framework/Resources/flutter_assets/NOTICES.Z"
ble_framework="$app_path/Contents/Frameworks/flutter_blue_plus_darwin.framework"
require_file "$info_plist"
require_file "$executable"
require_file "$notices"
supplement="$app_path/Contents/Resources/THIRD-PARTY-NOTICES.txt"
cmp "$repo_root/openhealth/macos/Runner/THIRD-PARTY-NOTICES.txt" "$supplement" ||
  die 'bundled third-party notices differ from the reviewed inventory'
require_directory "$ble_framework"

plist_read() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$info_plist"
}

[ "$(plist_read CFBundleDisplayName)" = OpenGlucose ] ||
  die 'unexpected Mac display name'
[ "$(plist_read CFBundleName)" = OpenGlucose ] ||
  die 'unexpected Mac bundle name'
[ "$(plist_read CFBundleExecutable)" = OpenGlucose ] ||
  die 'unexpected Mac executable name'
[ "$(plist_read CFBundleIconFile)" = AppIcon ] ||
  die 'unexpected Mac icon name'
require_file "$app_path/Contents/Resources/AppIcon.icns"
bundle_identifier=$(plist_read CFBundleIdentifier)
bundle_version=$(plist_read CFBundleShortVersionString)
bundle_build=$(plist_read CFBundleVersion)
bluetooth_purpose=$(plist_read NSBluetoothAlwaysUsageDescription)
camera_purpose=$(plist_read NSCameraUsageDescription)
[ "$bundle_identifier" = 'com.openglucose.app.macos.preview' ] ||
  die "unexpected bundle identifier: $bundle_identifier"
[ "$bundle_version+$bundle_build" = "$version_record" ] ||
  die "bundle version $bundle_version+$bundle_build does not match $version_record"
[ -n "$bluetooth_purpose" ] || die 'Bluetooth usage description is empty'
[ -n "$camera_purpose" ] || die 'Camera usage description is empty'

archs=$(lipo -archs "$executable")
[ "$archs" = arm64 ] ||
  die "Mac executable must be arm64-only; found: $archs"

temporary_root=$(mktemp -d "${TMPDIR:-/tmp}/openglucose-macos-preview.XXXXXX")
mount_point="$temporary_root/mounted"
pending=
published=false
cleanup() {
  status=$?
  trap - EXIT HUP INT TERM
  if [ -d "$mount_point" ] &&
    [ "$(stat -f %d "$mount_point")" != "$(stat -f %d "$temporary_root")" ]; then
    # Only detach the image at this invocation's private mount point.
    if ! hdiutil detach "$mount_point" || [ -d "$mount_point/OpenGlucose.app" ]; then
      hdiutil detach -force "$mount_point" || {
        printf 'Could not detach Mac image at %s\n' "$mount_point" >&2
        exit 1
      }
    fi
  fi
  if [ -n "$pending" ]; then
    if [ "$published" = false ]; then
      for name in "$archive_name" "$archive_name.sha256" "$dmg_name" "$dmg_name.sha256"; do
        # Roll back only hard links this invocation created.
        if [ "$pending/$name" -ef "$output_dir/$name" ]; then
          rm -f -- "$output_dir/$name"
        fi
      done
    fi
    rm -rf -- "$pending"
  fi
  rm -rf -- "$temporary_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

macho_failures="$temporary_root/macho-architecture-failures.txt"
: >"$macho_failures"
find "$app_path" -type f -exec sh -c '
  report=$1
  shift
  for candidate do
    description=$(file -b "$candidate") || {
      printf "could not inspect %s\n" "$candidate" >>"$report"
      continue
    }
    case "$description" in
      *Mach-O*)
        candidate_archs=$(lipo -archs "$candidate") || {
          printf "could not read architectures for %s\n" "$candidate" >>"$report"
          continue
        }
        case " $candidate_archs " in
          *" arm64 "*) ;;
          *) printf "missing arm64: %s (%s)\n" "$candidate" "$candidate_archs" >>"$report" ;;
        esac
        ;;
    esac
  done
' sh "$macho_failures" {} +
if [ -s "$macho_failures" ]; then
  sed -n '1,80p' "$macho_failures" >&2
  die 'every bundled Mach-O must contain an arm64 slice'
fi

codesign --verify --deep --strict "$app_path"
signature_details=$(codesign -dv --verbose=4 "$app_path" 2>&1)
printf '%s\n' "$signature_details" | grep -Fq 'Signature=adhoc' ||
  die 'Mac bundle is not ad-hoc signed'

entitlements="$temporary_root/entitlements.plist"
codesign -d --entitlements :- "$app_path" >"$entitlements" 2>/dev/null
entitlement_read() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$entitlements" 2>/dev/null
}
[ "$(entitlement_read com.apple.security.app-sandbox)" = true ] ||
  die 'app sandbox entitlement is missing'
[ "$(entitlement_read com.apple.security.device.bluetooth)" = true ] ||
  die 'Bluetooth entitlement is missing'
[ "$(entitlement_read com.apple.security.device.camera)" = true ] ||
  die 'Camera entitlement is missing for package QR scanning'
[ "$(entitlement_read com.apple.security.network.client)" = true ] ||
  die 'outgoing-network entitlement is missing for optional cloud AI'
for forbidden in com.apple.security.network.server com.apple.security.cs.allow-jit \
  keychain-access-groups com.apple.security.get-task-allow; do
  if entitlement_read "$forbidden" >/dev/null 2>&1; then
    die "release app must not contain $forbidden"
  fi
done

mkdir -p "$output_input"
output_dir=$(CDPATH='' cd -- "$output_input" && pwd)
safe_version=$(printf '%s' "$version_record" | tr '+' '-')
archive_name="openglucose-$safe_version-macos-arm64.zip"
dmg_name="${archive_name%.zip}.dmg"
for name in "$archive_name" "$archive_name.sha256" "$dmg_name" "$dmg_name.sha256"; do
  if [ -e "$output_dir/$name" ] || [ -L "$output_dir/$name" ]; then
    die "refusing to replace existing output: $output_dir/$name"
  fi
done
pending=$(mktemp -d "$output_dir/.openglucose-package.XXXXXX")

stage="$temporary_root/OpenGlucose-macOS"
mkdir "$stage"
ditto "$app_path" "$stage/OpenGlucose.app"
cp "$repo_root/LICENSE" "$stage/LICENSE"
cp "$repo_root/NOTICE.md" "$stage/NOTICE.md"
cp "$supplement" "$stage/THIRD-PARTY-NOTICES.txt"
cp "$repo_root/docs/macos-preview.md" "$stage/README-macOS.md"
mkdir "$stage/images"
guide_images='images/macos-welcome.png images/glance-ai-session.png images/glance-menu.png images/sensor-unpair-actions.png'
for image in $guide_images; do
  cp "$repo_root/docs/$image" "$stage/images/"
done
cat >"$stage/BUILD-INFO.txt" <<EOF
OpenGlucose for macOS
App version: $version_record
Source commit: $source_commit
Source ref: $source_ref
Architectures: arm64
Signing: ad-hoc; not Developer ID signed or notarized
Physical macOS/AiDEX verification: limited to one setup (see README-macOS.md)
Distribution: Apple Silicon only. Gatekeeper may block this app.
EOF

forbidden_files=$(find "$stage" -type f \( \
  -name '*.p8' -o -name '*.p12' -o -name '*.pem' -o -name '*.key' -o \
  -name '*.mobileprovision' -o -name '*.jks' -o -name '*.keystore' \
  \) -print)
[ -z "$forbidden_files" ] || die 'staged app contains signing or credential material'
codesign --verify --deep --strict "$stage/OpenGlucose.app"

# Keep the existing ZIP layout. Finder's installation shortcut belongs to the DMG.
ditto -c -k --keepParent --sequesterRsrc "$stage" "$pending/$archive_name"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -format UDZO -fs HFS+ -volname 'OpenGlucose' \
  -srcfolder "$stage" "$pending/$dmg_name"
hdiutil verify -quiet "$pending/$dmg_name"
mkdir "$mount_point"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount_point" \
  "$pending/$dmg_name"
diskutil info -plist "$mount_point" >"$temporary_root/mounted.plist"
[ "$(/usr/libexec/PlistBuddy -c 'Print :WritableVolume' "$temporary_root/mounted.plist")" = false ] ||
  die 'Mac disk image must mount read-only'
[ "$(readlink "$mount_point/Applications")" = /Applications ] ||
  die 'Mac disk image must include the Applications shortcut'
for name in LICENSE NOTICE.md THIRD-PARTY-NOTICES.txt README-macOS.md BUILD-INFO.txt $guide_images; do
  cmp "$stage/$name" "$mount_point/$name" || die "Mac disk image changed $name"
done
mounted_app="$mount_point/OpenGlucose.app"
codesign --verify --deep --strict "$mounted_app"
source_hash=$(printf '%s\n' "$signature_details" | sed -n 's/^CDHash=//p')
mounted_signature=$(codesign -dv --verbose=4 "$mounted_app" 2>&1)
mounted_hash=$(printf '%s\n' "$mounted_signature" | sed -n 's/^CDHash=//p')
[ -n "$source_hash" ] && [ "$source_hash" = "$mounted_hash" ] ||
  die 'Mac disk image must contain the verified app signature'
hdiutil detach -quiet "$mount_point"

(
  cd "$pending"
  for name in "$archive_name" "$dmg_name"; do
    shasum -a 256 "$name" >"$name.sha256"
  done
)
archive_sha256=$(awk '{print $1}' "$pending/$archive_name.sha256")
dmg_sha256=$(awk '{print $1}' "$pending/$dmg_name.sha256")
# Publish completed files without replacing concurrent or pre-existing output.
for name in "$archive_name" "$archive_name.sha256" "$dmg_name" "$dmg_name.sha256"; do
  link "$pending/$name" "$output_dir/$name"
done

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    printf 'archive=%s\n' "$output_dir/$archive_name"
    printf 'checksum=%s\n' "$output_dir/$archive_name.sha256"
    printf 'sha256=%s\n' "$archive_sha256"
    printf 'dmg=%s\n' "$output_dir/$dmg_name"
    printf 'dmg_checksum=%s\n' "$output_dir/$dmg_name.sha256"
    printf 'dmg_sha256=%s\n' "$dmg_sha256"
  } >>"$GITHUB_OUTPUT"
fi

published=true
printf 'Created %s\nSHA-256 %s\n' "$output_dir/$archive_name" "$archive_sha256"
printf 'Created %s\nSHA-256 %s\n' "$output_dir/$dmg_name" "$dmg_sha256"
