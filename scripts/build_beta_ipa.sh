#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
ARCHIVE_PATH="$DIST_DIR/SKYOS-Beta.xcarchive"
EXPORT_DIR="$DIST_DIR/export"
EXPORT_OPTIONS="$DIST_DIR/ExportOptions.plist"
IPA_PATH="$DIST_DIR/SKYOS-Beta.ipa"
NOTES_PATH="$DIST_DIR/INSTALL_NOTES.md"
CHECKSUM_PATH="$DIST_DIR/SKYOS-Beta.ipa.sha256"

SCHEME="${SCHEME:-SKYOS-Beta}"
CONFIGURATION="${CONFIGURATION:-Release}"
EXPORT_METHOD="${EXPORT_METHOD:-development}"
TEAM_ID="${DEVELOPMENT_TEAM:-}"

if [[ -z "$TEAM_ID" ]]; then
  cat >&2 <<'MSG'
DEVELOPMENT_TEAM is required to produce a sideloadable IPA.

Example:
  DEVELOPMENT_TEAM=YOURTEAMID EXPORT_METHOD=development ./scripts/build_beta_ipa.sh

Use EXPORT_METHOD=ad-hoc with an ad-hoc provisioning profile, or development
for direct device testing with a development profile.
MSG
  exit 2
fi

mkdir -p "$DIST_DIR"
rm -rf "$ARCHIVE_PATH" "$EXPORT_DIR" "$IPA_PATH" "$CHECKSUM_PATH" "$EXPORT_OPTIONS"

cat > "$EXPORT_OPTIONS" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>${EXPORT_METHOD}</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>stripSwiftSymbols</key>
  <true/>
  <key>compileBitcode</key>
  <false/>
PLIST

if [[ -n "$TEAM_ID" ]]; then
cat >> "$EXPORT_OPTIONS" <<PLIST
  <key>teamID</key>
  <string>${TEAM_ID}</string>
PLIST
fi

cat >> "$EXPORT_OPTIONS" <<PLIST
</dict>
</plist>
PLIST

echo "==> Validating beta bundle"
"$ROOT_DIR/scripts/validate_beta_bundle.sh"

echo "==> Cleaning"
xcodebuild clean \
  -project "$ROOT_DIR/NewOSRuntime.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION"

echo "==> Archiving"
xcodebuild archive \
  -project "$ROOT_DIR/NewOSRuntime.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE_PATH" \
  DEVELOPMENT_TEAM="$TEAM_ID"

echo "==> Exporting IPA"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE_PATH" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$EXPORT_OPTIONS"

FOUND_IPA="$(find "$EXPORT_DIR" -name '*.ipa' -print -quit)"
if [[ -z "$FOUND_IPA" ]]; then
  echo "No IPA found in export output." >&2
  exit 1
fi
mv "$FOUND_IPA" "$IPA_PATH"

shasum -a 256 "$IPA_PATH" > "$CHECKSUM_PATH"
"$ROOT_DIR/scripts/validate_beta_bundle.sh" "$IPA_PATH"
"$ROOT_DIR/scripts/validate_ipa_identity.sh" "$IPA_PATH"

cat > "$NOTES_PATH" <<'NOTES'
# SKYOS-Beta.ipa Install Notes

SKYOS is a persistent contained iOS-inspired userland environment that behaves like a secondary device living inside your primary device.
It can communicate with host device features only through user-approved iOS permission APIs.

Bundle identifier: `com.liquidsky.skyos`

## Sideload Options

- AltStore: add the IPA from Files or Finder, then refresh with your Apple ID.
- Sideloadly: drag `SKYOS-Beta.ipa`, choose the target device, sign, and install.
- Apple Configurator: add the IPA to a supervised/test device if your signing profile allows it.
- Xcode: open the project, select the `SKYOS-Beta` scheme, choose your device, and run.

## Beta Checklist

1. Launch on a real device.
2. Boot SKYOS.
3. Open Sileo.
4. Install a sample SKYOS extension.
5. Respring SKYOS.
6. Confirm SKYOS SpringBoard changes.
7. Import and analyze an IPA research item.
8. Use camera/photos/files permission bridge.
9. Create a checkpoint.
10. Force close app.
11. Reopen and verify the workspace restored.
12. Reset environment.
NOTES

echo "IPA: $IPA_PATH"
echo "Checksum: $CHECKSUM_PATH"
echo "Install notes: $NOTES_PATH"
