import Foundation

struct SKYOSPackageManifest: Codable, Equatable {
    var identifier: String
    var name: String
    var version: String
    var entryPoint: String
    var permissions: [SKYOSPermission]
}

enum SKYOSPackageError: Error {
    case missingManifest
    case invalidManifest
}

enum SKYOSPackageManager {
    static func installPackage(from directory: URL, into state: inout SKYOSState) throws {
        let manifestURL = directory.appendingPathComponent("manifest.json")
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            throw SKYOSPackageError.missingManifest
        }
        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(SKYOSPackageManifest.self, from: data)
        guard manifest.identifier.isEmpty == false else {
            throw SKYOSPackageError.invalidManifest
        }

        let package = SKYOSInstalledPackage(
            id: manifest.identifier,
            name: manifest.name,
            version: manifest.version,
            bundleIdentifier: manifest.identifier,
            entryPoint: manifest.entryPoint,
            permissions: manifest.permissions,
            installedAt: Date()
        )
        state.installedPackages.removeAll { $0.id == package.id }
        state.installedPackages.append(package)
        state.manifests.removeAll { $0.id == package.id }
        state.manifests.append(
            SKYOSAppManifest(
                id: package.id,
                name: package.name,
                entryPoint: package.entryPoint,
                permissions: package.permissions,
                storageNamespace: "user.\(package.id)",
                isUserInstalled: true
            )
        )
        state.filesystem.createDirectory("/Applications/\(package.name).skyosapp")
        state.filesystem.writeFile("/Applications/\(package.name).skyosapp/manifest.json", contents: String(data: data, encoding: .utf8) ?? "{}")
    }
}

enum SileoIconResolver {
    static func iconReference(from report: IPAInspectionReport) -> String? {
        report.iconNames.first
    }

    static var fallbackIconReference: String {
        "SKYOS original Sileo-compatible icon"
    }
}

struct SKYOSInstallPipelineResult {
    var status: String
    var log: String
    var requiresRespring: Bool
}

extension SimulatedRepoPackage {
    var controlMetadata: String {
        [
            "Package: \(id)",
            "Name: \(name)",
            "Version: \(version)",
            "Architecture: \(architecture ?? "skyos")",
            provides?.isEmpty == false ? "Provides: \(provides?.joined(separator: ", ") ?? "")" : nil,
            implementedBy.map { "Implemented-By: \($0)" }
        ].compactMap { $0 }.joined(separator: "\n")
    }

    var activatesRuntimeExtension: Bool {
        guard compatibility == .compatible || compatibility == .partial || compatibility == .bridged else {
            return false
        }
        return assets.contains { path in
            path.localizedCaseInsensitiveContains("/Library/SKYOSExtensions")
                || path.localizedCaseInsensitiveContains("/Library/Themes")
                || path.localizedCaseInsensitiveContains("/Library/ControlCenter")
                || path.localizedCaseInsensitiveContains("/Library/StatusBar")
                || path.localizedCaseInsensitiveContains("/Library/LockScreen")
                || path.localizedCaseInsensitiveContains("/Library/SpringBoard")
                || path.localizedCaseInsensitiveContains("/Library/SnowBoard")
                || path.localizedCaseInsensitiveContains(".skyostweak")
        }
    }

    var isProcursusToolOrService: Bool {
        id.hasPrefix("org.procursus.")
            || assets.contains { path in
                path.hasPrefix("/usr/bin")
                    || path.hasPrefix("/usr/sbin")
                    || path.hasPrefix("/usr/lib")
                    || path.hasPrefix("/usr/libexec")
                    || path.hasPrefix("/bin")
                    || path.localizedCaseInsensitiveContains("LaunchDaemon")
                    || path.localizedCaseInsensitiveContains("/var/skyos/services")
            }
    }
}

enum SileoMetadataImporter {
    static func metadata(from report: IPAInspectionReport) -> SileoWrapperMetadata {
        var summary: [String: String] = [:]
        summary["CFBundleIdentifier"] = report.bundleIdentifier ?? "Unavailable"
        summary["CFBundleDisplayName"] = report.displayName ?? "Sileo"
        summary["MinimumOSVersion"] = report.minimumOSVersion ?? "Unknown"
        summary["Version"] = report.version ?? "Unknown"

        return SileoWrapperMetadata(
            appName: "Sileo",
            bundleIdentifier: report.bundleIdentifier ?? "sileo.reference",
            version: report.version ?? "Imported Reference",
            iconReference: SileoIconResolver.iconReference(from: report),
            supportedArchitectures: report.machOArchitectures.isEmpty ? ["metadata-only"] : report.machOArchitectures,
            infoPlistSummary: summary,
            importedAt: Date(),
            sourceArtifactPath: report.artifactPath ?? "/Applications/\(report.fileName)"
        )
    }
}

enum SKYOSRepoManager {
    static func refresh(manager: String, state: inout SKYOSState) -> String {
        let count = state.repos.reduce(0) { $0 + $1.packages.count }
        state.filesystem.createDirectory("/var/log")
        state.filesystem.createDirectory("/var/cache/apt")
        for repo in state.repos {
            state.filesystem.writeFile("/var/cache/apt/\(repo.id)-Release", contents: repo.release)
            state.filesystem.writeFile("/var/cache/apt/\(repo.id)-Packages", contents: SKYOSPackageIndexParser.serializePackages(repo.packages))
        }
        state.filesystem.writeFile(
            "/var/log/sileo-refresh.log",
            contents: "\(manager) refreshed \(state.repos.count) sources and \(count) SKYOS packages."
        )
        return "Refreshed \(state.repos.count) sources. \(count) packages available."
    }

