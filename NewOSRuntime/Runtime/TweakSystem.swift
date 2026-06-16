import Foundation
import JavaScriptCore

enum SafeScriptRuntime {
    private final class UserScriptCapture {
        var messages: [String] = []
        var writes: [(String, String)] = []
    }
    static func run(_ script: String?, state: inout SKYOSState) -> [String] {
        guard let script, script.isEmpty == false else { return [] }
        var output: [String] = []
        for line in script.split(separator: "\n").map(String.init) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.isEmpty == false, trimmed.hasPrefix("#") == false else { continue }
            var runner = TerminalCommandRunner(
                filesystem: &state.filesystem,
                jailbreakProfile: state.jailbreakProfile,
                isRootSession: true
            )
            let result = runner.run(trimmed)
            state.filesystem = runner.filesystem
            output.append(result)
        }
        return output
    }

    static func runHook(tweak: SKYOSTweakManifest, hook: HookEvent, target: String, state: inout SKYOSState) -> [String] {
        guard let script = bundledScript(for: tweak), let context = JSContext() else {
            return []
        }
        var output: [String] = []
        context.exceptionHandler = { _, exception in
            if let exception {
                output.append("Script exception: \(exception.toString() ?? "unknown")")
            }
        }
        context.setObject(
            [
                "tweakID": tweak.id,
                "storage": tweak.storageNamespace,
                "permissions": tweak.permissions.map(\.rawValue)
            ],
            forKeyedSubscript: "SKYOSManifest" as NSString
        )
        context.evaluateScript(script)
        guard let function = context.objectForKeyedSubscript("onSKYOSHook"),
              function.isUndefined == false else {
            return output
        }
        let result = function.call(withArguments: [hook.rawValue, target])
        if let actions = result?.toArray() as? [String] {
            output.append(contentsOf: apply(actions: actions, tweak: tweak, state: &state))
        } else if let text = result?.toString(), text.isEmpty == false {
            output.append(text)
        }
        return output
    }

    static func runUserJavaScript(_ script: String, state: inout SKYOSState) -> String {
        guard let context = JSContext() else { return "JavaScript runtime unavailable." }
        let capture = UserScriptCapture()
        context.exceptionHandler = { _, exception in
            if let exception {
                capture.messages.append("Exception: \(exception.toString() ?? "unknown")")
            }
        }
        let write: @convention(block) (String, String) -> Void = { path, contents in
            guard path.hasPrefix("/var/mobile/SKYOSCode/") else {
                capture.messages.append("Blocked write outside /var/mobile/SKYOSCode")
                return
            }
            capture.writes.append((path, contents))
            capture.messages.append("Wrote \(path)")
        }
        let log: @convention(block) (String) -> Void = { message in
            capture.messages.append(message)
        }
        context.setObject(write, forKeyedSubscript: "skyosWrite" as NSString)
        context.setObject(log, forKeyedSubscript: "skyosLog" as NSString)
        let result = context.evaluateScript(script)
        if let value = result?.toString(), value != "undefined" {
            capture.messages.append(value)
        }
        for (path, contents) in capture.writes {
            state.filesystem.writeFile(path, contents: contents)
        }
        return capture.messages.isEmpty ? "Script completed." : capture.messages.joined(separator: "\n")
    }

    private static func bundledScript(for tweak: SKYOSTweakManifest) -> String? {
        let resourceName = tweak.id.replacingOccurrences(of: ".", with: "-")
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "js") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    private static func apply(actions: [String], tweak: SKYOSTweakManifest, state: inout SKYOSState) -> [String] {
        var output: [String] = []
        for action in actions {
            let parts = action.split(separator: ":", maxSplits: 2).map(String.init)
            guard parts.count == 3 else {
                output.append("Ignored unsupported action: \(action)")
                continue
            }
            switch parts[0] {
            case "write":
                let path = "/var/mobile/Library/SKYOSHooks/\(tweak.id)/\(parts[1])"
                state.filesystem.createDirectory("/var/mobile/Library/SKYOSHooks")
                state.filesystem.createDirectory("/var/mobile/Library/SKYOSHooks/\(tweak.id)")
                state.filesystem.writeFile(path, contents: parts[2])
                output.append("Wrote SKYOS hook value \(parts[1])")
            case "notify":
                state.notifications.insert(SKYOSNotification(title: tweak.name, message: parts[2]), at: 0)
                output.append("Posted SKYOS notification")
            default:
                output.append("Ignored unsupported action: \(action)")
            }
        }
        return output
    }
}

