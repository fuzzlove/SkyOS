#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
URL="${1:-https://github.com/Italogc/iOS-Rare-Debs-iOS-2---XX.X.X-/raw/refs/heads/master/Zebra.ipa}"
OUT_DIR="$ROOT_DIR/NewOSRuntime/NewOSResources/PackageManagers/Zebra/Reflection"
WORK_DIR="$(mktemp -d /tmp/skyos_zebra_ipa_XXXXXX)"
IPA_PATH="$WORK_DIR/zebra.ipa"

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

mkdir -p "$OUT_DIR/icons"

echo "==> Downloading Zebra IPA"
curl -L "$URL" -o "$IPA_PATH"

echo "==> Extracting IPA as reference archive"
unzip -q "$IPA_PATH" -d "$WORK_DIR/ipa"

ZEBRA_APP="$(find "$WORK_DIR/ipa/Payload" -maxdepth 2 -name '*.app' -type d -print -quit)"
if [[ -z "$ZEBRA_APP" ]]; then
  echo "Could not locate Payload/*.app in Zebra IPA." >&2
  exit 1
fi

INFO_PLIST="$ZEBRA_APP/Info.plist"
if [[ ! -f "$INFO_PLIST" ]]; then
  echo "Zebra Info.plist is missing." >&2
  exit 1
fi

cp "$INFO_PLIST" "$OUT_DIR/Zebra-Info.plist"

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INFO_PLIST" 2>/dev/null || echo 'xyz.willy.Zebra')"
DISPLAY_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$INFO_PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$INFO_PLIST" 2>/dev/null || echo 'Zebra')"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST" 2>/dev/null || echo 'unknown')"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :MinimumOSVersion' "$INFO_PLIST" 2>/dev/null || echo 'unknown')"
EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$INFO_PLIST" 2>/dev/null || echo 'Zebra')"

ICON_REF=""
while IFS= read -r icon; do
  base="$(basename "$icon")"
  target="Zebra-$base"
  cp "$icon" "$OUT_DIR/icons/$target"
  if [[ -z "$ICON_REF" ]]; then
    ICON_REF="icons/$target"
  fi
done < <(find "$ZEBRA_APP" -maxdepth 2 -type f \( -iname '*icon*.png' -o -iname 'AppIcon*.png' -o -iname '*zebra*.png' \) | sort)

if [[ -z "$ICON_REF" ]]; then
  ICON_REF="SKYOS original Zebra-compatible icon"
fi

cat > "$OUT_DIR/ZebraReflection.json" <<JSON
{
  "appName": "$DISPLAY_NAME",
  "bundleIdentifier": "$BUNDLE_ID",
  "version": "$VERSION",
  "iconReference": "$ICON_REF",
  "supportedArchitectures": ["metadata-only", "SKYOS Runtime"],
  "sourceArtifactPath": "/SKYOSResources/PackageManagers/Zebra/Reflection",
  "nativeExecutable": "$EXECUTABLE",
  "minimumOSVersion": "$MIN_OS",
  "executionPolicy": "Reflected metadata and resources only. Native Zebra executable is not bundled or executed; SKYOS package operations remain sandboxed.",
  "installPolicy": "All installs are routed through SKYOS Package Backend into the SKYOS filesystem only."
}
JSON

cat > "$OUT_DIR/ZebraReflection-README.md" <<'MD'
# Zebra Reflection

This directory contains metadata and permitted image resources extracted from a user-provided Zebra IPA for SKYOS presentation.

SKYOS does not bundle or execute the native Zebra Mach-O executable. Package operations remain contained inside SKYOS.
MD

if find "$OUT_DIR" -type f \( -name '*.dylib' -o -name '*.framework' -o -name 'Zebra' -o -name 'Assets.car' \) | grep -q .; then
  echo "Blocked native or compiled asset copied into reflection directory." >&2
  exit 1
fi

echo "Zebra reflection imported to $OUT_DIR"
