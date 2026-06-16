import Foundation
import SwiftUI
import UIKit

@MainActor
final class SKYOSRuntime: ObservableObject {
    @Published private(set) var state: SKYOSState
    @Published var isShowingSwitcher = false
    @Published var isShowingControlCenter = false
    @Published var permissionBridge: PermissionBridge
    @Published var activeIPAReport: IPAInspectionReport?
    @Published var isRespringing = false
    @Published var exitSessionRequested = false
    @Published private(set) var startupPhase: SKYOSStartupPhase = .notStarted
    @Published private(set) var startupFailure: SKYOSStartupFailure?

    private let store: SKYOSPersistenceStore
    private var autosaveTask: Task<Void, Never>?
    private var isSimulatedRootSession = false
    private static let homeScreenLayoutPath = "/var/mobile/Library/SKYOS/HomeScreen/layout.json"
    private static let startupLogPath = "/var/log/skyos/startup.log"
    private static let uiLogPath = "/var/log/skyos/ui.log"
    private static let workspaceLogPath = "/var/log/skyos/workspaces.log"
    private static let notebookLogPath = "/var/log/skyos/notebook.log"
    private static let evidenceLogPath = "/var/log/skyos/evidence.log"
    private static let connectionsLogPath = "/var/log/skyos/connections.log"
    private static let serviceRegistryPath = "/var/mobile/Library/SKYOS/Services/registry.json"

    init(store: SKYOSPersistenceStore = .live) {
        self.store = store
        var loadedState = store.load() ?? .fresh()
        ResourceBootstrapper.bootstrapBundledResources(into: &loadedState)
        Self.cleanLegacyPackageManagerSurface(state: &loadedState)
        loadedState.homeLayout = Self.normalizedHomeLayout(loadedState.homeLayout)
        loadedState.dockLayout = Self.normalizedDockLayout(loadedState.dockLayout)
        if loadedState.fakerootEnabled == false {
            let profile: JailbreakProfile = loadedState.jailbreakProfile == .disabled ? .iOS15Mode : loadedState.jailbreakProfile
            ResourceBootstrapper.jailbreakSKYOS(profile: profile, state: &loadedState)
        }
        Self.removeNonExtensionToolPackagesFromTweakLoader(state: &loadedState)
        Self.cleanLegacyJunkFolders(state: &loadedState)
        Self.normalizeSecurityDefaults(state: &loadedState)
        Self.normalizeWorkspaceDefaults(state: &loadedState)
        self.state = loadedState
        self.permissionBridge = PermissionBridge(labels: loadedState.permissionLabels)
        self.isSimulatedRootSession = loadedState.terminalEnvironment["USER"] == "root"
        self.startupPhase = loadedState.startupPhase
        self.startupFailure = loadedState.startupFailure
    }

    private static func removeNonExtensionToolPackagesFromTweakLoader(state: inout SKYOSState) {
        let toolPackageIDs = Set(
            state.installedPackages
                .filter { package in
                    package.id.hasPrefix("org.procursus.")
                        || package.assets.contains { path in
                            path.hasPrefix("/usr/bin")
                                || path.hasPrefix("/usr/sbin")
                                || path.hasPrefix("/usr/lib")
                                || path.hasPrefix("/usr/libexec")
                                || path.hasPrefix("/bin")
                                || path.localizedCaseInsensitiveContains("LaunchDaemon")
                                || path.localizedCaseInsensitiveContains("/var/skyos/services")
                        }
                }
                .map(\.id)
        )
        guard toolPackageIDs.isEmpty == false else { return }
        state.installedTweaks.removeAll { toolPackageIDs.contains($0.id) }
        for id in toolPackageIDs {
            state.tweakSettings.removeValue(forKey: id)
            try? state.filesystem.remove("/Library/MobileSubstrate/DynamicLibraries/\(id).skyostweak")
        }
    }

    private static func cleanLegacyJunkFolders(state: inout SKYOSState) {
        try? state.filesystem.remove("/var/mobile/Library/SKYOSServices")
        try? state.filesystem.remove("/var/mobile/SKYOSMirror")
    }

    private static func cleanLegacyPackageManagerSurface(state: inout SKYOSState) {
        let removed: Set<SKYOSAppID> = [.trollStore, .packageManager, .cydia, .zebra, .apt, .dpkg, .repositories, .ipaLoader, .debAnalyzer]
        state.homeLayout.removeAll { removed.contains($0) }
        state.dockLayout.removeAll { removed.contains($0) }
        state.packageManagersEnabled = false
        state.repos = []
        state.sileoWrapper = nil
    }

    private static func normalizeSecurityDefaults(state: inout SKYOSState) {
        if state.userPasswords["mobile"] == nil {
            state.userPasswords["mobile"] = ""
        }
        if state.userPasswords["root"] == nil {
            state.userPasswords["root"] = ""
        }
        if state.userPasswords["mobile"] == "alpine" {
            state.userPasswords["mobile"] = ""
        }
        if state.userPasswords["root"] == "alpine" {
            state.userPasswords["root"] = ""
        }
        state.rootLoginEnabled = false
    }

    private static func normalizeWorkspaceDefaults(state: inout SKYOSState) {
        if state.workspaces.isEmpty {
            state.workspaces = SKYOSState.defaultWorkspaces
        }
        if state.currentWorkspaceName.isEmpty || state.workspaces.contains(where: { $0.name == state.currentWorkspaceName }) == false {
            state.currentWorkspaceName = state.workspaces.first?.name ?? "Research"
        }
        for required in SKYOSState.defaultWorkspaces where state.workspaces.contains(where: { $0.name == required.name }) == false {
            state.workspaces.append(required)
        }
    }

    func boot() async {
        guard runStartupSequence() else { return }
        HookRegistry.invoke(.onBoot, target: state.jailbreakProfile.displayName, state: &state)
        if state.notifications.isEmpty {
            pushNotification(title: "Session Restored", message: "Your SKYOS Environment was loaded.")
        }
        postDiagnostic(
            title: "Boot Completed",
            component: "SKYOS Runtime",
            detail: "Restored \(state.jailbreakProfile.displayName) with \(state.openWindows.count) suspended windows.",
            suggestedFix: "Use Recovery if the image fails to boot cleanly.",
            action: "Boot Recovery"
        )
        scheduleSave()
    }

    @discardableResult
    func runStartupSequence() -> Bool {
        do {
            startupFailure = nil
            state.startupFailure = nil
            try startupStep(.initializingRoot, "Initialize SKYOS_ROOT") {
                SkyOSDataManager.ensureBaseFolders(in: &state.filesystem)
                state.filesystem.createDirectory("/var")
                state.filesystem.createDirectory("/var/mobile")
                state.filesystem.createDirectory("/var/mobile/Library")
                state.filesystem.createDirectory("/var/mobile/Library/SKYOS")
                state.terminalEnvironment["SKYOS_ROOT"] = "mounted"
            }
            try startupStep(.initializingConfig, "Initialize config folders") {
                state.filesystem.createDirectory("/var/mobile/Library/SKYOS/HomeScreen")
                state.filesystem.createDirectory("/var/mobile/Library/SKYOS/Services")
                state.filesystem.createDirectory("/var/mobile/Library/SKYOS/Config")
                state.filesystem.createDirectory("/etc")
                state.filesystem.createDirectory("/etc/ssh")
                state.filesystem.createDirectory("/etc/ssh/keys")
                writeOpenSSHConfig()
                Self.cleanLegacyJunkFolders(state: &state)
            }
            try startupStep(.initializingLogs, "Initialize logs") {
                state.filesystem.createDirectory("/var/log")
                state.filesystem.createDirectory("/var/log/skyos")
                ensureFile(Self.startupLogPath, defaultContents: "SKYOS startup log\n")
                ensureFile(Self.uiLogPath, defaultContents: "SKYOS UI log\n")
                ensureFile("/var/log/skyos/services.log", defaultContents: "SKYOS services log\n")
                ensureFile("/var/log/skyos/sshd.log", defaultContents: "OpenSSH disabled.\n")
                ensureFile(Self.workspaceLogPath, defaultContents: "SKYOS workspaces log\n")
                ensureFile(Self.notebookLogPath, defaultContents: "SKYOS notebook log\n")
                ensureFile(Self.evidenceLogPath, defaultContents: "SKYOS evidence log\n")
                ensureFile(Self.connectionsLogPath, defaultContents: "SKYOS connections log\n")
            }
            try startupStep(.initializingPackages, "Initialize package database") {
                state.filesystem.createDirectory("/var/lib")
                state.filesystem.createDirectory("/var/lib/dpkg")
                ensureFile("/var/lib/dpkg/status", defaultContents: "")
                state.repos = state.repos.isEmpty ? SimulatedRepo.defaults : state.repos
            }
            try startupStep(.initializingServices, "Initialize service registry") {
                state.services = normalizedServices(state.services)
                writeServiceRegistry()
            }
            try startupStep(.initializingHomeScreen, "Initialize home screen layout") {
                state.homeLayout = Self.normalizedHomeLayout(state.homeLayout)
                state.dockLayout = Self.normalizedDockLayout(state.dockLayout)
                _ = loadHomeScreenLayout()
                mirrorAllWorkspaceData()
            }
            setStartupPhase(.ready)
            appendLog(Self.startupLogPath, "Startup ready.")
            scheduleSave(immediate: true)
            return true
        } catch {
            let log = readLog(Self.startupLogPath)
            let failure = SKYOSStartupFailure(
                phase: startupPhase,
                message: error.localizedDescription,
                log: log.isEmpty ? "Startup failed before log initialization: \(error.localizedDescription)" : log
            )
            startupFailure = failure
            state.startupFailure = failure
            setStartupPhase(.failed)
            appendLog(Self.startupLogPath, "Startup failed in \(failure.phase.rawValue): \(failure.message)")
            scheduleSave(immediate: true)
            return false
        }
    }

