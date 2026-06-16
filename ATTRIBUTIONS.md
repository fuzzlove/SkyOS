# Attributions

SKYOS Runtime uses independently created UI, fixtures, and simulated data.

- Icons: SF Symbols through Apple platform APIs where available.
- Wallpapers: generated gradients and original SKYOS visual treatments.
- Sounds: none currently shipped.
- Demo package, tweak, IPA, and `.deb` fixtures: synthetic test data created for this project.
- Sileo: official Debian package metadata and permitted image resources may be reflected from `org.coolstar.sileo_2.5.1_iphoneos-arm64.deb` using `scripts/import_sileo_deb.sh`. Native Sileo binaries are not bundled or executed; SKYOS launches `SKYOSSileoRuntime` and routes package operations through the SKYOS sandbox backend.
- Zebra-compatible package client: SKYOS-native implementation. No upstream Zebra source, binaries, icons, or assets are bundled.
- Classic package manager: SKYOS-native implementation. No Cydia source, binaries, icons, branding assets, or proprietary artwork are bundled.

## Third-Party License Notices

See `LICENSES/` for package-manager compatibility notices. These notices document upstream references and current non-bundling status.

## IPSW Reference Policy

IPSWs may be used only as developer-provided research references for structure, naming, layout behavior, default app organization, Settings categories, filesystem layout, and visual inspiration.

Do not copy, extract, redistribute, embed, or ship Apple-owned assets from IPSWs, including icons, wallpapers, sounds, fonts, UI images, system binaries, private frameworks, plist databases, or proprietary strings/assets.

Use `scripts/design_reference_parser.py` only to produce observation reports. Do not commit IPSWs or extracted proprietary files.