enum HookRegistry {
    static func invoke(_ hook: HookEvent, target: String, state: inout SKYOSState) {
        let tweaks = state.installedTweaks.filter { $0.hooks.contains(hook) }
        for tweak in tweaks {
            let scriptOutput = SafeScriptRuntime.runHook(tweak: tweak, hook: hook, target: target, state: &state)
            let result = scriptOutput.isEmpty
                ? "Handled \(hook.rawValue) for \(target) in SKYOS."
                : scriptOutput.joined(separator: "; ")
            state.hookInvocations.insert(
                HookInvocation(hook: hook, target: target, tweakID: tweak.id, result: result),
                at: 0
            )
        }
        state.hookInvocations = Array(state.hookInvocations.prefix(100))
    }
}

enum TargetResolver {
    static func canTarget(_ tweak: SKYOSTweakManifest, appID: SKYOSAppID) -> Bool {
        if appID == .settings {
            return tweak.targets.contains(.settings) || tweak.targets.contains(.apps)
        }
        return tweak.targets.contains(.apps) || tweak.targets.contains(.springBoard)
    }
}

enum TweakManager {
    static func installDemoTweak(for package: SimulatedRepoPackage, state: inout SKYOSState) {
        let hooks: [HookEvent]
        if package.id.contains("controlcenter") {
            hooks = [.onControlCenterOpen, .onStatusBarRender]
        } else if package.id.contains("lockglyph") {
            hooks = [.onStatusBarRender, .onNotificationPosted]
        } else if package.id.contains("carrier") || package.id.contains("status") {
            hooks = [.onStatusBarRender, .onPermissionRequest]
        } else if package.id.contains("cylinder") {
            hooks = [.onIconRender, .onAppLaunch]
        } else {
            hooks = [.onIconRender, .onSettingsOpen, .onNotificationPosted, .onAppLaunch]
        }
        let tweak = SKYOSTweakManifest(
            id: package.id,
            name: package.name,
            version: package.version,
            targets: [.springBoard, .settings, .apps],
            hooks: hooks,
            preferences: ["enabled": "true"],
            scriptName: "tweak.js",
            permissions: package.permissions,
            dependencies: package.dependencies,
            conflicts: package.conflicts,
            compatibility: package.compatibility,
            storageNamespace: "tweak.\(package.id)"
        )
        state.installedTweaks.removeAll { $0.id == tweak.id }
        state.installedTweaks.append(tweak)
        state.tweakSettings[tweak.id] = tweak.preferences
        state.filesystem.createDirectory("/Library/MobileSubstrate/DynamicLibraries")
        state.filesystem.writeFile(
            "/Library/MobileSubstrate/DynamicLibraries/\(tweak.id).skyostweak",
            contents: "SKYOS tweak manifest for \(tweak.name). No native code is loaded."
        )
    }

    static func removeTweak(id: String, state: inout SKYOSState) {
        state.installedTweaks.removeAll { $0.id == id }
        state.tweakSettings.removeValue(forKey: id)
        try? state.filesystem.remove("/Library/MobileSubstrate/DynamicLibraries/\(id).skyostweak")
    }
}

enum SKYOSAutoConversionEngine {
    static func installConvertedExtension(from report: DebInspectionReport, state: inout SKYOSState) -> String {
        guard report.skyosScan.rating == .autoConvertible || report.skyosScan.rating == .partialConversion else {
            return "No convertible SKYOS extension payload found."
        }

        let id = "com.liquidsky.skyos.converted.\((report.packageIdentifier ?? report.fileName).replacingOccurrences(of: ".", with: "-"))"
        let hooks = hooks(for: report.skyosScan)
        let extensionManifest = SKYOSTweakManifest(
            id: id,
            name: "\(report.name ?? report.fileName) Extension",
            version: report.version ?? "1.0",
            targets: [.springBoard, .settings, .apps, .filesystem],
            hooks: hooks,
            preferences: ["enabled": "true", "source": report.fileName],
            scriptName: "converted.js",
            permissions: [],
            dependencies: report.dependencies,
            conflicts: report.conflicts,
            compatibility: report.compatibility,
            storageNamespace: "converted.\(id)"
        )

        state.installedTweaks.removeAll { $0.id == id }
        state.installedTweaks.append(extensionManifest)
        state.tweakSettings[id] = extensionManifest.preferences
        state.filesystem.createDirectory("/Library/SKYOS/Extensions")
        state.filesystem.writeFile(
            "/Library/SKYOS/Extensions/\(id).json",
            contents: "Converted from \(report.fileName)\n\(report.skyosScan.conversionPlan.joined(separator: "\n"))"
        )
        return "Converted and installed \(extensionManifest.name)."
    }