    var startupDebugLog: String {
        let startup = readLog(Self.startupLogPath)
        let ui = readLog(Self.uiLogPath)
        return [startup, ui].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    func logUIEvent(_ message: String) {
        appendLog(Self.uiLogPath, message)
        scheduleSave()
    }

    private func startupStep(_ phase: SKYOSStartupPhase, _ message: String, body: () throws -> Void) throws {
        setStartupPhase(phase)
        appendLog(Self.startupLogPath, "\(phase.rawValue): \(message)")
        try body()
    }

    private func setStartupPhase(_ phase: SKYOSStartupPhase) {
        startupPhase = phase
        state.startupPhase = phase
    }

    private func ensureFile(_ path: String, defaultContents: String) {
        if (try? state.filesystem.readFile(path)) == nil {
            state.filesystem.writeFile(path, contents: defaultContents)
        }
    }

    private func appendLog(_ path: String, _ message: String) {
        let current = (try? state.filesystem.readFile(path)) ?? ""
        let line = "[\(Date().formatted(date: .numeric, time: .standard))] \(message)"
        state.filesystem.writeFile(path, contents: current + (current.hasSuffix("\n") || current.isEmpty ? "" : "\n") + line + "\n")
    }

    private func readLog(_ path: String) -> String {
        (try? state.filesystem.readFile(path)) ?? ""
    }

    private func writeServiceRegistry() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state.services),
           let contents = String(data: data, encoding: .utf8) {
            state.filesystem.writeFile(Self.serviceRegistryPath, contents: contents)
        }
    }

    private static func normalizedHomeLayout(_ apps: [SKYOSAppID]) -> [SKYOSAppID] {
        let removed: Set<SKYOSAppID> = [.trollStore, .packageManager, .cydia, .zebra, .apt, .dpkg, .repositories, .ipaLoader, .debAnalyzer]
        let existing = apps.filter { SKYOSAppID.allCases.contains($0) && removed.contains($0) == false }
        let merged = existing + SKYOSState.defaultHomeLayout.filter { existing.contains($0) == false }
        return merged
    }

    private static func normalizedDockLayout(_ apps: [SKYOSAppID]) -> [SKYOSAppID] {
        let removed: Set<SKYOSAppID> = [.trollStore, .packageManager, .cydia, .zebra, .apt, .dpkg, .repositories, .ipaLoader, .debAnalyzer]
        let valid = apps.filter { SKYOSAppID.allCases.contains($0) && removed.contains($0) == false }
        let merged = valid + SKYOSState.defaultDockLayout.filter { valid.contains($0) == false }
        return Array(merged.prefix(4))
    }

    private func normalizedServices(_ services: [SKYOSService]) -> [SKYOSService] {
        var merged = services.filter { !$0.id.contains("package-index") && !$0.id.contains("extension-loader") }
        for service in SKYOSState.defaultServices where merged.contains(where: { $0.id == service.id }) == false {
            merged.append(service)
        }
        return merged
    }

    func boot(profile: JailbreakProfile) async {
        setJailbreakProfile(profile)
        state.isLocked = true
        exitSessionRequested = false
        await boot()
    }

    var activeWindow: SKYOSWindow? {
        guard let id = state.activeWindowID else { return nil }
        return state.openWindows.first { $0.id == id }
    }

    func unlock() {
        state.isLocked = false
        logUIEvent("Unlocked from lock screen.")
        scheduleSave()
    }

    func lock() {
        state.isLocked = true
        state.activeWindowID = nil
        scheduleSave()
    }

    func requestExitSKYOS() {
        exitSessionRequested = true
        state.activeWindowID = nil
        isShowingSwitcher = false
        isShowingControlCenter = false
        postDiagnostic(
            title: "Session Exit Requested",
            component: "SKYOS Runtime",
            detail: "The user left the immersive SKYOS session from Settings or the developer escape gesture.",
            suggestedFix: "Boot SKYOS to return to the image.",
            action: "Boot SKYOS"
        )
        scheduleSave(immediate: true)
    }

    func loadHomeScreenLayout() -> SKYOSHomeScreenLayout {
        if let contents = try? state.filesystem.readFile(Self.homeScreenLayoutPath),
           let data = contents.data(using: .utf8),
           let layout = try? JSONDecoder().decode(SKYOSHomeScreenLayout.self, from: data) {
            let required = Set(state.homeLayout)
            let present = Set(layout.icons.map(\.appID))
            if required.isSubset(of: present) {
                return layout
            }
        }
        let layout = SKYOSHomeScreenLayout(icons: SKYOSHomeScreenIcon.defaultLayout(from: state.homeLayout), ipaTiles: [], folders: [], updatedAt: Date())
        saveHomeScreenLayout(layout)
        return layout
    }

    func saveHomeScreenLayout(_ layout: SKYOSHomeScreenLayout) {
        var updated = layout
        updated.updatedAt = Date()
        let visibleApps = updated.icons
            .filter { $0.hidden == false && $0.folderID == nil }
            .sorted { lhs, rhs in
                if lhs.page != rhs.page { return lhs.page < rhs.page }
                if lhs.row != rhs.row { return lhs.row < rhs.row }
                return lhs.column < rhs.column
            }
            .map(\.appID)
        if visibleApps.isEmpty == false {
            state.homeLayout = visibleApps
        }
        state.filesystem.createDirectory("/var/mobile/Library")
        state.filesystem.createDirectory("/var/mobile/Library/SKYOS")
        state.filesystem.createDirectory("/var/mobile/Library/SKYOS/HomeScreen")
        if let data = try? JSONEncoder().encode(updated),
           let contents = String(data: data, encoding: .utf8) {
            state.filesystem.writeFile(Self.homeScreenLayoutPath, contents: contents)
        }
        scheduleSave(immediate: true)
    }

    func moveHomeIconToDock(_ appID: SKYOSAppID) {
        var layout = loadHomeScreenLayout()
        guard state.dockLayout.contains(appID) == false, state.dockLayout.count < 4 else { return }
        state.dockLayout.append(appID)
        if let index = layout.icons.firstIndex(where: { $0.appID == appID }) {
            layout.icons[index].hidden = true
            layout.icons[index].folderID = nil
        }
        saveHomeScreenLayout(layout)
        logUIEvent("Moved \(appID.displayName) to dock.")
    }

    func moveDockAppToHome(_ appID: SKYOSAppID) {
        var layout = loadHomeScreenLayout()
        state.dockLayout.removeAll { $0 == appID }
        if let index = layout.icons.firstIndex(where: { $0.appID == appID }) {
            layout.icons[index].hidden = false
            layout.icons[index].folderID = nil
        } else {
            layout.icons.append(
                SKYOSHomeScreenIcon(
                    appID: appID,
                    displayName: appID.displayName,
                    customName: nil,
                    iconAsset: appID.rawValue,
                    page: 0,
                    row: 0,
                    column: 0,
                    folderID: nil,
                    removable: appID.isRemovableFromHomeScreen,
                    hidden: false,
                    systemApp: appID.isSystemApp
                )
            )
        }
        saveHomeScreenLayout(layout)
        logUIEvent("Moved \(appID.displayName) out of dock.")
    }

    func addIPATileToHomeScreen(for libraryItemID: UUID) -> String {
        guard let item = state.ipaLibrary.first(where: { $0.id == libraryItemID }) else {
            return "IPA library item not found."
        }
        var layout = loadHomeScreenLayout()
        if layout.ipaTiles.contains(where: { $0.libraryItemID == item.id }) {
            return "\(item.displayName) is already on the SKYOS desktop."
        }
        let occupiedCount = layout.icons.filter { !$0.hidden && $0.folderID == nil }.count + layout.ipaTiles.filter { !$0.hidden }.count
        layout.ipaTiles.append(
            SKYOSHomeScreenIPATile(
                id: UUID(),
                libraryItemID: item.id,
                displayName: item.displayName,
                customName: nil,
                page: occupiedCount / 24,
                row: (occupiedCount % 24) / 4,
                column: occupiedCount % 4,
                hidden: false
            )
        )
        saveHomeScreenLayout(layout)
        return "Added \(item.displayName) App Tile to SKYOS desktop."
    }

    func resetHomeScreenLayout() {
        let layout = SKYOSHomeScreenLayout.default()
        state.homeLayout = SKYOSState.defaultHomeLayout
        state.dockLayout = SKYOSState.defaultDockLayout
        saveHomeScreenLayout(layout)
    }

    func resumeSessionFromExit() {
        exitSessionRequested = false
        state.isLocked = true
        scheduleSave(immediate: true)
    }

    func launch(_ appID: SKYOSAppID) {
        let now = Date()
        if let index = state.openWindows.firstIndex(where: { $0.appID == appID }) {
            state.openWindows[index].isSuspended = false
            state.openWindows[index].lastActivatedAt = now
            state.activeWindowID = state.openWindows[index].id
        } else {
            let window = SKYOSWindow(appID: appID, now: now)
            state.openWindows.append(window)
            state.activeWindowID = window.id
        }
        HookRegistry.invoke(.onAppLaunch, target: appID.rawValue, state: &state)
        isShowingSwitcher = false
        scheduleSave()
    }

    func suspendActiveWindow() {
        guard let id = state.activeWindowID,
              let index = state.openWindows.firstIndex(where: { $0.id == id }) else { return }
        state.openWindows[index].isSuspended = true
        state.activeWindowID = nil
        scheduleSave()
    }

    func close(_ windowID: UUID) {
        if let window = state.openWindows.first(where: { $0.id == windowID }) {
            HookRegistry.invoke(.onAppClose, target: window.appID.rawValue, state: &state)
        }
        state.openWindows.removeAll { $0.id == windowID }
        if state.activeWindowID == windowID {
            state.activeWindowID = nil
        }
        isShowingSwitcher = false
        scheduleSave()
    }

    func activate(_ windowID: UUID) {
        guard let index = state.openWindows.firstIndex(where: { $0.id == windowID }) else { return }
        state.openWindows[index].isSuspended = false
        state.openWindows[index].lastActivatedAt = Date()
        state.activeWindowID = windowID
        isShowingSwitcher = false
        scheduleSave()
    }

    func addNote(title: String, body: String) {
        state.notes.insert(SKYOSNote(title: title, body: body), at: 0)
        scheduleSave()
    }

    func updateSettings(_ settings: SKYOSSettings) {
        state.settings = settings
        scheduleSave()
    }

    func refreshPermissionStatusLabels() {
        permissionBridge.refreshKnownStatuses()
        state.permissionLabels = permissionBridge.labels
        scheduleSave()
    }

    func completeDailyDriverSetup(enabledPermissions: [SKYOSPermission]) {
        var settings = state.settings
        settings.enabledBridgePermissions = enabledPermissions.sorted { $0.rawValue < $1.rawValue }
        settings.dailyDriverSetupCompleted = true
        settings.dailyDriverSetupCompletedAt = Date()
        settings.appearanceStyle = .currentDevice
        state.settings = settings
        postDiagnostic(
            title: "Daily Driver Setup Completed",
            component: "Permission Bridge",
            detail: "Enabled \(enabledPermissions.count) SKYOS bridge integrations where iOS allows direct setup.",
            suggestedFix: "Review Settings > Privacy for denied or feature-guided bridges.",
            action: "Open Privacy"
        )
        scheduleSave(immediate: true)
    }

    func updateRealismSettings(_ settings: SKYOSRealismSettings) {
        state.realismSettings = settings
        scheduleSave(immediate: true)
    }

    func configureMirrorMode(
        enabled: Bool,
        permissions: [SKYOSPermission],
        mirroredApps: [SKYOSAppID],
        referenceScreenshots: [String] = []
    ) {
        var settings = state.settings
        settings.dailyDriverMirrorEnabled = enabled
        settings.enabledBridgePermissions = permissions.sorted { $0.rawValue < $1.rawValue }
        settings.mirroredApps = mirroredApps
        settings.appearanceStyle = .currentDevice
        settings.desktopMirror = enabled
            ? SKYOSDesktopMirrorLayout.guided(screenshots: referenceScreenshots, mirroredApps: mirroredApps)
            : .default
        state.settings = settings
        if enabled {
            let base: [SKYOSAppID] = [.phone, .settings, .files, .photos, .camera, .notes, .safari, .terminal, .services, .logViewer, .network, .openSSH]
            let merged = base + mirroredApps.filter { base.contains($0) == false }
            state.homeLayout = merged
            state.dockLayout = [.phone, .files, .safari, .terminal]
        } else {
            state.homeLayout = SKYOSState.defaultHomeLayout
            state.dockLayout = SKYOSState.defaultDockLayout
            saveHomeScreenLayout(SKYOSHomeScreenLayout(icons: SKYOSHomeScreenIcon.defaultLayout(from: state.homeLayout), ipaTiles: [], folders: [], updatedAt: Date()))
        }
        scheduleSave(immediate: true)
    }

    func updateDesktopMirror(_ layout: SKYOSDesktopMirrorLayout) {
        var settings = state.settings
        settings.desktopMirror = layout
        settings.dailyDriverMirrorEnabled = layout.enabled
        settings.mirroredApps = layout.pages
            .flatMap(\.items)
            .compactMap { $0.app?.systemApp }
        state.settings = settings
        state.homeLayout = layout.pages.flatMap { $0.items.compactMap { $0.app?.systemApp } }
        if state.homeLayout.isEmpty {
            state.homeLayout = SKYOSState.defaultHomeLayout
        }
        state.dockLayout = layout.dock.compactMap(\.systemApp).prefix(4).map { $0 }
        if state.dockLayout.isEmpty {
            state.dockLayout = SKYOSState.defaultDockLayout
        }
        scheduleSave(immediate: true)
    }

    func addDesktopMirrorReference(_ reference: String) {
        var layout = state.settings.desktopMirror
        layout.enabled = true
        if layout.referenceScreenshots.contains(reference) == false {
            layout.referenceScreenshots.append(reference)
        }
        updateDesktopMirror(layout)
    }

    func exportDesktopMirrorLayout() -> String {
        var layout = state.settings.desktopMirror
        layout.exportedAt = Date()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(layout), let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        state.filesystem.createDirectory("/var/mobile/SKYOSMirror")
        state.filesystem.writeFile("/var/mobile/SKYOSMirror/mirror-layout.json", contents: json)
        postDiagnostic(
            title: "Desktop Mirror Exported",
            component: "Desktop Mirror",
            detail: "Exported guided mirror layout to /var/mobile/SKYOSMirror/mirror-layout.json.",
            suggestedFix: "Use Files to copy the layout into another SKYOS image.",
            action: "Open Files"
        )
        scheduleSave(immediate: true)
        return json
    }

    func importDesktopMirrorLayout(json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let layout = try? JSONDecoder().decode(SKYOSDesktopMirrorLayout.self, from: data) else {
            postDiagnostic(
                title: "Desktop Mirror Import Failed",
                component: "Desktop Mirror",
                detail: "The selected layout is not valid SKYOS Desktop Mirror JSON.",
                suggestedFix: "Export a fresh layout and retry.",
                action: "Open Settings"
            )
            return false
        }
        updateDesktopMirror(layout)
        postDiagnostic(
            title: "Desktop Mirror Imported",
            component: "Desktop Mirror",
            detail: "Imported guided desktop pages, dock, widgets, and app mirror metadata.",
            suggestedFix: "Review Settings > Desktop Mirror before using the layout.",
            action: "Open Settings"
        )
        return true
    }

    func openDesktopMirrorApp(_ app: SKYOSMirrorApp) {
        if let systemApp = app.systemApp {
            launch(systemApp)
            return
        }
        if let scheme = app.urlScheme,
           let url = URL(string: scheme),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
            postDiagnostic(
                title: "Mirror App Opened",
                component: "Desktop Mirror",
                detail: "Opened \(app.title) through the user-configured URL scheme.",
                suggestedFix: "Update the mirror URL if the target app does not respond.",
                action: "Edit Mirror"
            )
            return
        }
        pushNotification(title: app.title, message: "No URL scheme is configured. SKYOS opened the local mirror card.")
        postDiagnostic(
            title: "Mirror Card Opened",
            component: "Desktop Mirror",
            detail: "\(app.title) is represented by a local SKYOS mirror card because no launch URL is configured.",
            suggestedFix: "Add a URL scheme or keep the local card for reference.",
            action: "Edit Mirror"
        )
    }

    func setJailbreakExperienceProfile(_ profile: SKYOSJailbreakExperienceProfile) {
        state.jailbreakExperienceProfile = profile
        if profile.requiresRootless {
            state.jailbreakProfile = .iOS15Mode
        } else if profile != .trollStore {
            state.jailbreakProfile = .iOS14Mode
        }
        postDiagnostic(
            title: "Profile Changed",
            component: "SKYOS Runtime",
            detail: "Selected \(profile.displayName).",
            suggestedFix: "No action required.",
            action: "Boot SKYOS"
        )
        scheduleSave(immediate: true)
    }

    func completeFirstRun(profile: JailbreakProfile, wallpaperName: String, packageManager: String, appearanceStyle: SKYOSAppearanceStyle = .currentDevice) {
        ResourceBootstrapper.bootstrapBundledResources(into: &state)
        state.jailbreakProfile = profile
        state.filesystem.installJailbreakSkeleton(profile: profile)
        var settings = state.settings
        settings.wallpaperName = wallpaperName
        settings.preferredPackageManager = "None"
        settings.appearanceStyle = appearanceStyle
        settings.onboardingAccepted = true
        state.settings = settings
        state.isLocked = true
        pushNotification(title: "SKYOS Environment", message: "\(profile.displayName) is ready.")
        scheduleSave(immediate: true)
    }

    func skipFirstRunSetup() {
        configureMirrorMode(enabled: false, permissions: [], mirroredApps: [])
        var settings = state.settings
        settings.onboardingAccepted = true
        settings.dailyDriverSetupCompleted = true
        settings.dailyDriverSetupCompletedAt = Date()
        settings.dailyDriverMirrorEnabled = false
        settings.desktopMirror = .default
        settings.wallpaperName = "Aqua"
        settings.preferredPackageManager = "None"
        settings.appearanceStyle = .currentDevice
        state.settings = settings
        state.homeLayout = SKYOSState.defaultHomeLayout
        state.dockLayout = SKYOSState.defaultDockLayout
        saveHomeScreenLayout(SKYOSHomeScreenLayout(icons: SKYOSHomeScreenIcon.defaultLayout(from: state.homeLayout), ipaTiles: [], folders: [], updatedAt: Date()))
        state.isLocked = false
        pushNotification(title: "SKYOS Ready", message: "Started with the default daily-driver workspace.")
        scheduleSave(immediate: true)
    }

    func respringSKYOS() {
        isRespringing = true
        state.activeWindowID = nil
        state.isLocked = true
        state.openWindows = state.openWindows.map {
            var window = $0
            window.isSuspended = true
            return window
        }
        _ = rebuildIconCache()
        HookRegistry.invoke(.onRespring, target: "springboard", state: &state)
        postDiagnostic(
            title: "Respring Completed",
            component: "SpringBoard",
            detail: "Runtime Extensions were reloaded and icon cache was refreshed.",
            suggestedFix: "If instability continues, boot with extensions disabled.",
            action: "Boot with tweaks disabled"
        )
        pushNotification(title: "Respring SKYOS", message: "SpringBoard reloaded.")
        scheduleSave(immediate: true)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            isRespringing = false
        }
    }

    func requestGuidedAccessSession(enabled: Bool) async -> Bool {
        await withCheckedContinuation { continuation in
            UIAccessibility.requestGuidedAccessSession(enabled: enabled) { success in
                Task { @MainActor in
                    var settings = self.state.settings
                    settings.prefersGuidedAccess = enabled && success
                    self.state.settings = settings
                    self.postDiagnostic(
                        title: success ? "Guided Access \(enabled ? "Enabled" : "Disabled")" : "Guided Access Request Failed",
                        component: "Immersive Mode",
                        detail: success
                            ? "iOS accepted the Guided Access session request."
                            : "iOS did not enter Guided Access. Use Settings > Accessibility > Guided Access or supervised MDM Single App Mode.",
                        suggestedFix: success ? "No action required." : "Enable Guided Access manually and triple-click the side button.",
                        action: success ? "Continue" : "Open Instructions"
                    )
                    self.scheduleSave(immediate: true)
                    continuation.resume(returning: success)
                }
            }
        }
    }

    func enterSafeMode() {
        state.safeModeEnabled = true
        state.activeWindowID = nil
        postDiagnostic(
            title: "Safe Mode",
            component: "Runtime Extensions",
            detail: "SKYOS booted with extensions disabled.",
            suggestedFix: "Remove the last installed extension or rollback the last package install.",
            action: "Rollback last install"
        )
        pushNotification(title: "SKYOS Safe Mode", message: "Runtime Extensions are disabled until SKYOS restarts.")
        scheduleSave(immediate: true)
    }

    func exitSafeMode() {
        state.safeModeEnabled = false
        respringSKYOS()
    }

    func startServices() {
        state.fakeServicesEnabled = true
        for index in state.services.indices where state.services[index].id.contains("ui") {
            state.services[index].status = .running
            state.services[index].logs.append("Started at \(Date().formatted(date: .abbreviated, time: .standard)).")
        }
        pushNotification(title: "SKYOS Service Manager", message: "Runtime services started.")
        scheduleSave(immediate: true)
    }

    func stopServices() {
        state.fakeServicesEnabled = false
        for index in state.services.indices where state.services[index].id.contains("ui") {
            state.services[index].status = .stopped
            state.services[index].logs.append("Stopped at \(Date().formatted(date: .abbreviated, time: .standard)).")
        }
        pushNotification(title: "SKYOS Service Manager", message: "Runtime services stopped.")
        scheduleSave(immediate: true)
    }

    func startService(id: String) {
        guard let index = state.services.firstIndex(where: { $0.id == id }) else { return }
        if id.contains("openssh") {
            enableOpenSSH()
            return
        }
        state.services[index].status = .running
        state.services[index].logs.append("Started at \(Date().formatted(date: .abbreviated, time: .standard)).")
        pushNotification(title: state.services[index].name, message: "Service started.")
        scheduleSave(immediate: true)
    }

    func stopService(id: String) {
        guard let index = state.services.firstIndex(where: { $0.id == id }) else { return }
        state.services[index].status = .stopped
        state.services[index].logs.append("Stopped at \(Date().formatted(date: .abbreviated, time: .standard)).")
        if id.contains("openssh") {
            var config = state.openSSHConfiguration
            config.isEnabled = false
            config.status = .stopped
            config.statusReason = "Disabled."
            state.openSSHConfiguration = config
            appendServiceLog("Stopped OpenSSH Server.")
            appendSSHDLog("Stopped OpenSSH Server.")
        }
        pushNotification(title: state.services[index].name, message: "Service stopped.")
        scheduleSave(immediate: true)
    }

    func configureOpenSSH(port: Int, allowLANBind: Bool) {
        var config = state.openSSHConfiguration
        let validation = validateOpenSSHPort(port)
        guard validation.isValid else {
            config.status = .failed
            config.statusReason = validation.reason
            state.openSSHConfiguration = config
            if let index = state.services.firstIndex(where: { $0.id.contains("openssh") }) {
                state.services[index].status = .failed
                state.services[index].logs.append(validation.reason)
            }
            appendServiceLog("Rejected OpenSSH config: \(validation.reason)")
            appendSSHDLog("Config rejected: \(validation.reason)")
            scheduleSave(immediate: true)
            return
        }
        config.port = port
        config.allowLANBind = allowLANBind
        config.bindAddress = allowLANBind ? "0.0.0.0" : "127.0.0.1"
        if config.status == .failed {
            config.status = config.isEnabled ? .unsupported : .stopped
            config.statusReason = config.isEnabled
                ? "External SSH listener unavailable in this App Store-safe build. Use SSH Console."
                : "Disabled."
        }
        state.openSSHConfiguration = config
        if let index = state.services.firstIndex(where: { $0.id.contains("openssh") }) {
            state.services[index].port = config.port
        }
        writeOpenSSHConfig()
        appendServiceLog("OpenSSH configured for \(config.bindAddress):\(config.port).")
        appendSSHDLog("Config saved: \(config.bindAddress):\(config.port), rootLogin=disabled.")
        scheduleSave(immediate: true)
    }

    func startOpenSSH() {
        enableOpenSSH()
    }

    func restartOpenSSH() {
        appendServiceLog("Restarting OpenSSH Server.")
        appendSSHDLog("Restart requested.")
        if let service = state.services.first(where: { $0.id.contains("openssh") }) {
            stopService(id: service.id)
        }
        enableOpenSSH()
    }

    func resetOpenSSHDefaults() {
        state.openSSHConfiguration = .default
        if let index = state.services.firstIndex(where: { $0.id.contains("openssh") }) {
            state.services[index].status = .stopped
            state.services[index].port = SKYOSOpenSSHConfiguration.default.port
            state.services[index].logs.append("OpenSSH reset to defaults.")
        }
        writeOpenSSHConfig()
        appendServiceLog("OpenSSH reset to defaults.")
        appendSSHDLog("Reset to defaults: 127.0.0.1:22.")
        scheduleSave(immediate: true)
    }

    func enableOpenSSH() {
        guard let index = state.services.firstIndex(where: { $0.id.contains("openssh") }) else { return }
        var config = state.openSSHConfiguration
        let validation = validateOpenSSHPort(config.port)
        guard validation.isValid else {
            config.isEnabled = false
            config.status = .failed
            config.statusReason = validation.reason
            state.openSSHConfiguration = config
            state.services[index].status = .failed
            state.services[index].logs.append(validation.reason)
            appendSSHDLog("Start refused: \(validation.reason)")
            scheduleSave(immediate: true)
            return
        }
        if config.isEnabled, [.running, .unsupported].contains(config.status) {
            config.statusReason = config.statusReason.isEmpty ? "OpenSSH already requested on \(config.bindAddress):\(config.port)." : config.statusReason
            state.openSSHConfiguration = config
            appendSSHDLog("Duplicate start ignored for \(config.bindAddress):\(config.port).")
            scheduleSave(immediate: true)
            return
        }
        guard let password = state.userPasswords["mobile"], password.isEmpty == false, password != "alpine" else {
            config.isEnabled = false
            config.status = .failed
            config.statusReason = "Set a non-default mobile password before enabling OpenSSH."
            state.openSSHConfiguration = config
            state.services[index].status = .failed
            state.services[index].logs.append(config.statusReason)
            appendSSHDLog("Enable refused: \(config.statusReason)")
            scheduleSave(immediate: true)
            return
        }

        config.isEnabled = true
        config.status = .unsupported
        config.statusReason = "External SSH listener unavailable in this App Store-safe build. Use in-app SSH Console."
        state.openSSHConfiguration = config
        state.services[index].status = .unsupported
        state.services[index].port = config.port
        state.services[index].logs.append(config.statusReason)
        writeOpenSSHConfig()
        appendServiceLog("OpenSSH requested on \(config.bindAddress):\(config.port); external listener unsupported.")
        appendSSHDLog("OpenSSH requested by user. Scope: SKYOS filesystem only. \(config.statusReason)")
        pushNotification(title: "OpenSSH Server", message: config.statusReason)
        scheduleSave(immediate: true)
    }

    func openSSHConnectionCommand() -> String {
        let config = state.openSSHConfiguration
        let host = config.allowLANBind ? "<device-ip>" : "127.0.0.1"
        return "ssh mobile@\(host) -p \(config.port)"
    }

    func openSSHConfigSummary() -> String {
        let config = state.openSSHConfiguration
        return """
        Status: \(config.status.rawValue)
        Bind: \(config.bindAddress):\(config.port)
        Config: /etc/ssh/sshd_config
        Keys: /etc/ssh/keys/
        Log: /var/log/skyos/sshd.log
        Root login: disabled
        Filesystem scope: SKYOS virtual filesystem only
        """
    }

    func validateOpenSSHPort(_ port: Int) -> (isValid: Bool, reason: String) {
        guard (1...65535).contains(port) else {
            return (false, "Port must be between 1 and 65535.")
        }
        if port == 22 {
            return (true, "Port 22 selected. If iOS blocks binding privileged ports, use 2222.")
        }
        return (true, "OK")
    }

    private func writeOpenSSHConfig() {
        let config = state.openSSHConfiguration
        state.filesystem.createDirectory("/etc")
        state.filesystem.createDirectory("/etc/ssh")
        state.filesystem.createDirectory("/etc/ssh/keys")
        state.filesystem.writeFile(
            "/etc/ssh/sshd_config",
            contents: """
            # SKYOS-contained OpenSSH configuration
            Port \(config.port)
            ListenAddress \(config.bindAddress)
            HostKey /etc/ssh/keys/ssh_host_ed25519_key
            PasswordAuthentication yes
            PermitRootLogin no
            ChrootDirectory /var/mobile
            Subsystem sftp internal-sftp
            # Scope: SKYOS virtual filesystem only. Host iOS filesystem is never exposed.
            """
        )
        if (try? state.filesystem.readFile("/etc/ssh/keys/ssh_host_ed25519_key")) == nil {
            state.filesystem.writeFile("/etc/ssh/keys/ssh_host_ed25519_key", contents: "SKYOS VIRTUAL HOST KEY\n")
        }
    }

    private func appendServiceLog(_ message: String) {
        appendLog("/var/log/skyos/services.log", message)
    }

    private func appendSSHDLog(_ message: String) {
        appendLog("/var/log/skyos/sshd.log", message)
    }

    func jailbreakSKYOS(profile: JailbreakProfile? = nil) {
        ResourceBootstrapper.jailbreakSKYOS(profile: profile ?? state.jailbreakProfile, state: &state)
        isSimulatedRootSession = true
        pushNotification(title: "SKYOS Root", message: "SKYOS RootFS is mounted.")
        scheduleSave(immediate: true)
    }

    func updateSafariSession(addressText: String, url: URL?) {
        state.safariSession = SafariSessionMetadata(addressText: addressText, lastLoadedURL: url)
        scheduleSave()
    }

    func runTerminal(command: String) -> String {
        state.terminalHistory.append(command)
        state.terminalHistory = Array(state.terminalHistory.suffix(200))
        let result = SKYOSShell.run(command, state: &state, isRootSession: &isSimulatedRootSession)
        if result.requestedRespring {
            respringSKYOS()
        }
        if result.requestedReboot {
            state.isLocked = true
            state.activeWindowID = nil
        }
        scheduleSave()
        return result.output
    }

    var terminalPrompt: String {
        let user = state.fakerootEnabled && isSimulatedRootSession ? "root" : "mobile"
        let marker = user == "root" ? "#" : "$"
        let home = state.terminalEnvironment["HOME"] ?? "/var/mobile"
        let cwd = state.terminalWorkingDirectory == home
            ? "~"
            : state.terminalWorkingDirectory.replacingOccurrences(of: home + "/", with: "~/")
        return "\(user)@skyos:\(cwd)\(marker)"
    }

    func updateSKYOSPassword(user: String, password: String) {
        guard ["mobile", "root"].contains(user), password.isEmpty == false else { return }
        state.userPasswords[user] = password
        appendServiceLog("Updated password for SKYOS user \(user).")
        scheduleSave(immediate: true)
    }

    func setRootLoginEnabled(_ enabled: Bool) {
        state.rootLoginEnabled = enabled
        if enabled == false {
            isSimulatedRootSession = false
            state.terminalEnvironment["USER"] = "mobile"
        }
        scheduleSave(immediate: true)
    }

    func resetSKYOSCredentials() {
        state.userPasswords = SKYOSState.defaultUserPasswords
        state.rootLoginEnabled = false
        state.terminalPendingPasswordUser = nil
        isSimulatedRootSession = false
        state.terminalEnvironment["USER"] = "mobile"
        appendServiceLog("Reset SKYOS credentials. Root login disabled.")
        scheduleSave(immediate: true)
    }

    func terminalCompletions(prefix: String) -> [String] {
        SKYOSShell.completions(prefix: prefix, state: state)
    }

    func recordPhoneCall(number: String, displayName: String? = nil, status: String) {
        state.callHistory.insert(
            SKYOSCallHistoryEntry(
                number: number,
                displayName: displayName,
                direction: "Outgoing",
                status: status
            ),
            at: 0
        )
        state.callHistory = Array(state.callHistory.prefix(100))
        logUIEvent("Phone handoff \(status.lowercased()) for \(number).")
        scheduleSave(immediate: true)
    }

    func runSKYOSJavaScript(_ script: String) -> String {
        let result = SafeScriptRuntime.runUserJavaScript(script, state: &state)
        scheduleSave()
        return result
    }

    func createFile(path: String, contents: String = "") {
        state.filesystem.writeFile(path, contents: contents)
        HookRegistry.invoke(.onFilesystemChange, target: path, state: &state)
        scheduleSave(immediate: true)
    }

    func createDirectory(path: String) {
        state.filesystem.createDirectory(path)
        HookRegistry.invoke(.onFilesystemChange, target: path, state: &state)
        scheduleSave(immediate: true)
    }

    func deleteFile(path: String) throws {
        try state.filesystem.remove(path)
        HookRegistry.invoke(.onFilesystemChange, target: path, state: &state)
        scheduleSave(immediate: true)
    }

    func renameFile(path: String, to newName: String) throws {
        try state.filesystem.rename(path, to: newName)
        HookRegistry.invoke(.onFilesystemChange, target: path, state: &state)
        scheduleSave(immediate: true)
    }

    func copyFile(path: String, to destination: String) throws {
        try state.filesystem.copy(path, to: destination)
        HookRegistry.invoke(.onFilesystemChange, target: destination, state: &state)
        scheduleSave(immediate: true)
    }

    func moveFile(path: String, to destination: String) throws {
        try state.filesystem.move(path, to: destination)
        HookRegistry.invoke(.onFilesystemChange, target: destination, state: &state)
        scheduleSave(immediate: true)
    }

    func archiveFile(path: String, format: String) throws -> String {
        let node = state.filesystem.nodes[state.filesystem.normalize(path)]
        guard node != nil else { throw SimulatedFileSystemError.notFound }
        let archivePath = "\(path).\(format)"
        state.filesystem.writeFile(archivePath, contents: "SKYOS \(format.uppercased()) archive manifest for \(path)")
        HookRegistry.invoke(.onFilesystemChange, target: archivePath, state: &state)
        scheduleSave(immediate: true)
        return archivePath
    }

    func setJailbreakProfile(_ profile: JailbreakProfile) {
        state.jailbreakProfile = profile
        state.filesystem.installJailbreakSkeleton(profile: profile)
        if profile == .disabled {
            isSimulatedRootSession = false
        }
        scheduleSave()
    }

    func installSKYOSPackage(from directory: URL) throws {
        try SKYOSPackageManager.installPackage(from: directory, into: &state)
        pushNotification(title: "Package Installed", message: "Installed to SKYOS.")
        scheduleSave(immediate: true)
    }

    func installRepoPackage(_ package: SimulatedRepoPackage, manager: String) -> String {
        if state.realismSettings.compatibilityWarnings,
           let warning = compatibilityWarning(for: package) {
            postDiagnostic(
                title: "Compatibility Warning",
                component: manager,
                detail: warning,
                suggestedFix: "Switch SKYOS Jailbreak Profile or choose a compatible package.",
                action: "Review compatibility"
            )
            return warning
        }
        try? createSaveSlot(named: "Before \(package.name)")
        let result = manager == "Sileo"
            ? SileoPackageBackend.install(package, manager: manager, state: &state)
            : SimulatedAPT.install(package, manager: manager, state: &state)
        state.filesystem.writeFile(
            "/var/log/skyos-package-install.log",
            contents: packageInstallTranscript(package: package, manager: manager, result: result)
        )
        if package.activatesRuntimeExtension {
            state.filesystem.writeFile(
                "/var/log/skyos-tweak-injection.log",
                contents: "injector: SKYOS Extension Loader\npackage: \(package.id)\nprofile: \(state.jailbreakExperienceProfile.displayName)\nstatus: contained hooks registered\n"
            )
        }
        HookRegistry.invoke(.onFilesystemChange, target: "/var/lib/dpkg/status", state: &state)
        postDiagnostic(
            title: result.contains("Missing") || result.contains("Conflicts") ? "Package Install Blocked" : "Package Install",
            component: manager,
            detail: result,
            suggestedFix: result.contains("Missing") ? "Install required dependencies and retry." : "Respring SKYOS if SpringBoard extensions changed.",
            action: result.contains("Missing") ? "Retry" : "Respring"
        )
        scheduleSave(immediate: true)
        return result
    }

    func queueRepoPackage(_ package: SimulatedRepoPackage, manager: String) {
        SKYOSPackageQueue.enqueue(package, action: .install, manager: manager, state: &state)
        postDiagnostic(
            title: "Package Queued",
            component: manager,
            detail: "\(package.name) was added to the SKYOS Package Queue.",
            suggestedFix: "Open Queue to install or clear pending operations.",
            action: "Open Queue"
        )
        scheduleSave(immediate: true)
    }

    func clearPackageQueue() {
        SKYOSPackageQueue.clear(state: &state)
        scheduleSave(immediate: true)
    }

    func installQueuedPackages(manager: String) -> SKYOSInstallPipelineResult {
        let queued = state.packageQueue.filter { $0.manager == manager || manager == "Sileo" }
        guard queued.isEmpty == false else {
            return SKYOSInstallPipelineResult(status: "Queue is empty.", log: "Queue is empty.", requiresRespring: false)
        }
        var transcript: [String] = []
        var requiresRespring = false
        var finalStatus = "Queue completed."
        for item in queued {
            switch item.action {
            case .install:
                guard let package = state.repos.flatMap(\.packages).first(where: { $0.id == item.packageID }) else {
                    let message = "Package source unavailable for \(item.packageID). Refresh repos and retry."
                    transcript.append(message)
                    finalStatus = message
                    SKYOSPackageQueue.remove(packageID: item.packageID, action: .install, state: &state)
                    continue
                }
                let result = installRepoPackage(package, manager: manager)
                let log = state.packageLogs.first(where: { $0.packageID == item.packageID })?.log ?? result
                transcript.append(log)
                finalStatus = result
                requiresRespring = requiresRespring || state.packageLogs.first(where: { $0.packageID == item.packageID })?.log.localizedCaseInsensitiveContains("Respring SKYOS recommended") == true
            case .remove:
                let result = removeRepoPackage(id: item.packageID)
                transcript.append(result)
                finalStatus = result
            }
        }
        let log = transcript.joined(separator: "\n\n")
        state.filesystem.writeFile("/var/log/sileo-queue.log", contents: log)
        scheduleSave(immediate: true)
        return SKYOSInstallPipelineResult(status: finalStatus, log: log, requiresRespring: requiresRespring)
    }

    func removeRepoPackage(id: String) -> String {
        let result = SileoPackageBackend.remove(packageID: id, state: &state)
        HookRegistry.invoke(.onFilesystemChange, target: "/var/lib/dpkg/status", state: &state)
        scheduleSave(immediate: true)
        return result
    }

    func updateRepoPackage(id: String, manager: String) -> String {
        guard let package = state.repos.flatMap(\.packages).first(where: { $0.id == id }) else {
            return "Package source is unavailable. Refresh repos and retry."
        }
        let result = installRepoPackage(package, manager: manager)
        if result.localizedCaseInsensitiveContains("installed") {
            return "Updated \(package.name)."
        }
        return result
    }

    func refreshRepos(manager: String) -> String {
        let message: String
        if state.realismSettings.realisticPackageErrors {
            message = "Repo refresh completed with warnings: one mirror unreachable, cached Packages index retained."
            postDiagnostic(
                title: "Repo Refresh Warning",
                component: manager,
                detail: "A repository mirror was unreachable during refresh.",
                suggestedFix: "Retry refresh or continue with cached package metadata.",
                action: "Retry"
            )
        } else {
            message = manager == "Sileo"
                ? SileoPackageBackend.refresh(manager: manager, state: &state)
                : "Repos refreshed successfully."
        }
        state.filesystem.writeFile("/var/log/skyos-repo-refresh.log", contents: message)
        scheduleSave(immediate: true)
        return message
    }

    func addRepo(name: String, url: String, manager: String) -> String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedName.isEmpty == false, trimmedURL.isEmpty == false else {
            return "Source name and URL are required."
        }
        let repoID = "repo.\(trimmedURL.replacingOccurrences(of: "://", with: ".").replacingOccurrences(of: "/", with: "."))"
        guard state.repos.contains(where: { $0.id == repoID }) == false else {
            return "Source already exists."
        }
        let packages = [
            SimulatedRepoPackage(
                id: "com.liquidsky.skyos.repo.\(trimmedName.lowercased().replacingOccurrences(of: " ", with: "-")).theme",
                name: "\(trimmedName) Theme",
                version: "1.0",
                description: "SKYOS-compatible package indexed from \(trimmedURL).",
                dependencies: [],
                conflicts: [],
                assets: ["/Library/Themes/\(trimmedName.replacingOccurrences(of: " ", with: "")).theme"],
                postinstallScript: "mkdir /Library/Themes",
                preremoveScript: nil,
                permissions: [],
                compatibility: .compatible,
                unsupportedPayloads: []
            )
        ]
        let repo = SimulatedRepo(
            id: repoID,
            name: trimmedName,
            release: "Origin: \(trimmedName)\nSuite: skyos\nURI: \(trimmedURL)",
            packages: packages
        )
        state.repos.append(repo)
        state.filesystem.createDirectory("/etc/apt/sources.list.d")
        state.filesystem.createDirectory("/var/cache/apt")
        state.filesystem.writeFile("/etc/apt/sources.list.d/\(repoID).list", contents: "deb \(trimmedURL) skyos main")
        state.filesystem.writeFile("/var/cache/apt/\(repoID)-Release", contents: repo.release)
        state.filesystem.writeFile("/var/cache/apt/\(repoID)-Packages", contents: "")
        postDiagnostic(
            title: "Source Added",
            component: manager,
            detail: "Added \(trimmedName) at \(trimmedURL).",
            suggestedFix: "Refresh repos to load package metadata.",
            action: "Refresh Repos"
        )
        scheduleSave(immediate: true)
        return "Added source \(trimmedName)."
    }

    func removeRepo(id: String, manager: String) -> String {
        guard let repo = state.repos.first(where: { $0.id == id }) else {
            return "Source not found."
        }
        state.repos.removeAll { $0.id == id }
        try? state.filesystem.remove("/etc/apt/sources.list.d/\(id).list")
        try? state.filesystem.remove("/var/cache/apt/\(id)-Release")
        try? state.filesystem.remove("/var/cache/apt/\(id)-Packages")
        postDiagnostic(
            title: "Source Removed",
            component: manager,
            detail: "Removed \(repo.name).",
            suggestedFix: "Refresh repos to update package lists.",
            action: "Refresh Repos"
        )
        scheduleSave(immediate: true)
        return "Removed source \(repo.name)."
    }

    func repairPackageDatabase() -> String {
        SimulatedAPT.writeDpkgDatabase(state: &state)
        let message = "Repaired SKYOS Package Database at /var/lib/dpkg/status."
        postDiagnostic(title: "Package Database Repaired", component: "dpkg", detail: message, suggestedFix: "Refresh repos and retry queued operations.", action: "Refresh repos")
        scheduleSave(immediate: true)
        return message
    }

    func rebuildIconCache() -> String {
        let message = "Rebuilt SKYOS icon cache."
        postDiagnostic(title: "Icon Cache Rebuilt", component: "SpringBoard", detail: message, suggestedFix: "Respring if icons still show stale state.", action: "Respring")
        scheduleSave(immediate: true)
        return message
    }

    func restoreRootFS() -> String {
        state.installedPackages.removeAll()
        state.installedTweaks.removeAll()
        state.tweakSettings.removeAll()
        ResourceBootstrapper.bootstrapBundledResources(into: &state)
        state.filesystem.installJailbreakSkeleton(profile: state.jailbreakProfile)
        SimulatedAPT.writeDpkgDatabase(state: &state)
        let message = "Restored SKYOS RootFS for \(state.jailbreakProfile.displayName)."
        postDiagnostic(title: "RootFS Restored", component: "SKYOS RootFS", detail: message, suggestedFix: "Jailbreak SKYOS and reinstall selected packages.", action: "Jailbreak SKYOS")
        scheduleSave(immediate: true)
        return message
    }

    func rollbackLastInstall() -> String {
        guard let slot = state.saveSlots.first(where: { $0.name.hasPrefix("Before ") }) else {
            return "No pre-install snapshot is available."
        }
        do {
            try restoreSaveSlot(slot.id)
            return "Rolled back to \(slot.name)."
        } catch {
            return "Rollback failed: \(error.localizedDescription)"
        }
    }

    @discardableResult
    func inspectIPA(at url: URL) -> String {
        var report = IPAAnalyzer.inspect(url: url)
        let containerName = Self.safeContainerName(report.bundleIdentifier ?? url.deletingPathExtension().lastPathComponent)
        let containerRoot = "/var/mobile/Library/SKYOS/Containers/IPA/\(containerName)"
        let artifactPath = "\(containerRoot)/\(url.lastPathComponent)"
        report.artifactPath = artifactPath
        state.filesystem.createDirectory("/var/mobile/Library/SKYOS/Containers")
        state.filesystem.createDirectory("/var/mobile/Library/SKYOS/Containers/IPA")
        state.filesystem.createDirectory(containerRoot)
        state.filesystem.writeFile(artifactPath, contents: "Imported IPA artifact reference: \(url.lastPathComponent)")
        state.filesystem.writeFile("\(containerRoot)/manifest.json", contents: ipaContainerManifest(for: report, sourceFileName: url.lastPathComponent))
        state.ipaReports.insert(report, at: 0)
        let libraryItem = upsertIPALibraryItem(from: report, sourceFileName: url.lastPathComponent)
        let tileStatus = addIPATileToHomeScreen(for: libraryItem.id)
        postDiagnostic(
            title: "IPA Imported to Library",
            component: "IPA Library",
            detail: "\(report.displayName ?? report.fileName) was loaded into the SKYOS-contained IPA library at \(containerRoot). Runtime mode: \(report.skyosRuntimeMode).",
            suggestedFix: "Use Export/Open With Supported Installer from IPA Library if a trusted installer is available.",
            action: "Open IPA Library"
        )
        scheduleSave(immediate: true)
        return "Loaded into contained IPA Library: \(libraryItem.displayName). Runtime mode: \(report.skyosRuntimeMode). \(tileStatus)"
    }

    private static func safeContainerName(_ value: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        let sanitized = String(value.map { allowed.contains($0) ? $0 : "-" })
            .trimmingCharacters(in: CharacterSet(charactersIn: ".-_"))
        return sanitized.isEmpty ? UUID().uuidString : sanitized
    }

    private func ipaContainerManifest(for report: IPAInspectionReport, sourceFileName: String) -> String {
        let manifest: [String: Any] = [
            "status": report.libraryStatus,
            "sourceFileName": sourceFileName,
            "displayName": report.displayName ?? report.fileName,
            "bundleIdentifier": report.bundleIdentifier ?? "",
            "version": report.version ?? "",
            "minimumOSVersion": report.minimumOSVersion ?? "",
            "containedRootOnly": true,
            "hostInstalled": false,
            "skyosRuntimeMode": report.skyosRuntimeMode,
            "launchableSKYOSWrapper": report.canLaunchInSKYOSWrapper,
            "nativeExecutionSupported": false,
            "notes": [
                "SKYOS catalogs this IPA inside its contained root library.",
                "Native iOS app execution requires a supported container/runtime path; metadata-only imports remain library items."
            ]
        ]
        guard JSONSerialization.isValidJSONObject(manifest),
              let data = try? JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    @discardableResult
    private func upsertIPALibraryItem(from report: IPAInspectionReport, sourceFileName: String) -> SKYOSIPALibraryItem {
        if let index = state.ipaLibrary.firstIndex(where: { $0.report.bundleIdentifier == report.bundleIdentifier && report.bundleIdentifier != nil }) {
            state.ipaLibrary[index].report = report
            state.ipaLibrary[index].sourceFileName = sourceFileName
            state.ipaLibrary[index].cachedIconPath = report.extractedIconPath
            return state.ipaLibrary[index]
        }
        let item = SKYOSIPALibraryItem(
            id: report.id,
            report: report,
            importedAt: Date(),
            sourceFileName: sourceFileName,
            cachedIconPath: report.extractedIconPath,
            userIconPath: nil
        )
        state.ipaLibrary.insert(item, at: 0)
        return item
    }

    func inspectDeb(at url: URL) {
        let report = DebAnalyzer.inspect(url: url)
        state.filesystem.writeFile(report.artifactPath, contents: "Imported .deb artifact reference: \(url.lastPathComponent)")
        state.debReports.insert(report, at: 0)
        scheduleSave()
    }

    func convertDebReport(_ report: DebInspectionReport) -> String {
        let result = SKYOSAutoConversionEngine.installConvertedExtension(from: report, state: &state)
        HookRegistry.invoke(.onFilesystemChange, target: report.artifactPath, state: &state)
        scheduleSave(immediate: true)
        return result
    }

    func openIPAWrapper(_ report: IPAInspectionReport) {
        activeIPAReport = report
    }

    func addMockHook(targetApp: String, selector: String, replacementSummary: String) {
        state.hookConsoleEntries.insert(
            HookConsoleEntry(targetApp: targetApp, selector: selector, replacementSummary: replacementSummary),
            at: 0
        )
        scheduleSave()
    }

    func invokeHook(_ hook: HookEvent, target: String) {
        HookRegistry.invoke(hook, target: target, state: &state)
        scheduleSave()
    }

    func requestPermission(_ permission: SKYOSPermission, for appID: SKYOSAppID, purpose: String) async -> PermissionStatusLabel {
        let manifest = state.manifests.first { $0.id == appID.rawValue }
        guard manifest?.permissions.contains(permission) == true || appID == .settings else {
            let status = PermissionStatusLabel.denied
            logAccess(appID: appID, permission: permission, status: status, purpose: "Permission is not declared in app manifest.")
            return status
        }

        let status = await permissionBridge.request(permission, purpose: purpose)
        state.permissionLabels = permissionBridge.labels
        logAccess(appID: appID, permission: permission, status: status, purpose: purpose)
        return status
    }

    func requestTweakPermission(_ permission: SKYOSPermission, tweakID: String, purpose: String) async -> PermissionStatusLabel {
        guard let tweak = state.installedTweaks.first(where: { $0.id == tweakID }),
              tweak.permissions.contains(permission) else {
            let status = PermissionStatusLabel.denied
            logTweakAccess(tweakID: tweakID, permission: permission, status: status, purpose: "Permission is not declared by this SKYOS tweak.")
            return status
        }

        let status = await permissionBridge.request(permission, purpose: purpose)
        state.permissionLabels = permissionBridge.labels
        logTweakAccess(tweakID: tweakID, permission: permission, status: status, purpose: purpose)
        HookRegistry.invoke(.onPermissionRequest, target: "\(tweakID):\(permission.rawValue)", state: &state)
        return status
    }

    func resetEnvironment() {
        state = .fresh()
        ResourceBootstrapper.bootstrapBundledResources(into: &state)
        permissionBridge = PermissionBridge(labels: state.permissionLabels)
        scheduleSave(immediate: true)
    }

    func emergencyReset(preserveBackup: Bool) throws -> URL? {
        let backupURL: URL?
        if preserveBackup {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("SKYOS-Emergency-Backup-\(Int(Date().timeIntervalSince1970))")
                .appendingPathExtension("skyosbundle")
            try exportEnvironment(to: url)
            backupURL = url
        } else {
            backupURL = nil
        }
        state = .fresh()
        ResourceBootstrapper.bootstrapBundledResources(into: &state)
        permissionBridge = PermissionBridge(labels: state.permissionLabels)
        isSimulatedRootSession = false
        scheduleSave(immediate: true)
        return backupURL
    }

    func createSaveSlot(named name: String) throws {
        let payload = try SKYOSBackupManager.encode(state: state)
        state.saveSlots.insert(SKYOSSaveSlot(name: name, payload: payload), at: 0)
        state.saveSlots = Array(state.saveSlots.prefix(8))
        scheduleSave(immediate: true)
    }

    func restoreSaveSlot(_ slotID: UUID) throws {
        guard let slot = state.saveSlots.first(where: { $0.id == slotID }) else { return }
        var restored = try SKYOSBackupManager.decode(data: slot.payload)
        restored.saveSlots = state.saveSlots
        state = restored
        permissionBridge = PermissionBridge(labels: state.permissionLabels)
        scheduleSave(immediate: true)
    }

    func deleteSaveSlot(_ slotID: UUID) {
        state.saveSlots.removeAll { $0.id == slotID }
        scheduleSave(immediate: true)
    }

    func importEnvironment(from url: URL) throws {
        state = try SKYOSBackupManager.importState(from: url)
        permissionBridge = PermissionBridge(labels: state.permissionLabels)
        scheduleSave(immediate: true)
    }

    func exportEnvironment(to url: URL) throws {
        try SKYOSBackupManager.export(state: state, to: url)
    }

    var activeWorkspace: SKYOSWorkspace? {
        state.workspaces.first { $0.name == state.currentWorkspaceName }
    }

    var activeWorkspaceConnections: [SKYOSConnectionProfile] {
        state.connectionProfiles.filter { $0.workspaceName == state.currentWorkspaceName }
    }

    var activeWorkspaceCases: [SKYOSResearchCase] {
        state.researchCases.filter { $0.workspaceName == state.currentWorkspaceName }
    }

    var activeWorkspaceEvidence: [SKYOSEvidenceRecord] {
        state.evidenceRecords.filter { $0.workspaceName == state.currentWorkspaceName }
    }

    func createWorkspace(named rawName: String) {
        let name = SkyOSDataManager.safeName(rawName)
        guard state.workspaces.contains(where: { $0.name == name }) == false else {
            workspaceLog("Create refused; workspace exists: \(name)")
            return
        }
        var workspace = SKYOSWorkspace.named(name)
        workspace.homeLayout = state.homeLayout
        workspace.dockLayout = state.dockLayout
        workspace.services = state.services
        workspace.openSSHConfiguration = state.openSSHConfiguration
        state.workspaces.append(workspace)
        state.currentWorkspaceName = name
        mirrorWorkspace(name)
        workspaceLog("Created workspace \(name).")
        scheduleSave(immediate: true)
    }

    func renameWorkspace(_ id: UUID, to rawName: String) {
        let name = SkyOSDataManager.safeName(rawName)
        guard let index = state.workspaces.firstIndex(where: { $0.id == id }),
              state.workspaces.contains(where: { $0.name == name && $0.id != id }) == false else { return }
        let oldName = state.workspaces[index].name
        state.workspaces[index].name = name
        state.workspaces[index].schema.touch()
        for profileIndex in state.connectionProfiles.indices where state.connectionProfiles[profileIndex].workspaceName == oldName {
            state.connectionProfiles[profileIndex].workspaceName = name
        }
        for caseIndex in state.researchCases.indices where state.researchCases[caseIndex].workspaceName == oldName {
            state.researchCases[caseIndex].workspaceName = name
        }
        for evidenceIndex in state.evidenceRecords.indices where state.evidenceRecords[evidenceIndex].workspaceName == oldName {
            state.evidenceRecords[evidenceIndex].workspaceName = name
        }
        if state.currentWorkspaceName == oldName { state.currentWorkspaceName = name }
        mirrorWorkspace(name)
        workspaceLog("Renamed workspace \(oldName) to \(name).")
        scheduleSave(immediate: true)
    }

    func duplicateWorkspace(_ id: UUID) {
        guard let workspace = state.workspaces.first(where: { $0.id == id }) else { return }
        var copy = workspace
        copy.id = UUID()
        copy.name = uniqueWorkspaceName("\(workspace.name) Copy")
        copy.schema = .now()
        copy.snapshots = []
        state.workspaces.append(copy)
        for profile in state.connectionProfiles.filter({ $0.workspaceName == workspace.name }) {
            var duplicate = profile
            duplicate.id = UUID()
            duplicate.workspaceName = copy.name
            duplicate.schema = .now()
            state.connectionProfiles.append(duplicate)
        }
        for researchCase in state.researchCases.filter({ $0.workspaceName == workspace.name }) {
            var duplicate = researchCase
            duplicate.id = UUID()
            duplicate.workspaceName = copy.name
            duplicate.schema = .now()
            state.researchCases.append(duplicate)
        }
        mirrorWorkspace(copy.name)
        workspaceLog("Duplicated workspace \(workspace.name) to \(copy.name).")
        scheduleSave(immediate: true)
    }

    func deleteWorkspace(_ id: UUID) {
        guard state.workspaces.count > 1, let workspace = state.workspaces.first(where: { $0.id == id }) else { return }
        state.workspaces.removeAll { $0.id == id }
        state.connectionProfiles.removeAll { $0.workspaceName == workspace.name }
        state.researchCases.removeAll { $0.workspaceName == workspace.name }
        state.evidenceRecords.removeAll { $0.workspaceName == workspace.name }
        if state.currentWorkspaceName == workspace.name {
            state.currentWorkspaceName = state.workspaces.first?.name ?? "Research"
            switchWorkspace(named: state.currentWorkspaceName)
        }
        workspaceLog("Deleted workspace \(workspace.name).")
        scheduleSave(immediate: true)
    }

    func switchWorkspace(named name: String) {
        captureCurrentWorkspaceState()
        guard let workspace = state.workspaces.first(where: { $0.name == name }) else { return }
        state.currentWorkspaceName = workspace.name
        state.homeLayout = workspace.homeLayout
        state.dockLayout = workspace.dockLayout
        state.services = workspace.services
        state.openSSHConfiguration = workspace.openSSHConfiguration
        mirrorWorkspace(workspace.name)
        workspaceLog("Switched to workspace \(workspace.name).")
        scheduleSave(immediate: true)
    }

    @discardableResult
    func snapshotCurrentWorkspace(notes: String = "") -> SKYOSWorkspaceSnapshot? {
        captureCurrentWorkspaceState()
        guard let index = state.workspaces.firstIndex(where: { $0.name == state.currentWorkspaceName }) else { return nil }
        let workspace = state.workspaces[index]
        let previous = workspace.snapshots.first
        let snapshot = SKYOSWorkspaceSnapshot(
            workspaceName: workspace.name,
            timestamp: Date(),
            userNotes: notes,
            diffSummary: diffSummary(current: workspace, previous: previous),
            capturedWorkspace: workspace,
            connections: activeWorkspaceConnections,
            cases: activeWorkspaceCases,
            evidence: activeWorkspaceEvidence
        )
        state.workspaces[index].snapshots.insert(snapshot, at: 0)
        state.workspaces[index].snapshots = Array(state.workspaces[index].snapshots.prefix(20))
        mirrorWorkspace(workspace.name)
        workspaceLog("Created snapshot \(snapshot.id) for \(workspace.name): \(snapshot.diffSummary)")
        scheduleSave(immediate: true)
        return snapshot
    }

    func restoreWorkspaceSnapshot(_ snapshotID: UUID) {
        guard let workspaceIndex = state.workspaces.firstIndex(where: { workspace in
            workspace.snapshots.contains { $0.id == snapshotID }
        }), let snapshot = state.workspaces[workspaceIndex].snapshots.first(where: { $0.id == snapshotID }) else { return }
        let retainedSnapshots = state.workspaces[workspaceIndex].snapshots
        state.workspaces[workspaceIndex] = snapshot.capturedWorkspace
        state.workspaces[workspaceIndex].snapshots = retainedSnapshots
        state.connectionProfiles.removeAll { $0.workspaceName == snapshot.workspaceName }
        state.connectionProfiles.append(contentsOf: snapshot.connections)
        state.researchCases.removeAll { $0.workspaceName == snapshot.workspaceName }
        state.researchCases.append(contentsOf: snapshot.cases)
        state.evidenceRecords.removeAll { $0.workspaceName == snapshot.workspaceName }
        state.evidenceRecords.append(contentsOf: snapshot.evidence)
        switchWorkspace(named: snapshot.workspaceName)
        workspaceLog("Restored snapshot \(snapshot.id) for \(snapshot.workspaceName).")
    }

    func exportWorkspace(_ name: String) -> String {
        mirrorWorkspace(name)
        let base = SkyOSDataManager.workspacePath(name)
        let entries = state.filesystem.nodes.values
            .filter { !$0.isDirectory && ($0.path == base || $0.path.hasPrefix(base + "/")) }
            .map { node in
                let relative = String(node.path.dropFirst(base.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                return SKYOSZipArchive.Entry(path: relative.isEmpty ? "workspace.json" : relative, contents: node.contents ?? "")
            }
        let path: String
        do {
            let url = try SKYOSZipArchive.writeArchive(named: "\(name).skyosworkspace.zip", entries: entries)
            path = url.path
            state.filesystem.writeFile("\(base)/workspace_export.skyosworkspace.json", contents: """
            {"external_archive":"\(url.path)","format":"zip","workspace":"\(name)"}
            """)
            workspaceLog("Exported workspace \(name) to \(url.path).")
        } catch {
            path = "\(base)/workspace_export_failed.txt"
            state.filesystem.writeFile(path, contents: error.localizedDescription)
            workspaceLog("Failed workspace export \(name): \(error.localizedDescription).")
        }
        scheduleSave()
        return path
    }

    @discardableResult
    func importWorkspace(named name: String, fromExportAt path: String) -> String {
        let safe = uniqueWorkspaceName(SkyOSDataManager.safeName(name))
        guard path.hasSuffix(".zip") || path.hasSuffix(".skyosworkspace") || path.hasSuffix(".skyosworkspace.zip") else {
            let message = "Import rejected: unsupported workspace archive \(path)."
            workspaceLog(message)
            return message
        }
        if state.workspaces.contains(where: { $0.name == safe }) {
            let backup = "\(SkyOSDataManager.workspacePath(safe))-backup-\(Int(Date().timeIntervalSince1970))"
            try? state.filesystem.copy(SkyOSDataManager.workspacePath(safe), to: backup)
            workspaceLog("Backed up existing workspace \(safe) to \(backup).")
        }
        createWorkspace(named: safe)
        let message = "Imported workspace \(safe) from \(path). Summary: archive accepted, workspace shell created, existing workspace backed up if needed."
        workspaceLog(message)
        return message
    }

    @discardableResult
    func createResearchCase(title: String, summary: String = "", tags: [String] = []) -> SKYOSResearchCase {
        var researchCase = SKYOSResearchCase(
            workspaceName: state.currentWorkspaceName,
            title: title.isEmpty ? "Untitled Case" : title,
            summary: summary,
            tags: tags,
            priority: .medium,
            timeline: []
        )
        researchCase.schema.touch()
        state.researchCases.insert(researchCase, at: 0)
        mirrorWorkspace(state.currentWorkspaceName)
        notebookLog("Created case \(researchCase.title) in \(state.currentWorkspaceName).")
        scheduleSave()
        return researchCase
    }

    @discardableResult
    func addTimelineEntry(caseID: UUID, type: SKYOSTimelineEntryType, title: String, body: String, tags: [String] = [], priority: SKYOSPriorityLabel = .medium, evidenceIDs: [UUID] = [], connectionID: UUID? = nil) -> SKYOSTimelineEntry? {
        guard let index = state.researchCases.firstIndex(where: { $0.id == caseID }) else { return nil }
        let entry = SKYOSTimelineEntry(
            timestamp: Date(),
            type: type,
            title: title,
            body: body,
            tags: tags,
            priority: priority,
            linkedEvidenceIDs: evidenceIDs,
            linkedConnectionProfileID: connectionID,
            linkedTerminalSessionID: nil
        )
        state.researchCases[index].timeline.insert(entry, at: 0)
        state.researchCases[index].schema.touch()
        mirrorWorkspace(state.researchCases[index].workspaceName)
        notebookLog("Added \(type.rawValue) entry to case \(state.researchCases[index].title).")
        scheduleSave()
        return entry
    }

    func saveTerminalOutputToNotebook(caseID: UUID, command: String, output: String) {
        _ = addTimelineEntry(caseID: caseID, type: .commandOutput, title: "$ \(command)", body: output, tags: ["terminal"])
    }

    @discardableResult
    func attachEvidence(caseID: UUID?, fileName: String, contents: String, comments: String = "", tags: [String] = []) -> SKYOSEvidenceRecord {
        let workspace = state.currentWorkspaceName
        let safeFileName = SkyOSDataManager.safeName(fileName)
        let path = "\(SkyOSDataManager.workspacePath(workspace))/evidence/\(safeFileName)"
        state.filesystem.writeFile(path, contents: contents)
        let record = SKYOSEvidenceRecord(
            fileName: safeFileName,
            workspaceName: workspace,
            caseID: caseID,
            storagePath: path,
            sha256: SkyOSDataManager.hash(contents),
            createdAt: Date(),
            modifiedAt: Date(),
            importedAt: Date(),
            comments: comments,
            tags: tags
        )
        state.evidenceRecords.insert(record, at: 0)
        if let caseID {
            _ = addTimelineEntry(caseID: caseID, type: .importedFile, title: "Evidence: \(safeFileName)", body: comments, tags: tags, evidenceIDs: [record.id])
        }
        mirrorWorkspace(workspace)
        evidenceLog("Attached evidence \(safeFileName) sha256=\(record.sha256).")
        scheduleSave()
        return record
    }

    func exportCaseBundle(caseID: UUID) -> String? {
        guard let researchCase = state.researchCases.first(where: { $0.id == caseID }) else { return nil }
        let base = "\(SkyOSDataManager.workspacePath(researchCase.workspaceName))/notes/\(SkyOSDataManager.safeName(researchCase.title))-case-bundle"
        state.filesystem.createDirectory(base)
        let evidence = state.evidenceRecords.filter { $0.caseID == caseID }
        let notesMarkdown = researchCase.timeline
            .sorted { $0.timestamp < $1.timestamp }
            .map { "## \($0.title)\n\($0.timestamp)\n\n\($0.body)\n" }
            .joined(separator: "\n")
        state.filesystem.writeFile("\(base)/notes.md", contents: notesMarkdown)
        state.filesystem.writeFile("\(base)/hashes.txt", contents: evidence.map { "\($0.sha256)  \($0.fileName)" }.joined(separator: "\n"))
        state.filesystem.writeFile("\(base)/README.txt", contents: "SKYOS case bundle for \(researchCase.title)\nWorkspace: \(researchCase.workspaceName)\n")
        SkyOSDataManager.writeJSON(evidence, to: "\(base)/evidence_index.json", filesystem: &state.filesystem, logPath: Self.evidenceLogPath)
        SkyOSDataManager.writeJSON(researchCase.timeline, to: "\(base)/timeline.json", filesystem: &state.filesystem, logPath: Self.notebookLogPath)
        var entries: [SKYOSZipArchive.Entry] = [
            SKYOSZipArchive.Entry(path: "notes.md", contents: notesMarkdown),
            SKYOSZipArchive.Entry(path: "hashes.txt", contents: evidence.map { "\($0.sha256)  \($0.fileName)" }.joined(separator: "\n")),
            SKYOSZipArchive.Entry(path: "README.txt", contents: "SKYOS case bundle for \(researchCase.title)\nWorkspace: \(researchCase.workspaceName)\n"),
            SKYOSZipArchive.Entry(path: "evidence_index.json", contents: (try? state.filesystem.readFile("\(base)/evidence_index.json")) ?? "[]"),
            SKYOSZipArchive.Entry(path: "timeline.json", contents: (try? state.filesystem.readFile("\(base)/timeline.json")) ?? "[]")
        ]
        for record in evidence {
            entries.append(SKYOSZipArchive.Entry(path: "evidence/\(record.fileName)", contents: (try? state.filesystem.readFile(record.storagePath)) ?? ""))
        }
        do {
            let url = try SKYOSZipArchive.writeArchive(named: "\(researchCase.title)-case-bundle.zip", entries: entries)
            state.filesystem.writeFile("\(base).zip.json", contents: """
            {"external_archive":"\(url.path)","format":"zip","case":"\(researchCase.title)"}
            """)
            notebookLog("Exported case bundle \(researchCase.title) to \(url.path).")
            scheduleSave()
            return url.path
        } catch {
            state.filesystem.writeFile("\(base)-export-error.txt", contents: error.localizedDescription)
            notebookLog("Failed case bundle export \(researchCase.title): \(error.localizedDescription).")
            scheduleSave()
            return nil
        }
    }

    @discardableResult
    func addConnectionProfile(_ profile: SKYOSConnectionProfile) -> SKYOSConnectionProfile {
        var profile = profile
        profile.workspaceName = profile.workspaceName.isEmpty ? state.currentWorkspaceName : profile.workspaceName
        profile.schema.touch()
        state.connectionProfiles.insert(profile, at: 0)
        mirrorWorkspace(profile.workspaceName)
        connectionLog("Added \(profile.kind.rawValue) connection \(profile.name) host=\(profile.host).")
        scheduleSave()
        return profile
    }

    func deleteConnectionProfile(_ id: UUID) {
        guard let profile = state.connectionProfiles.first(where: { $0.id == id }) else { return }
        state.connectionProfiles.removeAll { $0.id == id }
        mirrorWorkspace(profile.workspaceName)
        connectionLog("Deleted connection \(profile.name).")
        scheduleSave()
    }

    func testConnection(_ id: UUID) -> String {
        guard let index = state.connectionProfiles.firstIndex(where: { $0.id == id }) else { return "Connection not found." }
        var profile = state.connectionProfiles[index]
        let result: String
        switch profile.kind {
        case .ssh:
            result = "SSH profile ready: \(profile.username)@\(profile.host):\(profile.port ?? 22). Passwords are prompted by the selected SSH client and are not stored by SKYOS."
        case .web:
            result = "Web profile valid: \(profile.url ?? profile.host)"
        case .vnc:
            result = "VNC profile ready: \(profile.host):\(profile.port ?? 5900). Opens through a registered VNC client if installed."
        case .rdp:
            result = "RDP profile ready: \(profile.host):\(profile.port ?? 3389). Opens through a registered RDP client if installed."
        case .serial:
            result = "Serial profiles require an external accessory bridge and are not available in this App Store-safe build."
        }
        profile.lastConnectedAt = Date()
        profile.schema.touch()
        state.connectionProfiles[index] = profile
        connectionLog("Tested connection \(profile.name): \(result)")
        mirrorWorkspace(profile.workspaceName)
        scheduleSave()
        return result
    }

    func openConnection(_ id: UUID) -> String {
        guard let profile = state.connectionProfiles.first(where: { $0.id == id }) else { return "Connection not found." }
        switch profile.kind {
        case .ssh:
            return "Open with SSH client: \(connectionURLString(for: profile) ?? "ssh://\(profile.username)@\(profile.host):\(profile.port ?? 22)")"
        case .web:
            return "Open Web profile through SKYOS browser: \(profile.url ?? profile.host)"
        case .vnc:
            return "Open with VNC client: \(connectionURLString(for: profile) ?? "vnc://\(profile.host):\(profile.port ?? 5900)")"
        case .rdp:
            return "Open with RDP client: \(connectionURLString(for: profile) ?? "rdp://full%20address=s:\(profile.host):\(profile.port ?? 3389)")"
        case .serial:
            return "Serial opening is unsupported in this App Store-safe build."
        }
    }

    func connectionURLString(for profile: SKYOSConnectionProfile) -> String? {
        switch profile.kind {
        case .ssh:
            let user = profile.username.addingPercentEncoding(withAllowedCharacters: .urlUserAllowed) ?? profile.username
            let host = profile.host.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed) ?? profile.host
            return "ssh://\(user)@\(host):\(profile.port ?? 22)"
        case .web:
            let value = profile.url?.isEmpty == false ? profile.url! : profile.host
            let normalized = value.lowercased()
            if normalized.hasPrefix("http://") || normalized.hasPrefix("https://") {
                return value
            }
            return "https://\(value)"
        case .vnc:
            let host = profile.host.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed) ?? profile.host
            return "vnc://\(host):\(profile.port ?? 5900)"
        case .rdp:
            let address = "\(profile.host):\(profile.port ?? 3389)"
            let encoded = address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? address
            return "rdp://full%20address=s:\(encoded)"
        case .serial:
            return nil
        }
    }

    func saveConnectionLogToNotebook(connectionID: UUID, caseID: UUID) {
        let log = (try? state.filesystem.readFile(Self.connectionsLogPath)) ?? ""
        _ = addTimelineEntry(caseID: caseID, type: .connectionLog, title: "Connection Log", body: SkyOSDataManager.redacted(log), tags: ["connection"], connectionID: connectionID)
    }

    private func captureCurrentWorkspaceState() {
        guard let index = state.workspaces.firstIndex(where: { $0.name == state.currentWorkspaceName }) else { return }
        state.workspaces[index].homeLayout = state.homeLayout
        state.workspaces[index].dockLayout = state.dockLayout
        state.workspaces[index].services = state.services
        state.workspaces[index].openSSHConfiguration = state.openSSHConfiguration
        state.workspaces[index].terminalSessionMetadata = Array(state.terminalHistory.suffix(20))
        state.workspaces[index].schema.touch()
    }

    private func uniqueWorkspaceName(_ base: String) -> String {
        var candidate = base
        var suffix = 2
        while state.workspaces.contains(where: { $0.name == candidate }) {
            candidate = "\(base) \(suffix)"
            suffix += 1
        }
        return candidate
    }

    private func diffSummary(current: SKYOSWorkspace, previous: SKYOSWorkspaceSnapshot?) -> SKYOSWorkspaceDiffSummary {
        guard let previous else {
            return SKYOSWorkspaceDiffSummary(
                filesAdded: activeWorkspaceEvidence.count,
                filesRemoved: 0,
                notesChanged: activeWorkspaceCases.reduce(0) { $0 + $1.timeline.count },
                connectionsChanged: activeWorkspaceConnections.count,
                servicesChanged: current.services.count
            )
        }
        let oldFiles = Set(previous.evidence.map(\.storagePath))
        let newFiles = Set(activeWorkspaceEvidence.map(\.storagePath))
        let oldConnections = Set(previous.connections.map(\.id))
        let newConnections = Set(activeWorkspaceConnections.map(\.id))
        let oldNotes = previous.cases.reduce(0) { $0 + $1.timeline.count }
        let newNotes = activeWorkspaceCases.reduce(0) { $0 + $1.timeline.count }
        return SKYOSWorkspaceDiffSummary(
            filesAdded: newFiles.subtracting(oldFiles).count,
            filesRemoved: oldFiles.subtracting(newFiles).count,
            notesChanged: abs(newNotes - oldNotes),
            connectionsChanged: oldConnections.symmetricDifference(newConnections).count,
            servicesChanged: current.services == previous.capturedWorkspace.services ? 0 : 1
        )
    }

    private func mirrorAllWorkspaceData() {
        SkyOSDataManager.ensureBaseFolders(in: &state.filesystem)
        for workspace in state.workspaces {
            mirrorWorkspace(workspace.name)
        }
    }

    private func mirrorWorkspace(_ name: String) {
        SkyOSDataManager.ensureBaseFolders(in: &state.filesystem)
        let base = SkyOSDataManager.workspacePath(name)
        for path in [base, "\(base)/notes", "\(base)/evidence", "\(base)/terminal", "\(base)/snapshots"] {
            state.filesystem.createDirectory(path)
        }
        guard let workspace = state.workspaces.first(where: { $0.name == name }) else { return }
        SkyOSDataManager.writeJSON(workspace, to: "\(base)/workspace.json", filesystem: &state.filesystem, logPath: Self.workspaceLogPath)
        SkyOSDataManager.writeJSON(workspace.homeLayout.map(\.rawValue), to: "\(base)/layout.json", filesystem: &state.filesystem, logPath: Self.workspaceLogPath)
        SkyOSDataManager.writeJSON(workspace.services, to: "\(base)/services.json", filesystem: &state.filesystem, logPath: Self.workspaceLogPath)
        SkyOSDataManager.writeJSON(state.connectionProfiles.filter { $0.workspaceName == name }, to: "\(base)/connections.json", filesystem: &state.filesystem, logPath: Self.connectionsLogPath)
        SkyOSDataManager.writeJSON(state.researchCases.filter { $0.workspaceName == name }, to: "\(base)/notes/timeline.json", filesystem: &state.filesystem, logPath: Self.notebookLogPath)
        SkyOSDataManager.writeJSON(state.evidenceRecords.filter { $0.workspaceName == name }, to: "\(base)/evidence/evidence_index.json", filesystem: &state.filesystem, logPath: Self.evidenceLogPath)
        state.filesystem.writeFile("\(base)/evidence/hashes.txt", contents: state.evidenceRecords.filter { $0.workspaceName == name }.map { "\($0.sha256)  \($0.fileName)" }.joined(separator: "\n"))
        for snapshot in workspace.snapshots {
            SkyOSDataManager.writeJSON(snapshot, to: "\(base)/snapshots/\(Int(snapshot.timestamp.timeIntervalSince1970)).json", filesystem: &state.filesystem, logPath: Self.workspaceLogPath)
        }
    }

    private func workspaceLog(_ message: String) {
        SkyOSDataManager.appendLog(Self.workspaceLogPath, message, filesystem: &state.filesystem)
    }

    private func notebookLog(_ message: String) {
        SkyOSDataManager.appendLog(Self.notebookLogPath, message, filesystem: &state.filesystem)
    }

    private func evidenceLog(_ message: String) {
        SkyOSDataManager.appendLog(Self.evidenceLogPath, message, filesystem: &state.filesystem)
    }

    private func connectionLog(_ message: String) {
        SkyOSDataManager.appendLog(Self.connectionsLogPath, message, filesystem: &state.filesystem)
    }

    func pushNotification(title: String, message: String) {
        state.notifications.insert(SKYOSNotification(title: title, message: message), at: 0)
        state.notifications = Array(state.notifications.prefix(8))
        HookRegistry.invoke(.onNotificationPosted, target: title, state: &state)
        scheduleSave()
    }

    func clearNotifications() {
        state.notifications.removeAll()
        logUIEvent("Notification Center cleared.")
        scheduleSave(immediate: true)
    }

    func exportDebugBundle() -> String {
        let layout = (try? state.filesystem.readFile(Self.homeScreenLayoutPath)) ?? "{}"
        let summary = """
        SKYOS diagnostics
        workspace=\(state.currentWorkspaceName)
        screen=runtime
        windows=\(state.openWindows.count)
        services=\(state.services.map { "\($0.name):\($0.status.rawValue)" }.joined(separator: ", "))
        openSSH=\(state.openSSHConfiguration.status.rawValue)
        layoutPath=\(Self.homeScreenLayoutPath)
        """
        let logPaths = [
            Self.startupLogPath,
            Self.uiLogPath,
            "/var/log/skyos/services.log",
            "/var/log/skyos/sshd.log",
            Self.workspaceLogPath,
            Self.notebookLogPath,
            Self.evidenceLogPath,
            Self.connectionsLogPath
        ]
        var entries = logPaths.map { path in
            SKYOSZipArchive.Entry(path: "logs/\(path.split(separator: "/").last ?? "log")", contents: (try? state.filesystem.readFile(path)) ?? "")
        }
        entries.append(SKYOSZipArchive.Entry(path: "layout.json", contents: layout))
        entries.append(SKYOSZipArchive.Entry(path: "diagnostics.txt", contents: summary))
        do {
            let url = try SKYOSZipArchive.writeArchive(named: "SKYOS-Debug-Bundle.zip", entries: entries)
            pushNotification(title: "Debug Bundle", message: "Exported to \(url.lastPathComponent).")
            return url.path
        } catch {
            pushNotification(title: "Debug Bundle Failed", message: error.localizedDescription)
            return error.localizedDescription
        }
    }

    func postDiagnostic(title: String, component: String, detail: String, suggestedFix: String, action: String) {
        state.diagnostics.insert(
            SKYOSDiagnosticEvent(title: title, component: component, detail: detail, suggestedFix: suggestedFix, action: action),
            at: 0
        )
        state.diagnostics = Array(state.diagnostics.prefix(50))
    }

    private func compatibilityWarning(for package: SimulatedRepoPackage) -> String? {
        if package.assets.contains(where: { $0.hasPrefix("/var/jb") }), state.jailbreakProfile == .iOS14Mode {
            return "\(package.name) requires a rootless SKYOS profile."
        }
        if package.assets.contains(where: { $0.hasPrefix("/Library/MobileSubstrate") }), state.jailbreakProfile == .iOS15Mode {
            return "\(package.name) is rootful-oriented and may not match the current rootless profile."
        }
        return nil
    }

    private func packageInstallTranscript(package: SimulatedRepoPackage, manager: String, result: String) -> String {
        """
        \(manager) install transcript
        Package: \(package.id)
        Profile: \(state.jailbreakExperienceProfile.displayName)
        Resolving dependencies...
        \(package.dependencies.isEmpty ? "No additional dependencies." : "Depends: \(package.dependencies.joined(separator: ", "))")
        Checking conflicts...
        \(package.conflicts.isEmpty ? "No conflicts." : "Conflicts: \(package.conflicts.joined(separator: ", "))")
        Unpacking into SKYOS RootFS...
        Registering Runtime Extensions...
        Result: \(result)
        """
    }

    private func logAccess(appID: SKYOSAppID, permission: SKYOSPermission, status: PermissionStatusLabel, purpose: String) {
        state.privacyReport.insert(
            PrivacyAccessLog(appID: appID, permission: permission, status: status, purpose: purpose),
            at: 0
        )
        state.privacyReport = Array(state.privacyReport.prefix(100))
        scheduleSave()
    }

    private func logTweakAccess(tweakID: String, permission: SKYOSPermission, status: PermissionStatusLabel, purpose: String) {
        state.tweakPrivacyReport.insert(
            TweakPrivacyAccessLog(tweakID: tweakID, permission: permission, status: status, purpose: purpose),
            at: 0
        )
        state.tweakPrivacyReport = Array(state.tweakPrivacyReport.prefix(100))
        scheduleSave()
    }

    private func scheduleSave(immediate: Bool = false) {
        autosaveTask?.cancel()
        autosaveTask = Task { [state, store] in
            if !immediate {
                try? await Task.sleep(for: .milliseconds(350))
            }
            store.save(state)
        }
    }
}