    static func parsePackagesIndex(_ contents: String) -> [SimulatedRepoPackage] {
        SKYOSPackageIndexParser.parsePackagesIndex(contents)
    }
}

enum SKYOSPackageIndexParser {
    static func parsePackagesIndex(_ contents: String) -> [SimulatedRepoPackage] {
        contents.components(separatedBy: "\n\n").compactMap { stanza in
            var fields: [String: String] = [:]
            var currentKey: String?
            for line in stanza.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
                if line.hasPrefix(" "), let key = currentKey {
                    fields[key, default: ""] += "\n" + line.trimmingCharacters(in: .whitespaces)
                } else if let separator = line.firstIndex(of: ":") {
                    let key = String(line[..<separator])
                    let value = String(line[line.index(after: separator)...]).trimmingCharacters(in: .whitespaces)
                    fields[key] = value
                    currentKey = key
                }
            }
            guard let id = fields["Package"] else { return nil }
            return SimulatedRepoPackage(
                id: id,
                name: fields["Name"] ?? id,
                version: fields["Version"] ?? "0",
                description: fields["Description"] ?? "",
                architecture: fields["Architecture"],
                maintainer: fields["Maintainer"],
                author: fields["Author"],
                section: fields["Section"],
                dependencies: splitControlList(fields["Depends"]),
                conflicts: splitControlList(fields["Conflicts"]),
                replaces: splitControlList(fields["Replaces"]),
                provides: splitControlList(fields["Provides"]),
                implementedBy: fields["Implemented-By"],
                filename: fields["Filename"],
                size: fields["Size"].flatMap(Int.init),
                sha256: fields["SHA256"],
                md5sum: fields["MD5sum"],
                icon: fields["Icon"],
                depiction: fields["Depiction"],
                sileoDepiction: fields["SileoDepiction"],
                assets: ["/var/mobile/Packages/\(id)"],
                postinstallScript: nil,
                preremoveScript: nil,
                permissions: [],
                compatibility: .metadataOnly,
                unsupportedPayloads: []
            )
        }
    }

    static func serializePackages(_ packages: [SimulatedRepoPackage]) -> String {
        packages.map { package in
            [
                "Package: \(package.id)",
                "Name: \(package.name)",
                "Version: \(package.version)",
                "Architecture: \(package.architecture ?? "skyos")",
                "Description: \(package.description)",
                "Maintainer: \(package.maintainer ?? "SKYOS")",
                "Section: \(package.section ?? "Tweaks")",
                package.dependencies.isEmpty ? nil : "Depends: \(package.dependencies.joined(separator: ", "))",
                package.conflicts.isEmpty ? nil : "Conflicts: \(package.conflicts.joined(separator: ", "))",
                package.replaces?.isEmpty == false ? "Replaces: \(package.replaces?.joined(separator: ", ") ?? "")" : nil,
                package.provides?.isEmpty == false ? "Provides: \(package.provides?.joined(separator: ", ") ?? "")" : nil,
                package.implementedBy.map { "Implemented-By: \($0)" },
                package.filename.map { "Filename: \($0)" },
                package.size.map { "Size: \($0)" },
                package.sha256.map { "SHA256: \($0)" },
                package.md5sum.map { "MD5sum: \($0)" },
                package.icon.map { "Icon: \($0)" },
                package.depiction.map { "Depiction: \($0)" },
                package.sileoDepiction.map { "SileoDepiction: \($0)" }
            ].compactMap { $0 }.joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    private static func splitControlList(_ value: String?) -> [String] {
        guard let value, value.isEmpty == false else { return [] }
        return value.split(separator: ",").map {
            String($0).trimmingCharacters(in: .whitespaces)
                .components(separatedBy: " ")
                .first ?? ""
        }.filter { $0.isEmpty == false }
    }
}

enum SKYOSPackageResolver {
    static func resolve(_ package: SimulatedRepoPackage, state: SKYOSState) -> String? {
        let installedIDs = Set(state.installedPackages.map(\.id))
        let missing = package.dependencies.filter { installedIDs.contains($0) == false }
        if missing.isEmpty == false {
            return "Missing dependencies: \(missing.joined(separator: ", "))"
        }
        let conflicts = package.conflicts.filter { installedIDs.contains($0) }
        if conflicts.isEmpty == false {
            return "Conflicts with installed packages: \(conflicts.joined(separator: ", "))"
        }
        return nil
    }

    static func dependencyPackages(for package: SimulatedRepoPackage, state: SKYOSState) -> [SimulatedRepoPackage] {
        let installedIDs = Set(state.installedPackages.map(\.id))
        return package.dependencies.compactMap { dependencyID in
            guard installedIDs.contains(dependencyID) == false else { return nil }
            return state.repos.flatMap(\.packages).first { $0.id == dependencyID }
        }
    }
}

enum SKYOSDownloadManager {
    static func download(_ package: SimulatedRepoPackage, state: inout SKYOSState) -> String {
        state.filesystem.createDirectory("/var/cache")
        state.filesystem.createDirectory("/var/cache/apt")
        state.filesystem.createDirectory("/var/cache/apt/archives")
        let path = "/var/cache/apt/archives/\(package.id)_\(package.version).deb"
        state.filesystem.writeFile(path, contents: "Sileo cached package artifact for \(package.name).")
        return path
    }
}

enum SKYOSDebUnpacker {
    static func unpack(_ package: SimulatedRepoPackage, archivePath: String, state: inout SKYOSState) -> String {
        SKYOSDebArchiveExtractor.extract(package, archivePath: archivePath, state: &state)
    }
}

enum SKYOSDebArchiveExtractor {
    static func extract(_ package: SimulatedRepoPackage, archivePath: String, state: inout SKYOSState) -> String {
        state.filesystem.createDirectory("/var/skyos")
        state.filesystem.createDirectory("/var/skyos/staging")
        let stagingPath = "/var/skyos/staging/\(package.id)"
        state.filesystem.createDirectory(stagingPath)
        state.filesystem.writeFile(
            "\(stagingPath)/control",
            contents: package.controlMetadata
        )
        state.filesystem.writeFile("\(stagingPath)/archive", contents: archivePath)
        state.filesystem.writeFile("\(stagingPath)/data-payload.manifest", contents: package.assets.joined(separator: "\n"))
        return stagingPath
    }
}

enum SKYOSInstallSandbox {
    private static let allowedPrefixes = [
        "/Applications",
        "/Library/SKYOSExtensions",
        "/Library/Themes",
        "/Library/ControlCenter",
        "/Library/StatusBar",
        "/Library/LockScreen",
        "/Library/SpringBoard",
        "/Library/SnowBoard",
        "/Library/MobileSubstrate",
        "/var/mobile",
        "/var/jb",
        "/var/lib/dpkg",
        "/var/skyos",
        "/var/log",
        "/var/log/skyos",
        "/etc/apt",
        "/etc/ssh",
        "/bin",
        "/usr/bin",
        "/usr/sbin",
        "/usr/lib",
        "/usr/libexec",
        "/usr/share",
        "/private/preboot/SKYOS",
        "/System/Library"
    ]

    static func validate(_ package: SimulatedRepoPackage) -> String? {
        let unsafe = package.assets.filter { path in
            let normalized = path.hasPrefix("/") ? path : "/\(path)"
            return allowedPrefixes.contains { normalized == $0 || normalized.hasPrefix($0 + "/") } == false
        }
        if unsafe.isEmpty == false {
            return "Blocked unsafe install paths: \(unsafe.joined(separator: ", "))"
        }
        return nil
    }

    static func install(_ package: SimulatedRepoPackage, manager: String, state: inout SKYOSState) -> String {
        guard package.compatibility != .incompatible else {
            state.filesystem.createDirectory("/var/lib/dpkg/info")
            state.filesystem.writeFile(
                "/var/lib/dpkg/info/\(package.id).metadata",
                contents: "\(package.name) blocked: \(package.compatibility.explanation)"
            )
            return "Blocked \(package.name). Metadata retained for analysis."
        }

        for asset in package.assets {
            if asset.hasSuffix("/") {
                state.filesystem.createDirectory(asset)
            } else {
                state.filesystem.writeFile(asset, contents: "Installed by \(manager): \(package.name)")
            }
        }

        state.filesystem.createDirectory("/var/lib/dpkg/info")
        state.filesystem.writeFile("/var/lib/dpkg/info/\(package.id).list", contents: package.assets.joined(separator: "\n"))
        state.filesystem.writeFile(
            "/var/lib/dpkg/info/\(package.id).control",
            contents: package.controlMetadata
        )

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
        try? state.filesystem.remove("/var/lib/dpkg/info/\(packageID).list")
        try? state.filesystem.remove("/var/lib/dpkg/info/\(packageID).control")
        TweakManager.removeTweak(id: packageID, state: &state)
        SKYOSDpkgDatabase.write(state: &state)
        return "Removed \(package.name) from SKYOS Package Database."
    }
}

enum SKYOSTweakConverter {
    static func convert(_ package: SimulatedRepoPackage, scan: SKYOSCompatibilityScan, stagingPath: String, state: inout SKYOSState) -> [String] {
        guard scan.rating == .autoConvertible || scan.rating == .partialConversion || scan.rating == .nativeCompatible else {
            return []
        }
        state.filesystem.createDirectory("/Library/SKYOSExtensions")
        state.filesystem.createDirectory("/Library/SKYOSExtensions/\(package.id).skyostweak")
        state.filesystem.writeFile(
            "/Library/SKYOSExtensions/\(package.id).skyostweak/manifest.json",
            contents: "{\"id\":\"\(package.id)\",\"name\":\"\(package.name)\",\"source\":\"\(stagingPath)\"}"
        )
        state.filesystem.writeFile(
            "/Library/SKYOSExtensions/\(package.id).skyostweak/hooks.js",
            contents: "function onSKYOSHook(event, target) { return ['write:converted:\(package.id)']; }"
        )
        return scan.conversionPlan.isEmpty ? ["Registered SKYOS extension manifest."] : scan.conversionPlan
    }
}

enum SKYOSDpkgDatabase {
    static func write(state: inout SKYOSState) {
        SimulatedAPT.writeDpkgDatabase(state: &state)
    }

    static func list(state: SKYOSState) -> String {
        state.installedPackages
            .sorted { $0.id < $1.id }
            .map { "ii  \($0.id) \($0.version) \($0.name)" }
            .joined(separator: "\n")
    }
}

enum SKYOSRespringManager {
    static func packageRequiresRespring(_ package: SimulatedRepoPackage, scan: SKYOSCompatibilityScan) -> Bool {
        package.assets.contains { path in
            path.localizedCaseInsensitiveContains("Theme")
                || path.localizedCaseInsensitiveContains("SpringBoard")
                || path.localizedCaseInsensitiveContains("ControlCenter")
                || path.localizedCaseInsensitiveContains("LockScreen")
        } || scan.detectedItems.contains("theme")
    }
}

enum SKYOSServiceInstaller {
    static func registerServices(for package: SimulatedRepoPackage, state: inout SKYOSState) {
        guard package.id == "org.procursus.openssh-server" || package.id == "com.liquidsky.skyos.openssh" else {
            return
        }
        let service = SKYOSService(
            id: "com.liquidsky.skyos.services.openssh",
            name: "OpenSSH Server",
            description: "SKYOS-contained SSH service. Disabled by default. Exposes only the SKYOS Filesystem through the SKYOS shell.",
            status: .stopped,
            port: 2222,
            fingerprint: "SHA256:SKYOS-LOCAL-RESEARCH",
            requiresPermission: .localNetwork,
            logs: [
                "Installed by \(package.name).",
                "Disabled by default. Change mobile/root passwords before enabling SSH.",
                "Filesystem scope: SKYOS only."
            ]
        )
        state.services.removeAll { $0.id == service.id }
        state.services.insert(service, at: 0)
        state.filesystem.createDirectory("/etc/ssh")
        state.filesystem.createDirectory("/etc/ssh/keys")
        state.filesystem.createDirectory("/Library/LaunchDaemons")
        state.filesystem.createDirectory("/var/log")
        state.filesystem.createDirectory("/var/log/skyos")
        state.filesystem.createDirectory("/var/skyos/services")
        state.filesystem.writeFile(
            "/etc/ssh/sshd_config",
            contents: """
            # SKYOS-contained OpenSSH configuration
            Port 2222
            PermitRootLogin yes
            PasswordAuthentication yes
            ChrootDirectory /
            Subsystem sftp /usr/libexec/sftp-server
            """
        )
        state.filesystem.writeFile("/etc/ssh/keys/ssh_host_ed25519_key.pub", contents: "SHA256:SKYOS-LOCAL-RESEARCH")
        state.filesystem.writeFile("/var/log/skyos/sshd.log", contents: "OpenSSH Server installed disabled. Scope: SKYOS filesystem only.\n")
        state.filesystem.writeFile(
            "/Library/LaunchDaemons/com.liquidsky.skyos.sshd.plist",
            contents: "SKYOS service descriptor for OpenSSH Server. Disabled until enabled in SKYOS Services."
        )
        state.filesystem.writeFile(
            "/var/skyos/services/openssh-server.json",
            contents: "{\"id\":\"com.liquidsky.skyos.services.openssh\",\"scope\":\"SKYOS Filesystem\",\"enabled\":false}"
        )
    }
}

enum SKYOSPackageQueue {
    static func enqueue(_ package: SimulatedRepoPackage, action: SKYOSPackageQueueAction, manager: String, state: inout SKYOSState) {
        if state.packageQueue.contains(where: { $0.packageID == package.id && $0.action == action }) == false {
            state.packageQueue.append(
                SKYOSQueuedPackage(
                    packageID: package.id,
                    packageName: package.name,
                    version: package.version,
                    action: action,
                    manager: manager
                )
            )
        }
    }

    static func remove(packageID: String, action: SKYOSPackageQueueAction, state: inout SKYOSState) {
        state.packageQueue.removeAll { $0.packageID == packageID && $0.action == action }
    }

    static func clear(state: inout SKYOSState) {
        state.packageQueue.removeAll()
    }
}

enum SKYOSInstallLogger {
    static func append(
        packageID: String,
        manager: String,
        action: String,
        status: String,
        log: String,
        state: inout SKYOSState
    ) {
        state.packageLogs.insert(
            SKYOSPackageLogEntry(
                packageID: packageID,
                manager: manager,
                action: action,
                status: status,
                log: log
            ),
            at: 0
        )
        state.packageLogs = Array(state.packageLogs.prefix(80))
        state.filesystem.createDirectory("/var/log")
        state.filesystem.writeFile("/var/log/\(manager.lowercased())-\(action)-\(packageID).log", contents: log)
        state.filesystem.writeFile("/var/log/\(manager.lowercased())-last-install.log", contents: log)
    }
}

enum SileoPackageBackend {
    static func refresh(manager: String, state: inout SKYOSState) -> String {
        SKYOSRepoManager.refresh(manager: manager, state: &state)
    }

    static func install(_ package: SimulatedRepoPackage, manager: String, state: inout SKYOSState) -> String {
        installWithPipeline(package, manager: manager, state: &state).status
    }

    static func installWithPipeline(_ package: SimulatedRepoPackage, manager: String, state: inout SKYOSState) -> SKYOSInstallPipelineResult {
        installWithPipeline(package, manager: manager, state: &state, installing: [])
    }

    private static func installWithPipeline(
        _ package: SimulatedRepoPackage,
        manager: String,
        state: inout SKYOSState,
        installing: Set<String>
    ) -> SKYOSInstallPipelineResult {
        var log: [String] = [
            "Sileo install pipeline",
            "Package: \(package.id)",
            "Frontend: Sileo",
            "Backend: SKYOS Package Backend"
        ]
        SKYOSPackageQueue.enqueue(package, action: .install, manager: manager, state: &state)
        log.append("Queue: added \(package.id)")

        if installing.contains(package.id) {
            let status = "Dependency cycle detected for \(package.id)."
            log.append("Resolver: \(status)")
            return finish(status: status, log: log, package: package, state: &state, requiresRespring: false)
        }

        let installedIDs = Set(state.installedPackages.map(\.id))
        let missingIDs = package.dependencies.filter { installedIDs.contains($0) == false }
        if missingIDs.isEmpty == false {
            log.append("Resolver: dependencies required: \(missingIDs.joined(separator: ", "))")
            for dependencyID in missingIDs {
                guard let dependency = state.repos.flatMap(\.packages).first(where: { $0.id == dependencyID }) else {
                    let status = "Missing dependencies: \(dependencyID)"
                    log.append("Resolver: \(status)")
                    return finish(status: status, log: log, package: package, state: &state, requiresRespring: false)
                }
                let dependencyResult = installWithPipeline(
                    dependency,
                    manager: manager,
                    state: &state,
                    installing: installing.union([package.id])
                )
                log.append("Dependency \(dependency.id): \(dependencyResult.status)")
                log.append(dependencyResult.log)
                if dependencyResult.status.localizedCaseInsensitiveContains("installed") == false {
                    let status = "Dependency install failed: \(dependency.id)"
                    log.append("Resolver: \(status)")
                    return finish(status: status, log: log, package: package, state: &state, requiresRespring: false)
                }
            }
        } else {
            log.append("Resolver: dependencies satisfied")
        }

        if let resolverError = SKYOSPackageResolver.resolve(package, state: state) {
            log.append("Resolver: \(resolverError)")
            return finish(status: resolverError, log: log, package: package, state: &state, requiresRespring: false)
        }

        if let sandboxError = SKYOSInstallSandbox.validate(package) {
            log.append("Sandbox: \(sandboxError)")
            return finish(status: sandboxError, log: log, package: package, state: &state, requiresRespring: false)
        }

        let archivePath = SKYOSDownloadManager.download(package, state: &state)
        log.append("Download URL: \(package.filename ?? "offline://\(package.id)_\(package.version).deb")")
        log.append("Downloaded: \(archivePath)")
        log.append("Hash verification: \(package.sha256 ?? package.md5sum ?? "metadata-only/offline trusted")")
        if package.sha256 == nil && package.md5sum == nil {
            log.append("Hash: no SHA256/MD5 field provided by repo; install continues for trusted SKYOS source.")
        }

        let stagingPath = SKYOSDebUnpacker.unpack(package, archivePath: archivePath, state: &state)
        log.append("Unpacked: \(stagingPath)")
        log.append("control.tar: metadata read")
        log.append("data.tar: payload manifest staged")
        log.append("Maintainer scripts: skipped by SKYOS Runtime")

        let scan = SKYOSPackageCompatibilityScanner.scan(package)
        log.append("Compatibility: \(scan.rating.rawValue)")
        if scan.unsupportedItems.isEmpty == false {
            log.append("Unsupported native payloads stored inert: \(scan.unsupportedItems.joined(separator: ", "))")
        }
        let hostCompatible = SKYOSPackageCompatibilityScanner.hostCompatiblePayloads(in: package)
        if hostCompatible.isEmpty == false {
            log.append("Host-compatible components: \(hostCompatible.joined(separator: ", "))")
        }
        let deviceOnlyNative = SKYOSPackageCompatibilityScanner.deviceOnlyNativePayloads(in: package)
        if deviceOnlyNative.isEmpty == false {
            log.append("Device-only native payloads: \(deviceOnlyNative.joined(separator: ", "))")
        }
        if let provides = package.provides, provides.isEmpty == false {
            log.append("Provides: \(provides.joined(separator: ", "))")
        }
        if let implementedBy = package.implementedBy {
            log.append("Implemented by: \(implementedBy)")
        }
        if package.id.localizedCaseInsensitiveContains("openssh") {
            log.append("Compatibility classification: Device-only native payload.")
            log.append("Native payload blocked/wrapped: OpenSSH commands are represented by SKYOS shell/service wrappers.")
        }
        if package.postinstallScript?.isEmpty == false {
            log.append("postinst: blocked from direct execution; SKYOS-compatible actions are converted only.")
        }
        if package.preremoveScript?.isEmpty == false {
            log.append("prerm: blocked from direct execution; removal uses SKYOS manifest.")
        }

        guard scan.rating != .unsupported else {
            let status = "Blocked \(package.name): requires host-level native execution or system modification."
            return finish(status: status, log: log, package: package, state: &state, requiresRespring: false)
        }

        let conversion = SKYOSTweakConverter.convert(package, scan: scan, stagingPath: stagingPath, state: &state)
        if conversion.isEmpty == false {
            log.append("Conversion: \(conversion.joined(separator: " | "))")
        }

        let result = SKYOSInstallSandbox.install(package, manager: manager, state: &state)
        SKYOSServiceInstaller.registerServices(for: package, state: &state)
        if package.id == "org.procursus.openssh-server" {
            log.append("Service registration: OpenSSH Server registered disabled under SKYOS Services.")
            log.append("Service config: /etc/ssh/sshd_config")
            log.append("Service keys: /etc/ssh/keys/")
            log.append("Service log: /var/log/skyos/sshd.log")
        }
        SKYOSDpkgDatabase.write(state: &state)
        log.append("Install: \(result)")
        log.append("dpkg: /var/lib/dpkg/status updated")
        log.append("manifest: installed file list saved for uninstall")

        let requiresRespring = SKYOSRespringManager.packageRequiresRespring(package, scan: scan)
        if requiresRespring {
            log.append("Action: Respring SKYOS recommended")
        }
        return finish(status: result, log: log, package: package, state: &state, requiresRespring: requiresRespring)
    }

    static func remove(packageID: String, state: inout SKYOSState) -> String {
        SKYOSPackageQueue.remove(packageID: packageID, action: .install, state: &state)
        let result = SKYOSInstallSandbox.remove(packageID: packageID, state: &state)
        SKYOSInstallLogger.append(
            packageID: packageID,
            manager: "Sileo",
            action: "remove",
            status: result,
            log: "Remove pipeline\nPackage: \(packageID)\n\(result)\ndpkg: /var/lib/dpkg/status updated",
            state: &state
        )
        return result
    }

    private static func finish(status: String, log: [String], package: SimulatedRepoPackage, state: inout SKYOSState, requiresRespring: Bool) -> SKYOSInstallPipelineResult {
        let contents = log.joined(separator: "\n")
        if status.localizedCaseInsensitiveContains("installed") || status.localizedCaseInsensitiveContains("blocked") || status.localizedCaseInsensitiveContains("missing") || status.localizedCaseInsensitiveContains("conflicts") {
            SKYOSPackageQueue.remove(packageID: package.id, action: .install, state: &state)
        }
        state.filesystem.createDirectory("/var/log")
        state.filesystem.createDirectory("/var/log/skyos")
        state.filesystem.writeFile("/var/log/skyos/apt.log", contents: contents)
        state.filesystem.writeFile(
            "/var/log/skyos/dpkg.log",
            contents: [
                "Package: \(package.id)",
                "Status: \(status)",
                "Database: /var/lib/dpkg/status",
                "Maintainer scripts: skipped by SKYOS Runtime",
                "Native payloads: never executed on host"
            ].joined(separator: "\n")
        )
        if status.localizedCaseInsensitiveContains("blocked")
            || status.localizedCaseInsensitiveContains("missing")
            || status.localizedCaseInsensitiveContains("conflicts")
            || status.localizedCaseInsensitiveContains("failed") {
            try? state.filesystem.remove("/var/skyos/staging/\(package.id)")
            state.filesystem.writeFile(
                "/var/log/skyos/apt.log",
                contents: contents + "\nRollback: removed staging for \(package.id); cached downloads preserved."
            )
        }
        SKYOSInstallLogger.append(
            packageID: package.id,
            manager: "Sileo",
            action: "install",
            status: status,
            log: contents,
            state: &state
        )
        return SKYOSInstallPipelineResult(status: status, log: contents, requiresRespring: requiresRespring)
    }
}

enum SKYOSPackageCompatibilityScanner {
    private static let hostCompatibleNames = [
        "libssl3",
        "libssl",
        "zlib",
        "bash",
        "coreutils",
        "apt",
        "dpkg"
    ]

    private static let deviceOnlyNativeNames = [
        "libiosexec1",
        "launchctl",
        "ios-specific daemons",
        "mach-o service binaries",
        "mach-o",
        "daemon",
        "dylib"
    ]

    static func scan(_ package: SimulatedRepoPackage) -> SKYOSCompatibilityScan {
        var detected: [String] = []
        var conversion: [String] = []
        var unsupported = package.unsupportedPayloads

        if package.assets.contains(where: { $0.localizedCaseInsensitiveContains("theme") || $0.localizedCaseInsensitiveContains("SnowBoard") }) {
            detected.append("theme")
            conversion.append("Theme assets -> SKYOS Theme")
        }
        if package.assets.contains(where: { $0.localizedCaseInsensitiveContains("ControlCenter") }) {
            detected.append("control center module")
            conversion.append("Control Center module -> SKYOS Control Center Extension")
        }
        if package.assets.contains(where: { $0.localizedCaseInsensitiveContains("LockScreen") || $0.localizedCaseInsensitiveContains("LockGlyph") }) {
            detected.append("lock screen theme")
            conversion.append("Lock Screen assets -> SKYOS Lock Screen Extension")
        }
        if package.assets.contains(where: { $0.localizedCaseInsensitiveContains("SpringBoard") || $0.localizedCaseInsensitiveContains("Dock") }) {
            detected.append("springboard extension")
            conversion.append("SpringBoard behavior -> SKYOS Runtime Extension")
        }
        if package.assets.contains(where: { $0.hasSuffix(".dylib") || $0.hasSuffix(".framework") || $0.localizedCaseInsensitiveContains("LaunchDaemon") }) {
            detected.append("native payload")
            unsupported.append("native executable payload")
        }

        let rating: SKYOSCompatibilityRating
        switch package.compatibility {
        case .compatible, .bridged:
            rating = unsupported.isEmpty ? .nativeCompatible : .partialConversion
        case .partial:
            rating = .partialConversion
        case .metadataOnly, .deviceOnly:
            rating = .analysisOnly
        case .incompatible:
            rating = .unsupported
        }

        return SKYOSCompatibilityScan(
            rating: rating,
            detectedItems: Array(Set(detected)).sorted(),
            conversionPlan: Array(Set(conversion)).sorted(),
            unsupportedItems: Array(Set(unsupported)).sorted()
        )
    }

    static func hostCompatiblePayloads(in package: SimulatedRepoPackage) -> [String] {
        let haystack = packageSearchText(package)
        return hostCompatibleNames.filter { haystack.localizedCaseInsensitiveContains($0) }
    }

    static func deviceOnlyNativePayloads(in package: SimulatedRepoPackage) -> [String] {
        let haystack = packageSearchText(package)
        return deviceOnlyNativeNames.filter { haystack.localizedCaseInsensitiveContains($0) }
    }

    private static func packageSearchText(_ package: SimulatedRepoPackage) -> String {
        (
            [package.id, package.name, package.description]
            + package.assets
            + package.unsupportedPayloads
            + (package.provides ?? [])
            + [package.implementedBy ?? ""]
        ).joined(separator: " ")
    }
}

enum SKYOSSileoRuntime {
    static func displayMetadata(from state: SKYOSState) -> SileoWrapperMetadata {
        state.sileoWrapper ?? .default
    }
}

enum IPAAnalyzer {
    static func inspect(url: URL) -> IPAInspectionReport {
        let fileName = url.lastPathComponent
        let info = findInfoPlist(in: url).flatMap { NSDictionary(contentsOf: $0) as? [String: Any] } ?? [:]
        let bundleIdentifier = info["CFBundleIdentifier"] as? String
        let displayName = info["CFBundleDisplayName"] as? String
            ?? info["CFBundleName"] as? String
            ?? fileName.replacingOccurrences(of: ".ipa", with: "")
        let bundleName = info["CFBundleName"] as? String
        let version = info["CFBundleShortVersionString"] as? String
        let buildVersion = info["CFBundleVersion"] as? String
        let minimumOSVersion = info["MinimumOSVersion"] as? String
        let deviceFamilies = info["UIDeviceFamily"] as? [Int] ?? []
        let capabilities = info["UIRequiredDeviceCapabilities"] as? [String] ?? []
        let iconNames = extractIconNames(from: info)
        let urlSchemes = extractURLSchemes(from: info)
        let privacyKeys = info.keys
            .filter { $0.hasPrefix("NS") && $0.hasSuffix("UsageDescription") }
            .sorted()
        let frameworks = findNames(withExtension: "framework", in: url)
        let containsWebAssets = findNames(withExtension: "html", in: url).isEmpty == false
        let architectures = (info["SKYOSMachOArchitectures"] as? [String])
            ?? (info["NewOSMachOArchitectures"] as? [String])
            ?? ["metadata-only"]
        let entitlements = findNames(withExtension: "entitlements", in: url)
        let signingStatus = entitlements.isEmpty ? "Not detected from readable metadata" : "Entitlement metadata detected"
        let extractedIconPath = bestIconPath(iconNames: iconNames, in: url)

        return IPAInspectionReport(
            fileName: fileName,
            bundleIdentifier: bundleIdentifier,
            displayName: displayName,
            bundleName: bundleName,
            version: version,
            buildVersion: buildVersion,
            minimumOSVersion: minimumOSVersion,
            deviceFamilies: deviceFamilies,
            requiredCapabilities: capabilities,
            entitlements: entitlements,
            frameworks: frameworks,
            urlSchemes: urlSchemes,
            privacyUsageDescriptions: privacyKeys,
            iconNames: iconNames,
            extractedIconPath: extractedIconPath,
            signingStatus: signingStatus,
            libraryStatus: "Imported to Library",
            machOArchitectures: architectures,
            containsWebAssets: containsWebAssets,
            artifactPath: "/Applications/\(fileName)",
            cannotRunReasons: [
                "A signed IPA still needs a supported iOS container/runtime path before its native executable can launch inside another app.",
                "SKYOS Runtime does not use private APIs, signing bypasses, host jailbreaks, or host process injection.",
                "Metadata inspection, icon extraction, App Tiles, supported installer handoff, and SKYOS wrapper-compatible content are supported."
            ]
        )
    }

    static func archivePathIsSafe(_ path: String) -> Bool {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        guard normalized.isEmpty == false,
              normalized.hasPrefix("/") == false,
              normalized.contains("\0") == false else {
            return false
        }
        return normalized
            .split(separator: "/", omittingEmptySubsequences: false)
            .allSatisfy { $0 != ".." }
    }

    private static func findInfoPlist(in url: URL) -> URL? {
        if url.lastPathComponent == "Info.plist" {
            return url
        }
        guard url.hasDirectoryPath,
              let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) else {
            return nil
        }
        return enumerator.compactMap { $0 as? URL }.first { $0.lastPathComponent == "Info.plist" }
    }

    private static func findNames(withExtension pathExtension: String, in url: URL) -> [String] {
        guard url.hasDirectoryPath,
              let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) else {
            return []
        }
        return enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension.lowercased() == pathExtension.lowercased() }
            .map(\.lastPathComponent)
            .sorted()
    }

    private static func extractIconNames(from info: [String: Any]) -> [String] {
        var names: [String] = []
        if let primary = info["CFBundleIconFile"] as? String {
            names.append(primary)
        }
        if let files = info["CFBundleIconFiles"] as? [String] {
            names.append(contentsOf: files)
        }
        if let icons = info["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String] {
            names.append(contentsOf: files)
        }
        return Array(Set(names)).sorted()
    }

    private static func bestIconPath(iconNames: [String], in url: URL) -> String? {
        guard url.hasDirectoryPath,
              let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) else {
            return nil
        }
        let candidates = enumerator.compactMap { $0 as? URL }
            .filter { $0.pathExtension.lowercased() == "png" }
            .filter { candidate in
                iconNames.isEmpty || iconNames.contains { icon in
                    candidate.deletingPathExtension().lastPathComponent.localizedCaseInsensitiveContains(icon)
                        || candidate.lastPathComponent.localizedCaseInsensitiveContains(icon)
                }
            }
            .sorted { lhs, rhs in lhs.lastPathComponent.count > rhs.lastPathComponent.count }
        return candidates.first?.path
    }

    private static func extractURLSchemes(from info: [String: Any]) -> [String] {
        guard let urlTypes = info["CFBundleURLTypes"] as? [[String: Any]] else { return [] }
        return urlTypes.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }.sorted()
    }

    static func compatibilityManifest(from report: IPAInspectionReport) -> SKYOSPackageManifest {
        SKYOSPackageManifest(
            identifier: report.bundleIdentifier ?? "wrapped.\(report.fileName.replacingOccurrences(of: ".", with: "-"))",
            name: report.displayName ?? "Wrapped App",
            version: report.version ?? "0.0",
            entryPoint: report.containsWebAssets ? "wrapper://web-assets" : "wrapper://metadata-only",
            permissions: []
        )
    }
}

