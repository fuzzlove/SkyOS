#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_RES="$ROOT_DIR/NewOSRuntime/NewOSResources"

if [[ ! -d "$APP_RES" ]]; then
  echo "Resource directory not found: $APP_RES" >&2
  exit 1
fi

blocked_name_patterns=(
  "Assets.car"
  "SpringBoard"
  "MobileIcons"
  "AppleLogo"
  "DefaultWallpaper"
  "PrivateFrameworks"
  "System/Library/PrivateFrameworks"
  "Sileo.app"
  "Zebra.app"
  "Cydia.app"
)

blocked_extensions=(
  "ipsw"
  "dmg"
  "dyld"
  "framework"
  "dylib"
  "car"
)

while IFS= read -r path; do
  name="$(basename "$path")"
  lower_name="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"
  extension="${lower_name##*.}"

  for pattern in "${blocked_name_patterns[@]}"; do
    if [[ "$path" == *"$pattern"* ]]; then
      echo "Blocked asset path: $path" >&2
      exit 1
    fi
  done

  for blocked in "${blocked_extensions[@]}"; do
    if [[ "$extension" == "$blocked" ]]; then
      echo "Blocked asset extension .$blocked: $path" >&2
      exit 1
    fi
  done
done < <(find "$APP_RES" -type f -o -type d)

echo "SKYOS asset audit passed."