    private static func hooks(for scan: SKYOSCompatibilityScan) -> [HookEvent] {
        var hooks: Set<HookEvent> = [.onBoot, .onSpringBoardRender, .onAppLaunch, .onFilesystemChange]
        if scan.detectedItems.contains("lock screen theme") {
            hooks.insert(.onLockScreenRender)
        }
        if scan.detectedItems.contains("control center module") {
            hooks.insert(.onControlCenterRender)
            hooks.insert(.onControlCenterOpen)
        }
        if scan.detectedItems.contains("theme") || scan.detectedItems.contains("assets") {
            hooks.insert(.onIconRender)
            hooks.insert(.onStatusBarRender)
        }
        if scan.detectedItems.contains("preference bundle") {
            hooks.insert(.onSettingsOpen)
        }
        return Array(hooks).sorted { $0.rawValue < $1.rawValue }
    }
}

enum SimulatedAPT {
    static func install(_ package: SimulatedRepoPackage, manager: String, state: inout SKYOSState) -> String {
        guard package.compatibility != .incompatible else {
            state.filesystem.writeFile(
                "/var/lib/dpkg/\(package.id).metadata",
                contents: "\(package.name) is metadata-only: \(package.compatibility.explanation)"
            )
            return "Marked \(package.name) incompatible. Metadata only; no payload activated."
        }

        let installedIDs = Set(state.installedPackages.map(\.id))
        let missing = package.dependencies.filter { installedIDs.contains($0) == false }
        let conflicts = package.conflicts.filter { installedIDs.contains($0) }
        guard missing.isEmpty else {
            return "Missing dependencies: \(missing.joined(separator: ", "))"
        }
        guard conflicts.isEmpty else {
            return "Conflicts with installed packages: \(conflicts.joined(separator: ", "))"
        }

        for asset in package.assets {
            if asset.hasSuffix("/") {
                state.filesystem.createDirectory(asset)
            } else {
                state.filesystem.writeFile(asset, contents: "Installed by \(manager): \(package.name)")
            }
        }

        _ = SafeScriptRuntime.run(package.postinstallScript, state: &state)
        state.installedPackages.removeAll { $0.id == package.id }
        state.installedPackages.append(
            SKYOSInstalledPackage(
                id: package.id,
                name: package.name,
                version: package.version,
                bundleIdentifier: package.id,
                entryPoint: "apt://\(package.id)",
                permissions: [],
                installedAt: Date(),
                dependencies: package.dependencies,
                conflicts: package.conflicts,
                manager: manager,
                assets: package.assets
            )
        )
        writeDpkgDatabase(state: &state)
        if package.activatesRuntimeExtension {
            TweakManager.installDemoTweak(for: package, state: &state)
        } else {
            state.installedTweaks.removeAll { $0.id == package.id }
            state.tweakSettings.removeValue(forKey: package.id)
        }
        if package.compatibility == .metadataOnly {
            return "Installed analysis package \(package.name). No Runtime Extension activated."
        }
        if package.compatibility == .partial {
            return "Installed usable SKYOS assets for \(package.name). Unsupported payloads: \(package.unsupportedPayloads.joined(separator: ", "))"
        }
        return "Installed \(package.name) into SKYOS Filesystem."
    }

    static func remove(packageID: String, state: inout SKYOSState) -> String {
        guard let package = state.installedPackages.first(where: { $0.id == packageID }) else {
            return "Package is not installed."
        }
        state.installedPackages.removeAll { $0.id == packageID }
        for asset in package.assets {
            try? state.filesystem.remove(asset)
        }
        TweakManager.removeTweak(id: packageID, state: &state)
        writeDpkgDatabase(state: &state)
        return "Removed \(package.name) from SKYOS Package Database."
    }

    static func writeDpkgDatabase(state: inout SKYOSState) {
        state.filesystem.createDirectory("/var/lib")
        state.filesystem.createDirectory("/var/lib/dpkg")
        let status = state.installedPackages
            .sorted { $0.id < $1.id }
            .map { "Package: \($0.id)\nName: \($0.name)\nVersion: \($0.version)\nStatus: install ok installed\nManager: \($0.manager)" }
            .joined(separator: "\n\n")
        state.filesystem.writeFile("/var/lib/dpkg/status", contents: status)
    }
}