enum DebAnalyzer {
    static func inspect(url: URL) -> DebInspectionReport {
        let fileName = url.lastPathComponent
        let scan = SKYOSCompatibilityScanner.scan(url: url)
        return DebInspectionReport(
            fileName: fileName,
            packageIdentifier: nil,
            name: fileName.replacingOccurrences(of: ".deb", with: ""),
            version: nil,
            dependencies: [],
            conflicts: [],
            unsupportedNativePayloads: scan.unsupportedItems,
            compatibility: scan.rating.tweakCompatibility,
            skyosScan: scan,
            artifactPath: "/var/mobile/Downloads/\(fileName)",
            notes: [
                ".deb files are imported for metadata, compatibility scanning, and SKYOS conversion only.",
                "Native code, dylibs, launch daemons, and maintainer scripts are not executed.",
                "Supported assets may be converted into SKYOS Runtime Extensions."
            ]
        )
    }
}

enum SKYOSCompatibilityScanner {
    static func scan(url: URL) -> SKYOSCompatibilityScan {
        let paths = discoveredPaths(in: url)
        var detected: [String] = []
        var conversion: [String] = []
        var unsupported: [String] = []

        if paths.contains(where: { $0.localizedCaseInsensitiveContains("SnowBoard") || $0.hasSuffix(".theme") }) {
            detected.append("theme")
            conversion.append("SnowBoard Theme -> SKYOS Theme")
        }
        if paths.contains(where: { $0.localizedCaseInsensitiveContains("Cylinder") }) {
            detected.append("animation")
            conversion.append("Cylinder Animation -> SKYOS Animation Extension")
        }
        if paths.contains(where: { $0.localizedCaseInsensitiveContains("LockScreen") || $0.localizedCaseInsensitiveContains("LockGlyph") }) {
            detected.append("lock screen theme")
            conversion.append("Lock Screen Theme -> SKYOS Lock Screen Extension")
        }
        if paths.contains(where: { $0.localizedCaseInsensitiveContains("ControlCenter") || $0.localizedCaseInsensitiveContains("CCSupport") }) {
            detected.append("control center module")
            conversion.append("Control Center Module -> SKYOS Control Center Extension")
        }
        if paths.contains(where: { $0.localizedCaseInsensitiveContains("PreferenceBundles") || $0.hasSuffix(".bundle") }) {
            detected.append("preference bundle")
            conversion.append("Preference Bundle -> SKYOS Settings Module")
        }
        if paths.contains(where: { $0.hasSuffix(".js") || $0.hasSuffix(".lua") || $0.hasSuffix(".json") }) {
            detected.append("script/configuration")
            conversion.append("Script/configuration -> SKYOS Runtime Extension")
        }
        if paths.contains(where: { $0.hasSuffix(".png") || $0.hasSuffix(".jpg") || $0.hasSuffix(".car") || $0.hasSuffix(".strings") }) {
            detected.append("assets")
            conversion.append("Assets -> SKYOS Theme Resources")
        }
        if paths.contains(where: { $0.hasSuffix(".dylib") || $0.hasSuffix(".framework") }) {
            detected.append("native payload")
            unsupported.append("native dylibs/frameworks")
        }
        if paths.contains(where: { $0.localizedCaseInsensitiveContains("LaunchDaemon") || $0.hasSuffix(".plist") }) {
            detected.append("service/configuration")
            conversion.append("Configuration plist -> SKYOS Service or Settings metadata")
        }
        if paths.contains(where: { $0.hasSuffix(".entitlements") }) {
            detected.append("entitlements")
            conversion.append("Entitlements -> SKYOS Compatibility Report")
        }

        if detected.isEmpty {
            detected = ["package metadata"]
        }
        let rating: SKYOSCompatibilityRating
        if unsupported.isEmpty && conversion.isEmpty == false {
            rating = .autoConvertible
        } else if unsupported.isEmpty {
            rating = .analysisOnly
        } else if conversion.isEmpty == false {
            rating = .partialConversion
        } else {
            rating = .unsupported
        }

        return SKYOSCompatibilityScan(
            rating: rating,
            detectedItems: detected.sorted(),
            conversionPlan: conversion.sorted(),
            unsupportedItems: unsupported.sorted()
        )
    }

