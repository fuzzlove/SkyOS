#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
URL="${1:-https://github.com/Sileo/Sileo/releases/download/2.5.1/org.coolstar.sileo_2.5.1_iphoneos-arm64.deb}"
OUT_DIR="$ROOT_DIR/NewOSRuntime/NewOSResources/PackageManagers/Sileo/Reflection"
WORK_DIR="$(mktemp -d /tmp/skyos_sileo_deb_XXXXXX)"
DEB_PATH="$WORK_DIR/sileo.deb"

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

mkdir -p "$OUT_DIR/icons"

echo "==> Downloading Sileo .deb"
curl -L "$URL" -o "$DEB_PATH"

echo "==> Extracting Debian archive"
(
  cd "$WORK_DIR"
  ar -x "$DEB_PATH"
)

CONTROL_ARCHIVE="$(find "$WORK_DIR" -maxdepth 1 -name 'control.tar*' -print -quit)"
DATA_ARCHIVE="$(find "$WORK_DIR" -maxdepth 1 -name 'data.tar*' -print -quit)"

if [[ -z "$CONTROL_ARCHIVE" || -z "$DATA_ARCHIVE" ]]; then
  echo "Sileo .deb is missing control.tar.* or data.tar.*" >&2
  exit 1
fi

mkdir -p "$WORK_DIR/control" "$WORK_DIR/data"
tar -xf "$CONTROL_ARCHIVE" -C "$WORK_DIR/control"
tar -xf "$DATA_ARCHIVE" -C "$WORK_DIR/data"

SILEO_APP="$(find "$WORK_DIR/data" -path '*/Applications/Sileo.app' -type d -print -quit)"
if [[ -z "$SILEO_APP" ]]; then
  echo "Could not locate Applications/Sileo.app in data payload." >&2
  exit 1
fi

INFO_PLIST="$SILEO_APP/Info.plist"
if [[ ! -f "$INFO_PLIST" ]]; then
  echo "Sileo.app Info.plist is missing." >&2
  exit 1
fi

echo "==> Writing reflected metadata"
cp "$INFO_PLIST" "$OUT_DIR/Sileo-Info.plist"

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INFO_PLIST" 2>/dev/null || echo 'org.coolstar.sileo')"
DISPLAY_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$INFO_PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$INFO_PLIST" 2>/dev/null || echo 'Sileo')"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST" 2>/dev/null || echo '2.5.1')"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$INFO_PLIST" 2>/dev/null || echo 'unknown')"
EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$INFO_PLIST" 2>/dev/null || echo 'Sileo')"

ICON_REF=""
while IFS= read -r icon; do
  base="$(basename "$icon")"
  target="Sileo-$base"
  cp "$icon" "$OUT_DIR/icons/$target"
  if [[ -z "$ICON_REF" ]]; then
    ICON_REF="icons/$target"
  fi
done < <(find "$SILEO_APP" -maxdepth 2 -type f \( -iname '*icon*.png' -o -iname 'AppIcon*.png' -o -iname '*sileo*.png' \) | sort)

if [[ -z "$ICON_REF" ]]; then
  ICON_REF="SKYOS original Sileo-compatible icon"
fi

cat > "$OUT_DIR/SileoReflection.json" <<JSON
{
  "appName": "Sileo",
  "bundleIdentifier": "$BUNDLE_ID",
  "version": "$VERSION",
  "iconReference": "$ICON_REF",
  "supportedArchitectures": ["arm64", "SKYOS Runtime"],
  "sourceArtifactPath": "/SKYOSResources/PackageManagers/Sileo/Reflection",
  "nativeExecutable": "$EXECUTABLE",
  "minimumOSVersion": "$MIN_OS",
  "executionPolicy": "Reflected metadata and resources only. Native Sileo executable is not bundled or executed; SKYOSSileoRuntime handles launch and package operations.",
  "installPolicy": "All installs are routed through SKYOS Package Backend into the SKYOS filesystem only."
}
JSON

if [[ -f "$WORK_DIR/control/control" ]]; then
  cp "$WORK_DIR/control/control" "$OUT_DIR/deb-control.txt"
fi

cat > "$OUT_DIR/SileoReflection-README.md" <<'MD'
# Sileo Reflection

This directory contains metadata and permitted image resources extracted from the official Sileo Debian package for SKYOS presentation.

SKYOS does not bundle or execute the native Sileo Mach-O executable. Tapping Sileo launches `SKYOSSileoRuntime`, and package operations are performed by the SKYOS sandbox backend only.
MD

echo "==> Verifying no native executable payload was copied"
if find "$OUT_DIR" -type f \( -name '*.dylib' -o -name '*.framework' -o -name 'Sileo' -o -name 'Assets.car' \) | grep -q .; then
  echo "Blocked native or compiled asset copied into reflection directory." >&2
  exit 1
fi

echo "Sileo reflection imported to $OUT_DIR"
