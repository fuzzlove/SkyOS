# SKYOS Runtime

SKYOS is a persistent iOS-inspired contained operating environment designed for customization, research, package management, extension development, and safe experimentation.

SKYOS is vphone-cli inspired in product shape: it feels like a mini VM that boots into a complete modern iOS-style research userland. Internally, it is a sandboxed SwiftUI runtime inside a normal iOS app, not an iOS hypervisor.

SKYOS does not virtualize iOS, boot IPSWs, run imported IPA binaries, perform host-level jailbreaks, execute native Mach-O payloads from IPA/DEB packages, inject into host processes, modify host SpringBoard, use private APIs, bypass code signing, or access host root.

## Product Model

- SKYOS Environment: the full-screen secondary-device workspace.
- SKYOS Runtime: the SwiftUI/runtime container that persists state.
- SKYOS Image: exported/imported environment image.
- SKYOS Root: mounted contained RootFS.
- SKYOS Packages: package ecosystem shown in SKYOS Sileo, SKYOS Zebra, SKYOS Cydia, and SKYOS Store.
- SKYOS Extensions: safe JavaScript/Lua/WASM-oriented runtime modules.
- SKYOS Services: contained services managed by SKYOS Service Manager.

## Portable Runtime Architecture

SKYOS is modeled after the user experience and workflow of vphone-cli, but it is implemented as a portable contained userland runtime. It does not depend on Apple Silicon, PCC, `Virtualization.framework`, vphone-cli binaries, an iOS kernel boot chain, Apple hypervisor APIs, or Apple private APIs.

The portable runtime contract is:

- Host abstraction layer: exposes only safe host capabilities such as storage, optional network listener support, clipboard/file bridges, and official permission bridges.
- Boot lifecycle manager: boots a SKYOS Image, mounts the SKYOS RootFS, loads settings, starts enabled SKYOS Services, and restores the previous session.
- Filesystem manager: maps `/`, `/var`, `/usr`, `/etc`, `/Applications`, and package paths into the SKYOS Filesystem, never the host filesystem.
- Package manager: provides Procursus-compatible repository metadata, package resolution, DEB extraction, compatibility scanning, dpkg status, and Sileo/apt/dpkg workflows.
- Service manager: registers and starts contained services such as OpenSSH wrappers, records logs, and exposes recovery controls.
- User manager: maintains SKYOS-only `mobile` and `root` users, credentials, shell identity, and root permissions inside the environment.
- Terminal subsystem: runs a bash-style SKYOS shell against the virtual filesystem and shared package backend.
- Snapshot manager: creates checkpoints, rollback points, clones, and exported SKYOS Images.

Host targets should use the same runtime model:

| Host | Runtime behavior |
| --- | --- |
| iOS app | SwiftUI full-screen environment, official permission bridges, in-app SSH Console fallback, no host process execution. |
| Intel macOS | Native SKYOS host adapter with local workspace storage and optional external service listeners. |
| Apple Silicon macOS | Same portable host adapter as Intel; no dependency on Apple hypervisor or iOS virtualization. |
| Linux | Native workspace, package metadata handling, terminal, services, snapshots, and SSH Console. |
| Windows | Future host adapter using the same SKYOS Image, filesystem, package, user, service, and terminal contracts. |

Procursus compatibility is a userland compatibility layer. SKYOS can read package metadata, unpack DEB archives, classify native payloads, install compatible files into the SKYOS Filesystem, register service wrappers, and update the SKYOS dpkg database. Unsupported native iOS binaries, dylibs, launch daemons, and substrate payloads are never executed on the host.

“Native” in SKYOS means native to the SKYOS Runtime: Sileo, apt, dpkg, services, terminal commands, Runtime Extensions, and safe script tools operate against the SKYOS Image and Filesystem. iOS Mach-O dylibs, MobileSubstrate tweaks, Procursus launch daemons, and device-specific service binaries are treated as device-only native payloads unless they can be converted into SKYOS Extensions or service wrappers.

For Procursus-style OpenSSH, SKYOS installs wrapper-provided commands:

- Provides: `ssh`, `sshd`, `sftp-server`
- Implemented by: `skyos-openssh-wrapper`
- Host-compatible dependencies: `libssl3`/`libssl`, `zlib`, `bash`, `coreutils`, `apt`, `dpkg`
- Device-only native payloads: `libiosexec1`, Procursus `launchctl`, iOS-specific daemons, Mach-O service binaries

## Compatibility Runtime

SKYOS can import IPA, DEB, and TrollStore-style packages for research and conversion.

Supported workflow:

- Import IPA or TrollStore-style app bundle into the IPA Library.
- Analyze bundle ID, display name, version, minimum OS, device family, Info.plist metadata, entitlements, URL schemes, icons/assets, privacy strings, frameworks, and Mach-O metadata.
- Add imported IPA entries to the SKYOS desktop as App Tiles. App Tiles open metadata, export/share workflows, or supported installer handoff prompts; they do not execute native IPA binaries.
- Import DEB packages.
- Scan themes, assets, preference bundles, widgets, scripts, dylibs, frameworks, entitlements, launch metadata, and configuration files.
- Rate packages as Native SKYOS Compatible, Auto Convertible, Partial Conversion, Analysis Only, or Unsupported.
- Convert supported assets into SKYOS Themes, Animation Extensions, Lock Screen Extensions, Control Center Extensions, Settings Modules, or Runtime Extensions.

