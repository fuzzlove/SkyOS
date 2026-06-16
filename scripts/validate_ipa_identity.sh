#!/usr/bin/env bash
set -euo pipefail

IPA_PATH="${1:-dist/SKYOS-Beta.ipa}"
EXPECTED_ID="com.liquidsky.skyos"

if [[ ! -f "$IPA_PATH" ]]; then
  echo "IPA not found: $IPA_PATH" >&2
  exit 1
fi

WORK_DIR="$(mktemp -d /tmp/skyos_ipa_identity_XXXXXX)"
trap 'rm -rf "$WORK_DIR"' EXIT

unzip -q "$IPA_PATH" -d "$WORK_DIR"

APP_PATH="$(find "$WORK_DIR/Payload" -maxdepth 1 -name '*.app' -type d -print -quit)"
if [[ -z "$APP_PATH" ]]; then
  echo "No Payload/*.app found in IPA." >&2
  exit 1
fi

INFO_PLIST="$APP_PATH/Info.plist"
if [[ ! -f "$INFO_PLIST" ]]; then
  echo "Missing app Info.plist." >&2
  exit 1
fi

BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw -o - "$INFO_PLIST" 2>/dev/null || true)"
EXECUTABLE="$(plutil -extract CFBundleExecutable raw -o - "$INFO_PLIST" 2>/dev/null || true)"
PACKAGE_TYPE="$(plutil -extract CFBundlePackageType raw -o - "$INFO_PLIST" 2>/dev/null || true)"

if [[ -z "$BUNDLE_ID" ]]; then
  echo "CFBundleIdentifier is missing or empty." >&2
  exit 1
fi

if [[ "$BUNDLE_ID" != "$EXPECTED_ID" ]]; then
  echo "CFBundleIdentifier mismatch: expected $EXPECTED_ID, got $BUNDLE_ID" >&2
  exit 1
fi

if [[ "$BUNDLE_ID" == *'$('* ]]; then
  echo "CFBundleIdentifier contains unresolved build setting: $BUNDLE_ID" >&2
  exit 1
fi

if [[ -z "$EXECUTABLE" ]]; then
  echo "CFBundleExecutable is missing or empty." >&2
  exit 1
fi

if [[ ! -f "$APP_PATH/$EXECUTABLE" ]]; then
  echo "CFBundleExecutable file does not exist: $EXECUTABLE" >&2
  exit 1
fi

if [[ "$PACKAGE_TYPE" != "APPL" ]]; then
  echo "CFBundlePackageType mismatch: expected APPL, got ${PACKAGE_TYPE:-empty}" >&2
  exit 1
fi

echo "IPA identity validation passed: $BUNDLE_ID"
