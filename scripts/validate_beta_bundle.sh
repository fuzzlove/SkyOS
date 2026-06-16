#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RES="$ROOT_DIR/NewOSRuntime/NewOSResources"
BRAND="$ROOT_DIR/Branding/SKYOS"
APPICON="$BRAND/exports/xcode/AppIcon.appiconset"
IPA_PATH="${1:-}"

"$ROOT_DIR/scripts/audit_assets.sh"

required_paths=(
  "$RES/Assets/Icons/SKYOSIconAssets.json"
  "$RES/Assets/Icons/settings.newosicon"
  "$RES/Assets/Icons/files.newosicon"
  "$RES/Assets/Icons/terminal.newosicon"
  "$RES/Assets/Icons/camera.newosicon"
  "$RES/Assets/Icons/photos.newosicon"
  "$RES/Assets/Icons/notes.newosicon"
  "$RES/Assets/UI/layouts.newosui"
  "$RES/Assets/Sounds/startup.newossound"
  "$RES/FakeRoot/Templates/SKYOSRootfulTemplate.json"
  "$RES/FakeRoot/Templates/SKYOSRootlessTemplate.json"
  "$APPICON/Contents.json"
  "$APPICON/Icon-1024.png"
  "$APPICON/Icon-60@3x.png"
  "$ROOT_DIR/NewOSRuntime/AppIcon60x60@3x.png"
  "$ROOT_DIR/NewOSRuntime/SKYOSBrandMark.png"
  "$BRAND/README.md"
  "$BRAND/masters/skyos-icon-master.svg"
  "$BRAND/skyos-icon-primary-1024.png"
  "$BRAND/skyos-icon-monochrome-1024.png"
  "$BRAND/skyos-icon-dark-1024.png"
  "$BRAND/exports/splash/skyos-splash-mark-1024.png"
  "$BRAND/exports/macos/SKYOS-iconset/icon_512x512@2x.png"
  "$BRAND/exports/favicons/favicon-32.png"
)

for path in "${required_paths[@]}"; do
  if [[ ! -e "$path" ]]; then
    echo "Missing beta resource: $path" >&2
    exit 1
  fi
done

removed_paths=(
  "$RES/Repos"
  "$RES/PackageManagers"
  "$RES/Assets/Icons/sileo.newosicon"
  "$RES/Assets/Icons/zebra.newosicon"
  "$RES/Assets/Icons/trollstore.newosicon"
  "$RES/Assets/Icons/cydia.newosicon"
)

for path in "${removed_paths[@]}"; do
  if [[ -e "$path" ]]; then
    echo "Removed package-manager resource is still present: $path" >&2
    exit 1
  fi
done

python3 - "$RES/Assets/Icons/SKYOSIconAssets.json" <<'PY'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as handle:
    manifest = json.load(handle)
if int(manifest.get("sourceSize", 0)) < 1024:
    raise SystemExit("Icon System v2 source quality must be at least 1024x1024")
icons = manifest.get("icons", [])
first_page = [icon for icon in icons if icon.get("firstPage")]
fallbacks = [icon["displayName"] for icon in first_page if icon.get("fallback")]
if fallbacks:
    raise SystemExit("First-page icons using fallback artwork: " + ", ".join(fallbacks))
if len(fallbacks) / max(len(first_page), 1) > 0.10:
    raise SystemExit("More than 10% of first-page icons use fallback artwork")
names = {icon.get("displayName"): icon for icon in icons}
for removed in ("Sileo", "Zebra", "TrollStore", "Cydia"):
    if removed in names:
        raise SystemExit(f"{removed} icon must not ship in daily-driver SKYOS")
required_first_page = {"Settings", "Files", "Photos", "Camera", "Notes", "Safari", "Terminal"}
missing = sorted(required_first_page - {icon.get("displayName") for icon in first_page})
if missing:
    raise SystemExit("Missing first-page icon assets: " + ", ".join(missing))
PY

if [[ -n "$IPA_PATH" ]]; then
  if [[ ! -f "$IPA_PATH" ]]; then
    echo "IPA does not exist: $IPA_PATH" >&2
    exit 1
  fi
  size=$(stat -f%z "$IPA_PATH")
  minimum=$((25 * 1024 * 1024))
  if (( size < minimum )); then
    echo "Beta IPA is under 25MB: $size bytes" >&2
    exit 1
  fi
fi

echo "SKYOS beta bundle validation passed."