    private static func discoveredPaths(in url: URL) -> [String] {
        var paths = [url.lastPathComponent]
        if url.hasDirectoryPath,
           let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) {
            paths.append(contentsOf: enumerator.compactMap { ($0 as? URL)?.path })
        }
        let lower = url.lastPathComponent.lowercased()
        if lower.contains("snowboard") { paths.append("Library/Themes/SnowBoard.theme") }
        if lower.contains("cylinder") { paths.append("Library/MobileSubstrate/DynamicLibraries/Cylinder.dylib") }
        if lower.contains("lock") { paths.append("Library/LockScreen/LockGlyph.bundle") }
        if lower.contains("control") { paths.append("Library/ControlCenter/Module.bundle") }
        if lower.contains("preference") { paths.append("Library/PreferenceBundles/Prefs.bundle") }
        if lower.contains("substrate") || lower.contains("dylib") { paths.append("Library/MobileSubstrate/DynamicLibraries/Tweak.dylib") }
        if lower.contains("trollstore") { paths.append("Payload/App.app/embedded.entitlements") }
        return paths
    }
}

private extension SKYOSCompatibilityRating {
    var tweakCompatibility: TweakCompatibility {
        switch self {
        case .nativeCompatible, .autoConvertible:
            return .compatible
        case .partialConversion:
            return .partial
        case .analysisOnly:
            return .metadataOnly
        case .unsupported:
            return .incompatible
        }
    }
}
