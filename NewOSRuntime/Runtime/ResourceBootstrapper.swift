import Foundation

enum ResourceBootstrapper {
    static func bootstrapBundledResources(into state: inout SKYOSState) {
        guard state.resourcesBootstrapped == false else { return }

        state.filesystem.createDirectory("/SKYOSResources")
        state.filesystem.createDirectory("/SKYOSResources/Themes")
        state.filesystem.writeFile("/SKYOSResources/README.txt", contents: "Bundled SKYOS resources unpacked into the contained SKYOS filesystem.")
        installResearchToolkitFilesystem(into: &state)

        for path in loadTemplatePaths(named: "rootful") + loadTemplatePaths(named: "rootless") {
            state.filesystem.createDirectory(path)
        }

        state.packageManagersEnabled = false
        state.repos = []
        state.sileoWrapper = nil
        state.resourcesBootstrapped = true
    }

    static func jailbreakSKYOS(profile: JailbreakProfile, state: inout SKYOSState) {
        bootstrapBundledResources(into: &state)
        state.jailbreakProfile = profile
        state.filesystem.installJailbreakSkeleton(profile: .iOS14Mode)
        state.filesystem.installJailbreakSkeleton(profile: .iOS15Mode)
        state.filesystem.createDirectory("/var/jb/LaunchDaemons")
        state.filesystem.createDirectory("/var/skyos")
        state.filesystem.createDirectory("/var/skyos/snapshots")
        state.filesystem.createDirectory("/var/skyos/reports")
        state.filesystem.createDirectory("/var/skyos/services")
        state.filesystem.createDirectory("/usr/bin")
        state.filesystem.createDirectory("/usr/sbin")
        state.filesystem.createDirectory("/etc/apt")
        state.filesystem.createDirectory("/var/lib/dpkg")
        state.filesystem.createDirectory("/var/mobile/Library/SKYOS/Services")
        state.filesystem.writeFile("/var/jb/profile.txt", contents: "\(profile.displayName) Safe Root enabled.")
        state.filesystem.writeFile("/var/mobile/Library/SKYOS/Services/services.json", contents: "[\"skyos.ui\", \"skyos.openssh\"]")
        installResearchToolkitFilesystem(into: &state)

        let bootstrapPackages = [
            SimulatedRepoPackage(
                id: "org.skyos.bootstrap",
                name: "SKYOS Bootstrap",
                version: "1.0",
                description: "Core SKYOS package database and root shell support.",
                dependencies: [],
                conflicts: [],
                assets: ["/var/lib/dpkg/status", "/var/jb/basebin/skyos-root"],
                postinstallScript: "mkdir /var/jb/basebin\ntouch /var/jb/basebin/skyos-root",
                preremoveScript: nil,
                permissions: [],
                compatibility: .compatible,
                unsupportedPayloads: []
            ),
            SimulatedRepoPackage(
                id: "org.skyos.tweakloader",
                name: "SKYOS Tweak Loader",
                version: "1.0",
                description: "Loads SKYOS-compatible tweak modules for SpringBoard and apps.",
                dependencies: ["org.skyos.bootstrap"],
                conflicts: [],
                assets: ["/Library/MobileSubstrate/DynamicLibraries/SKYOSTweakLoader.skyostweak"],
                postinstallScript: "mkdir /Library/MobileSubstrate/DynamicLibraries",
                preremoveScript: nil,
                permissions: [],
                compatibility: .compatible,
                unsupportedPayloads: []
            )
        ]

        for package in bootstrapPackages {
            _ = SimulatedAPT.install(package, manager: "SKYOS Bootstrap", state: &state)
        }

        state.fakerootEnabled = true
        state.rootShellEnabled = true
        state.packageManagersEnabled = false
        state.tweakLoaderEnabled = false
        state.fakeServicesEnabled = true
    }

    private static func installResearchToolkitFilesystem(into state: inout SKYOSState) {
        [
            "/var/skyos",
            "/var/skyos/snapshots",
            "/var/skyos/reports",
            "/var/skyos/services",
            "/var/mobile/.ssh",
            "/usr",
            "/usr/bin",
            "/usr/sbin",
            "/etc",
            "/var/lib",
            "/var/log",
            "/var/log/skyos"
        ].forEach { state.filesystem.createDirectory($0) }

        [
            "ssh", "ssh-keygen", "scp", "sftp", "tar", "unzip", "zip",
            "grep", "sed", "awk", "find", "plutil"
        ].forEach {
            state.filesystem.writeFile("/usr/bin/\($0)", contents: "SKYOS tool wrapper: \($0)")
        }
        state.filesystem.writeFile("/usr/sbin/sshd", contents: "SKYOS OpenSSH service wrapper. Disabled by default.")
        state.filesystem.writeFile("/var/log/skyos/services.log", contents: "SKYOS services log\n")
        state.filesystem.writeFile("/var/log/skyos/sshd.log", contents: "OpenSSH disabled.\n")
    }

    private static func loadBundledRepos() -> [SimulatedRepo] {
        ["SKYOSDefaultPackages", "SKYOSProcursusPackages"].compactMap { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: nil) else {
                return nil
            }
            do {
                let data = try Data(contentsOf: url)
                return try JSONDecoder().decode(SimulatedRepo.self, from: data)
            } catch {
                return nil
            }
        }
    }

    private static func loadTemplatePaths(named name: String) -> [String] {
        guard let url = Bundle.main.url(
            forResource: name == "rootful" ? "SKYOSRootfulTemplate" : "SKYOSRootlessTemplate",
            withExtension: "json",
            subdirectory: nil
        ),
        let data = try? Data(contentsOf: url),
        let paths = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return paths
    }

    private static func loadSileoReflection() -> SileoWrapperMetadata? {
        guard let url = Bundle.main.url(
            forResource: "SileoReflection",
            withExtension: "json",
            subdirectory: nil
        ),
        let data = try? Data(contentsOf: url),
        let payload = try? JSONDecoder().decode(SileoReflectionPayload.self, from: data) else {
            return nil
        }

        return SileoWrapperMetadata(
            appName: payload.appName,
            bundleIdentifier: payload.bundleIdentifier,
            version: payload.version,
            iconReference: payload.iconReference,
            supportedArchitectures: payload.supportedArchitectures,
            infoPlistSummary: [
                "CFBundleIdentifier": payload.bundleIdentifier,
                "CFBundleDisplayName": payload.appName,
                "CFBundleShortVersionString": payload.version,
                "MinimumOSVersion": payload.minimumOSVersion,
                "ExecutionPolicy": payload.executionPolicy,
                "InstallPolicy": payload.installPolicy
            ],
            importedAt: Date(),
            sourceArtifactPath: payload.sourceArtifactPath
        )
    }
}

private struct SileoReflectionPayload: Codable {
    var appName: String
    var bundleIdentifier: String
    var version: String
    var iconReference: String?
    var supportedArchitectures: [String]
    var sourceArtifactPath: String
    var nativeExecutable: String
    var minimumOSVersion: String
    var executionPolicy: String
    var installPolicy: String
}