Unsupported payloads remain research artifacts. Native dylibs, MobileSubstrate/ElleKit/Substitute injection, kernel hooks, host process hooks, and unsigned native execution are not activated.

IPA Library boundaries:

- Import status is shown as `Imported to Library`, not installed.
- SKYOS does not bypass Apple code signing, app install limits, SIP/TCC, or platform sandboxing.
- SKYOS does not request, collect, or store Apple ID credentials, passwords, or 2FA codes.
- Signing and installation must be handled by a user-selected trusted tool or a supported device-specific handoff flow.
- If no supported installer is available, SKYOS reports that it can catalog the IPA and display it in the workspace but cannot install or run it from inside SKYOS.

## Research Toolkit

The beta ships with a preinstalled SKYOS Security Research Toolkit:

- Terminal, Files, SKYOS Sileo, SKYOS Zebra, SKYOS Cydia, SKYOS Store.
- SKYOS Service Manager, Permission Bridge Manager, Snapshot Manager, Diagnostics.
- IPA Analyzer, DEB Analyzer, Plist Viewer, Entitlements Viewer, Mach-O Metadata Viewer, URL Scheme Inspector, Filesystem Diff Viewer, Log Viewer.
- Contained CLI-style commands: ssh, ssh-keygen, scp, sftp, curl, wget, git metadata client, tar, unzip, zip, grep, sed, awk, find, strings, file, lipo/otool-style metadata viewers, plutil, jq, sqlite viewer, tcpdump-style packet log viewer, nmap-style local network inspector, apt/dpkg, whoami/id/su/sudo.

OpenSSH is preinstalled as a SKYOS-contained service and disabled by default. If enabled, it exposes only the SKYOS Filesystem and records activity in SKYOS Diagnostics. Stock iOS networking limitations may require using the in-app SSH Console instead of an external listening server.

## Package Manager Licensing

SKYOS reflects official Sileo Debian package metadata and permitted icon resources through `scripts/import_sileo_deb.sh`. The native Sileo executable is not bundled or executed; tapping Sileo launches `SKYOSSileoRuntime`, which routes all package operations through the SKYOS sandbox backend.

Upstream source integration may be added only when license obligations and attribution are preserved. Package-manager notices live in `LICENSES/`.

The optional classic package-manager view uses original SKYOS assets and does not bundle Cydia branding or proprietary artwork.

## Permission Model

Real device features go through `PermissionBridge.swift` and official iOS APIs. Permissions are requested only when a SKYOS feature needs them. Runtime Extensions may request permission bridges only if declared and allowed.

Safety disclosure is intentionally concentrated in About, Privacy, and Diagnostics: SKYOS is contained and does not modify host iOS.

## Asset References

IPSWs and host system assets may be used only as local research references for structure, naming, layout behavior, default app organization, Settings categories, filesystem layout, and visual inspiration.

Do not copy, extract, redistribute, embed, or ship Apple-owned assets from IPSWs. Use custom SKYOS assets, SF Symbols where legally allowed, and original wallpapers/icons/sounds. Keep asset sources in `ATTRIBUTIONS.md`.

`scripts/audit_assets.sh` blocks common IPSW/private-framework/compiled-asset drops and unauthorized package-manager app bundles from the SKYOS resource bundle.

## Verification Matrix

| Feature | Automated/manual check |
| --- | --- |
| SKYOS RootFS | SKYOS Root creates `/Applications`, `/Library/MobileSubstrate`, `/var/lib/dpkg`, `/etc/apt`, `/var/jb`, and `/private/preboot/.../jb` inside the contained filesystem. |
| Package managers | Install/remove packages in SKYOS Sileo/Zebra/Cydia and inspect `/var/lib/dpkg/status`. |
| Compatibility Runtime | Import DEB/IPA fixtures, inspect ratings, conversion plans, entitlements, URL schemes, and wrapper reports. |
| Runtime Extensions | Install a compatible package and verify SpringBoard/Lock Screen/Control Center hooks visibly affect SKYOS. |
| Permission Bridge | Deny/allow a bridge request and inspect Privacy Report and Logs. |
| Services | Open SKYOS Service Manager, enable/disable OpenSSH or runtime services, inspect service logs. |
| Snapshots | Create a SKYOS Image checkpoint, rollback, export/import `.skyosbundle`, and verify state returns. |
| Persistence | Force close and relaunch; SKYOS restores the same image, packages, extensions, files, services, and windows. |

## Build SKYOS-Beta.ipa

Unsigned local beta artifact:

```sh
xcodebuild build -project NewOSRuntime.xcodeproj -scheme SKYOS-Beta -configuration Release -destination 'generic/platform=iOS' -derivedDataPath ./DerivedDataBetaUnsigned CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=
```

Signed sideloadable export requires an Apple team:

```sh
DEVELOPMENT_TEAM=YOURTEAMID EXPORT_METHOD=development ./scripts/build_beta_ipa.sh
```

Expected outputs:

- `dist/SKYOS-Beta.ipa`
- `dist/SKYOS-Beta.ipa.sha256`
- `dist/INSTALL_NOTES.md`

Bundle identifier namespace is reserved as:

- `com.liquidsky.skyos`
- `com.liquidsky.skyos.tests`
- `com.liquidsky.skyos.widgets`
- `com.liquidsky.skyos.extensions`
