import Foundation

enum SKYOSAppID: String, Codable, CaseIterable, Identifiable {
    case settings
    case notes
    case files
    case photos
    case safari
    case terminal
    case console
    case camera
    case contacts
    case maps
    case phone
    case messages
    case mail
    case voiceMemos
    case calendar
    case notifications
    case trollStore
    case packageManager
    case cydia
    case zebra
    case ipaLoader
    case ipaAnalyzer
    case hookConsole
    case diagnostics
    case codeRunner
    case services
    case apt
    case dpkg
    case repositories
    case openSSH
    case sshConsole
    case network
    case vpn
    case firewall
    case scanner
    case textEditor
    case browser
    case downloads
    case archiveManager
    case processViewer
    case payloads
    case cveWatch
    case bugBounty
    case reports
    case lab
    case snapshotManager
    case debAnalyzer
    case plistViewer
    case entitlementsViewer
    case machOMetadata
    case urlSchemeInspector
    case filesystemDiff
    case logViewer
    case workspaceManager
    case researchNotebook
    case evidenceLocker
    case connectionHub
    case about

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .settings: "Settings"
        case .notes: "Notes"
        case .files: "Files"
        case .photos: "Photos"
        case .safari: "Safari"
        case .terminal: "Terminal"
        case .console: "Console"
        case .camera: "Camera"
        case .contacts: "Contacts"
        case .maps: "Maps"
        case .phone: "Phone"
        case .messages: "Messages"
        case .mail: "Mail"
        case .voiceMemos: "Voice Memos"
        case .calendar: "Calendar"
        case .notifications: "Notifications"
        case .trollStore: "Legacy App Library"
        case .packageManager: "Legacy Package UI"
        case .cydia: "Legacy Package UI"
        case .zebra: "Legacy Package UI"
        case .ipaLoader: "IPA Loader"
        case .ipaAnalyzer: "IPA Analyzer"
        case .hookConsole: "Hook Console"
        case .diagnostics: "Diagnostics"
        case .codeRunner: "Code"
        case .services: "Services"
        case .apt: "Legacy Package UI"
        case .dpkg: "Legacy Package UI"
        case .repositories: "Legacy Sources"
        case .openSSH: "OpenSSH"
        case .sshConsole: "SSH Console"
        case .network: "Network"
        case .vpn: "VPN"
        case .firewall: "Firewall"
        case .scanner: "Scanner"
        case .textEditor: "Text Editor"
        case .browser: "Browser"
        case .downloads: "Downloads"
        case .archiveManager: "Archive"
        case .processViewer: "Processes"
        case .payloads: "Payloads"
        case .cveWatch: "CVE Watch"
        case .bugBounty: "Bug Bounty"
        case .reports: "Reports"
        case .lab: "Lab"
        case .snapshotManager: "Snapshots"
        case .debAnalyzer: "DEB Analyzer"
        case .plistViewer: "Plist Viewer"
        case .entitlementsViewer: "Entitlements"
        case .machOMetadata: "Mach-O"
        case .urlSchemeInspector: "URL Schemes"
        case .filesystemDiff: "FS Diff"
        case .logViewer: "Logs"
        case .workspaceManager: "Workspace Manager"
        case .researchNotebook: "Research Notebook"
        case .evidenceLocker: "Evidence Locker"
        case .connectionHub: "Connection Hub"
        case .about: "About"
        }
    }

    var symbolName: String {
        switch self {
        case .settings: "gearshape.fill"
        case .notes: "note.text"
        case .files: "folder.fill"
        case .photos: "photo.on.rectangle.angled"
        case .safari: "safari.fill"
        case .terminal: "terminal.fill"
        case .console: "apple.terminal.fill"
        case .camera: "camera.fill"
        case .contacts: "person.crop.circle.fill"
        case .maps: "map.fill"
        case .phone: "phone.fill"
        case .messages: "message.fill"
        case .mail: "envelope.fill"
        case .voiceMemos: "waveform"
        case .calendar: "calendar"
        case .notifications: "bell.fill"
        case .trollStore: "shippingbox.fill"
        case .packageManager: "square.stack.3d.up.fill"
        case .cydia: "archivebox.fill"
        case .zebra: "barcode.viewfinder"
        case .ipaLoader: "square.and.arrow.down.on.square.fill"
        case .ipaAnalyzer: "doc.text.magnifyingglass"
        case .hookConsole: "curlybraces"
        case .diagnostics: "stethoscope"
        case .codeRunner: "chevron.left.forwardslash.chevron.right"
        case .services: "server.rack"
        case .apt: "shippingbox.fill"
        case .dpkg: "archivebox.fill"
        case .repositories: "tray.full.fill"
        case .openSSH: "lock.rectangle.stack.fill"
        case .sshConsole: "terminal.fill"
        case .network: "network"
        case .vpn: "lock.shield.fill"
        case .firewall: "flame.fill"
        case .scanner: "viewfinder"
        case .textEditor: "square.and.pencil"
        case .browser: "globe"
        case .downloads: "arrow.down.circle.fill"
        case .archiveManager: "doc.zipper"
        case .processViewer: "cpu.fill"
        case .payloads: "shippingbox.and.arrow.backward.fill"
        case .cveWatch: "eye.fill"
        case .bugBounty: "target"
        case .reports: "doc.text.fill"
        case .lab: "testtube.2"
        case .snapshotManager: "camera.metering.matrix"
        case .debAnalyzer: "shippingbox.and.arrow.backward"
        case .plistViewer: "list.bullet.rectangle"
        case .entitlementsViewer: "key.viewfinder"
        case .machOMetadata: "cpu"
        case .urlSchemeInspector: "link"
        case .filesystemDiff: "doc.on.doc"
        case .logViewer: "doc.text.magnifyingglass"
        case .workspaceManager: "rectangle.3.group.fill"
        case .researchNotebook: "book.closed.fill"
        case .evidenceLocker: "archivebox.circle.fill"
        case .connectionHub: "point.3.connected.trianglepath.dotted"
        case .about: "info.circle.fill"
        }
    }

    var requiredPermissions: [SKYOSPermission] {
        switch self {
        case .settings, .notes, .terminal, .console, .trollStore, .packageManager, .cydia, .zebra, .ipaLoader, .ipaAnalyzer, .hookConsole, .diagnostics, .codeRunner, .messages, .mail, .services, .apt, .dpkg, .repositories, .openSSH, .sshConsole, .network, .vpn, .firewall, .scanner, .textEditor, .browser, .downloads, .archiveManager, .processViewer, .payloads, .cveWatch, .bugBounty, .reports, .lab, .snapshotManager, .debAnalyzer, .plistViewer, .entitlementsViewer, .machOMetadata, .urlSchemeInspector, .filesystemDiff, .logViewer, .workspaceManager, .researchNotebook, .evidenceLocker, .connectionHub, .about:
            []
        case .phone:
            [.contacts]
        case .files:
            [.filesystem]
        case .photos:
            [.photos]
        case .safari:
            [.network]
        case .camera:
            [.camera, .photos]
        case .contacts:
            [.contacts]
        case .maps:
            [.location]
        case .voiceMemos:
            [.microphone]
        case .calendar:
            [.calendars, .reminders]
        case .notifications:
            [.notifications]
        }
    }

    var isSystemApp: Bool {
        switch self {
        case .settings, .files, .terminal, .console, .services, .logViewer, .openSSH, .sshConsole, .network, .workspaceManager, .researchNotebook, .evidenceLocker, .connectionHub, .about:
            true
        default:
            false
        }
    }

    var isRemovableFromHomeScreen: Bool {
        isSystemApp == false
    }
}

struct SKYOSAppManifest: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var entryPoint: String
    var permissions: [SKYOSPermission]
    var storageNamespace: String
    var isUserInstalled: Bool = false

    static let builtIns: [SKYOSAppManifest] = SKYOSAppID.allCases.map {
        SKYOSAppManifest(
            id: $0.rawValue,
            name: $0.displayName,
            entryPoint: "builtin://\($0.rawValue)",
            permissions: $0.requiredPermissions,
            storageNamespace: "builtin.\($0.rawValue)"
        )
    }
}

enum SKYOSPermission: String, Codable, CaseIterable {
    case camera
    case microphone
    case photos
    case contacts
    case calendars
    case reminders
    case location
    case motionFitness
    case bluetooth
    case localNetwork
    case filesystem
    case clipboard
    case notifications
    case health
    case musicMedia
    case network

    var displayName: String {
        switch self {
        case .camera: "Camera"
        case .microphone: "Microphone"
        case .photos: "Photos"
        case .contacts: "Contacts"
        case .calendars: "Calendars"
        case .reminders: "Reminders"
        case .location: "Location"
        case .motionFitness: "Motion & Fitness"
        case .bluetooth: "Bluetooth"
        case .localNetwork: "Local Network"
        case .filesystem: "Files"
        case .clipboard: "Clipboard"
        case .notifications: "Notifications"
        case .health: "Health"
        case .musicMedia: "Music & Media"
        case .network: "Network"
        }
    }
}

enum JailbreakProfile: String, Codable, CaseIterable, Identifiable {
    case disabled
    case iOS14Mode
    case iOS15Mode

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .disabled: "Userland"
        case .iOS14Mode: "SKYOS Root"
        case .iOS15Mode: "SKYOS Root"
        }
    }

    var isRootfulStyle: Bool {
        self == .iOS14Mode
    }
}

enum SKYOSJailbreakExperienceProfile: String, Codable, CaseIterable, Identifiable {
    case unc0ver14
    case taurine14
    case dopamine15
    case trollStore

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .unc0ver14: "SKYOS Root"
        case .taurine14: "SKYOS Root Fast Path"
        case .dopamine15: "SKYOS Rootless Layout"
        case .trollStore: "SKYOS App Persistence"
        }
    }

    var requiresRootless: Bool {
        self == .dopamine15
    }
}

enum SKYOSAppearanceStyle: String, Codable, CaseIterable, Identifiable {
    case currentDevice

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .currentDevice: "Modern SKYOS"
        }
    }
}

struct SKYOSRealismSettings: Codable, Equatable {
    var realisticPackageErrors: Bool
    var tweakCrashSimulation: Bool
    var bootVerbosity: Bool
    var safeModePrompts: Bool
    var profileSpecificBehavior: Bool
    var compatibilityWarnings: Bool

    static let `default` = SKYOSRealismSettings(
        realisticPackageErrors: true,
        tweakCrashSimulation: true,
        bootVerbosity: true,
        safeModePrompts: true,
        profileSpecificBehavior: true,
        compatibilityWarnings: true
    )
}

struct SKYOSDiagnosticEvent: Codable, Equatable, Identifiable {
    var id = UUID()
    var title: String
    var component: String
    var detail: String
    var suggestedFix: String
    var action: String
    var createdAt = Date()
}

struct SKYOSInstalledPackage: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var version: String
    var bundleIdentifier: String
    var entryPoint: String
    var permissions: [SKYOSPermission]
    var installedAt: Date
    var dependencies: [String] = []
    var conflicts: [String] = []
    var manager: String = "SKYOS Store"
    var assets: [String] = []
}

enum SKYOSPackageQueueAction: String, Codable {
    case install
    case remove
}

struct SKYOSQueuedPackage: Codable, Equatable, Identifiable {
    var id: UUID
    var packageID: String
    var packageName: String
    var version: String
    var action: SKYOSPackageQueueAction
    var manager: String
    var queuedAt: Date

    init(
        id: UUID = UUID(),
        packageID: String,
        packageName: String,
        version: String,
        action: SKYOSPackageQueueAction,
        manager: String,
        queuedAt: Date = Date()
    ) {
        self.id = id
        self.packageID = packageID
        self.packageName = packageName
        self.version = version
        self.action = action
        self.manager = manager
        self.queuedAt = queuedAt
    }
}

struct SKYOSPackageLogEntry: Codable, Equatable, Identifiable {
    var id: UUID
    var packageID: String
    var manager: String
    var action: String
    var status: String
    var log: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        packageID: String,
        manager: String,
        action: String,
        status: String,
        log: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.packageID = packageID
        self.manager = manager
        self.action = action
        self.status = status
        self.log = log
        self.createdAt = createdAt
    }
}

struct SimulatedRepo: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var release: String
    var packages: [SimulatedRepoPackage]

    static let defaults: [SimulatedRepo] = [
        SimulatedRepo(
            id: "skyos-main",
            name: "SKYOS Main",
            release: "Suite: stable\nComponent: skyos\nDescription: SKYOS Packages",
            packages: [
                SimulatedRepoPackage(
                    id: "com.skyos.theme.ios14glass",
                    name: "SKYOS Glass Theme",
                    version: "1.0",
                    description: "Themes SKYOS SpringBoard icons, status bar, and lock screen.",
                    dependencies: [],
                    conflicts: [],
                    assets: ["/Library/Themes/SKYOSGlass.theme"],
                    postinstallScript: "touch /Library/Themes/SKYOSGlass.theme/installed",
                    permissions: [],
                    compatibility: .compatible,
                    unsupportedPayloads: []
                ),
                SimulatedRepoPackage(
                    id: "com.skyos.controlcenter.extras",
                    name: "Control Center Extras",
                    version: "1.1",
                    description: "Adds SKYOS Control Center toggles.",
                    dependencies: ["com.skyos.theme.ios14glass"],
                    conflicts: [],
                    assets: ["/Library/ControlCenter/Extras.bundle"],
                    postinstallScript: "mkdir /Library/ControlCenter",
                    permissions: [],
                    compatibility: .compatible,
                    unsupportedPayloads: []
                ),
                SimulatedRepoPackage(
                    id: "org.skyos.rootless.tools",
                    name: "Rootless Toolchain Demo",
                    version: "0.3",
                    description: "Creates rootless-style SKYOS utility entries under /var/jb.",
                    dependencies: [],
                    conflicts: [],
                    assets: ["/var/jb/usr/bin/skyos-demo"],
                    postinstallScript: "touch /var/jb/usr/bin/skyos-demo",
                    permissions: [],
                    compatibility: .partial,
                    unsupportedPayloads: ["native helper binary"]
                )
            ]
        )
    ]
}

struct SimulatedRepoPackage: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var version: String
    var description: String
    var architecture: String? = nil
    var maintainer: String? = nil
    var author: String? = nil
    var section: String? = nil
    var dependencies: [String]
    var conflicts: [String]
    var replaces: [String]? = nil
    var provides: [String]? = nil
    var implementedBy: String? = nil
    var filename: String? = nil
    var size: Int? = nil
    var sha256: String? = nil
    var md5sum: String? = nil
    var icon: String? = nil
    var depiction: String? = nil
    var sileoDepiction: String? = nil
    var assets: [String]
    var postinstallScript: String?
    var preremoveScript: String?
    var permissions: [SKYOSPermission] = []
    var compatibility: TweakCompatibility = .compatible
    var unsupportedPayloads: [String] = []
}

struct SKYOSTweakManifest: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var version: String
    var targets: [TweakTarget]
    var hooks: [HookEvent]
    var preferences: [String: String]
    var scriptName: String
    var permissions: [SKYOSPermission] = []
    var dependencies: [String] = []
    var conflicts: [String] = []
    var compatibility: TweakCompatibility = .compatible
    var storageNamespace: String = ""
}

enum TweakCompatibility: String, Codable, CaseIterable {
    case compatible = "Compatible"
    case bridged = "Bridged"
    case partial = "Partial"
    case metadataOnly = "Metadata-only"
    case deviceOnly = "Device-only"
    case incompatible = "Incompatible"

    var explanation: String {
        switch self {
        case .compatible:
            "SKYOS-native script, tool, theme, asset, preference bundle, or extension."
        case .bridged:
            "Uses official iOS APIs through SKYOS Permission Bridge after user approval."
        case .partial:
            "Contains usable assets but also unsupported native code or scripts."
        case .metadataOnly:
            "Analyzer or viewer package. Provides research metadata but is not executable native code."
        case .deviceOnly:
            "Requires a separate jailbroken, SRD, or otherwise explicitly provisioned research device."
        case .incompatible:
            "Requires real substrate, root, host process injection, private APIs, or native dylib loading."
        }
    }
}

enum TweakTarget: String, Codable, CaseIterable {
    case springBoard
    case settings
    case apps
    case filesystem
}

enum HookEvent: String, Codable, CaseIterable, Identifiable {
    case onBoot
    case onRespring
    case onLockScreenRender
    case onSpringBoardRender
    case onAppLaunch
    case onAppClose
    case onIconRender
    case onStatusBarRender
    case onControlCenterOpen
    case onControlCenterRender
    case onSettingsOpen
    case onNotificationPosted
    case onFilesystemChange
    case onPermissionRequest

    var id: String { rawValue }
}

enum SKYOSCompatibilityRating: String, Codable, CaseIterable {
    case nativeCompatible = "Native SKYOS Compatible"
    case autoConvertible = "Auto Convertible"
    case partialConversion = "Partial Conversion"
    case analysisOnly = "Analysis Only"
    case unsupported = "Unsupported"
}

struct SKYOSCompatibilityScan: Codable, Equatable {
    var rating: SKYOSCompatibilityRating
    var detectedItems: [String]
    var conversionPlan: [String]
    var unsupportedItems: [String]
}

struct HookInvocation: Codable, Equatable, Identifiable {
    var id = UUID()
    var hook: HookEvent
    var target: String
    var tweakID: String
    var result: String
    var invokedAt = Date()
}

struct TweakPrivacyAccessLog: Codable, Equatable, Identifiable {
    var id = UUID()
    var tweakID: String
    var permission: SKYOSPermission
    var status: PermissionStatusLabel
    var purpose: String
    var accessedAt = Date()
}

struct IPAInspectionReport: Codable, Equatable, Identifiable {
    var id = UUID()
    var fileName: String
    var bundleIdentifier: String?
    var displayName: String?
    var bundleName: String?
    var version: String?
    var buildVersion: String?
    var minimumOSVersion: String?
    var deviceFamilies: [Int]
    var requiredCapabilities: [String]
    var entitlements: [String]
    var frameworks: [String]
    var urlSchemes: [String]
    var privacyUsageDescriptions: [String]
    var iconNames: [String]
    var extractedIconPath: String?
    var signingStatus: String?
    var libraryStatus: String
    var machOArchitectures: [String]
    var containsWebAssets: Bool
    var artifactPath: String?
    var cannotRunReasons: [String]

    var skyosRuntimeMode: String {
        if containsWebAssets {
            return "Launchable SKYOS Web Wrapper"
        }
        if machOArchitectures.contains(where: { $0.localizedCaseInsensitiveContains("metadata") }) {
            return "Metadata Library Item"
        }
        return "Native iOS App - Requires Supported Container Runtime"
    }

    var canLaunchInSKYOSWrapper: Bool {
        containsWebAssets
    }
}

struct SKYOSIPALibraryItem: Codable, Equatable, Identifiable {
    var id: UUID
    var report: IPAInspectionReport
    var importedAt: Date
    var sourceFileName: String
    var cachedIconPath: String?
    var userIconPath: String?

    var displayName: String {
        report.displayName ?? report.bundleName ?? report.fileName
    }

    var iconPath: String? {
        userIconPath ?? cachedIconPath ?? report.extractedIconPath
    }
}

struct SileoWrapperMetadata: Codable, Equatable {
    var appName: String
    var bundleIdentifier: String
    var version: String
    var iconReference: String?
    var supportedArchitectures: [String]
    var infoPlistSummary: [String: String]
    var importedAt: Date
    var sourceArtifactPath: String

    static let `default` = SileoWrapperMetadata(
        appName: "Sileo",
        bundleIdentifier: "com.liquidsky.skyos.sileo-runtime",
        version: "SKYOS",
        iconReference: nil,
        supportedArchitectures: ["SKYOS Runtime"],
        infoPlistSummary: [:],
        importedAt: Date(),
        sourceArtifactPath: "/SKYOSResources/PackageManagers/Sileo"
    )
}

struct DebInspectionReport: Codable, Equatable, Identifiable {
    var id = UUID()
    var fileName: String
    var packageIdentifier: String?
    var name: String?
    var version: String?
    var dependencies: [String]
    var conflicts: [String]
    var unsupportedNativePayloads: [String]
    var compatibility: TweakCompatibility
    var skyosScan: SKYOSCompatibilityScan
    var artifactPath: String
    var notes: [String]
}

struct HookConsoleEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var targetApp: String
    var selector: String
    var replacementSummary: String
    var createdAt = Date()
}

enum SKYOSServiceStatus: String, Codable, CaseIterable {
    case stopped = "Stopped"
    case running = "Running"
    case failed = "Failed"
    case unsupported = "Unsupported"
}

struct SKYOSService: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var description: String
    var status: SKYOSServiceStatus
    var port: Int?
    var fingerprint: String?
    var requiresPermission: SKYOSPermission?
    var logs: [String]
}

struct SKYOSOpenSSHConfiguration: Codable, Equatable {
    var isEnabled: Bool
    var port: Int
    var bindAddress: String
    var allowLANBind: Bool
    var status: SKYOSServiceStatus
    var statusReason: String

    static let `default` = SKYOSOpenSSHConfiguration(
        isEnabled: false,
        port: 22,
        bindAddress: "127.0.0.1",
        allowLANBind: false,
        status: .stopped,
        statusReason: "Disabled."
    )
}

struct SKYOSCallHistoryEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var number: String
    var displayName: String?
    var direction: String
    var status: String
    var createdAt = Date()
}

enum SKYOSStartupPhase: String, Codable, Equatable {
    case notStarted = "Not Started"
    case initializingRoot = "Initializing SKYOS_ROOT"
    case initializingConfig = "Initializing Config"
    case initializingLogs = "Initializing Logs"
    case initializingPackages = "Initializing Package Database"
    case initializingServices = "Initializing Service Registry"
    case initializingHomeScreen = "Initializing Home Screen"
    case ready = "Ready"
    case failed = "Failed"
}

struct SKYOSStartupFailure: Codable, Equatable, Identifiable {
    var id = UUID()
    var phase: SKYOSStartupPhase
    var message: String
    var log: String
    var createdAt = Date()
}

enum PermissionStatusLabel: String, Codable, Equatable {
    case notDetermined = "Not Determined"
    case granted = "Allowed"
    case denied = "Denied"
    case restricted = "Restricted"
    case limited = "Limited"
    case unavailable = "Unavailable"
    case demo = "Demo Mode"
}

struct PrivacyAccessLog: Codable, Equatable, Identifiable {
    let id: UUID
    var appID: SKYOSAppID
    var permission: SKYOSPermission
    var status: PermissionStatusLabel
    var purpose: String
    var accessedAt: Date

    init(
        id: UUID = UUID(),
        appID: SKYOSAppID,
        permission: SKYOSPermission,
        status: PermissionStatusLabel,
        purpose: String,
        accessedAt: Date = Date()
    ) {
        self.id = id
        self.appID = appID
        self.permission = permission
        self.status = status
        self.purpose = purpose
        self.accessedAt = accessedAt
    }
}

struct SKYOSWindow: Codable, Equatable, Identifiable {
    let id: UUID
    let appID: SKYOSAppID
    var isSuspended: Bool
    var launchedAt: Date
    var lastActivatedAt: Date

    init(appID: SKYOSAppID, now: Date = Date()) {
        self.id = UUID()
        self.appID = appID
        self.isSuspended = false
        self.launchedAt = now
        self.lastActivatedAt = now
    }
}

enum SKYOSMirrorItemKind: String, Codable, CaseIterable {
    case app
    case folder
    case widget
}

struct SKYOSMirrorApp: Codable, Equatable, Identifiable {
    var id: UUID
    var title: String
    var systemApp: SKYOSAppID?
    var urlScheme: String?
    var iconReference: String?
    var badgeCount: Int

    init(
        id: UUID = UUID(),
        title: String,
        systemApp: SKYOSAppID? = nil,
        urlScheme: String? = nil,
        iconReference: String? = nil,
        badgeCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.systemApp = systemApp
        self.urlScheme = urlScheme
        self.iconReference = iconReference
        self.badgeCount = badgeCount
    }
}

struct SKYOSMirrorItem: Codable, Equatable, Identifiable {
    var id: UUID
    var kind: SKYOSMirrorItemKind
    var title: String
    var app: SKYOSMirrorApp?
    var children: [SKYOSMirrorApp]
    var widgetKind: String?
    var widgetSize: String?

    init(
        id: UUID = UUID(),
        kind: SKYOSMirrorItemKind,
        title: String,
        app: SKYOSMirrorApp? = nil,
        children: [SKYOSMirrorApp] = [],
        widgetKind: String? = nil,
        widgetSize: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.app = app
        self.children = children
        self.widgetKind = widgetKind
        self.widgetSize = widgetSize
    }
}

struct SKYOSMirrorPage: Codable, Equatable, Identifiable {
    var id: UUID
    var title: String
    var items: [SKYOSMirrorItem]

    init(id: UUID = UUID(), title: String, items: [SKYOSMirrorItem] = []) {
        self.id = id
        self.title = title
        self.items = items
    }
}

struct SKYOSDesktopMirrorLayout: Codable, Equatable {
    var enabled: Bool
    var referenceScreenshots: [String]
    var wallpaperReference: String?
    var pages: [SKYOSMirrorPage]
    var dock: [SKYOSMirrorApp]
    var appLibrary: [SKYOSMirrorApp]
    var exportedAt: Date?

    static let `default` = SKYOSDesktopMirrorLayout(
        enabled: false,
        referenceScreenshots: [],
        wallpaperReference: nil,
        pages: [
            SKYOSMirrorPage(title: "Page 1", items: SKYOSState.defaultHomeLayout.map {
                SKYOSMirrorItem(kind: .app, title: $0.displayName, app: SKYOSMirrorApp(title: $0.displayName, systemApp: $0))
            })
        ],
        dock: SKYOSState.defaultDockLayout.map {
            SKYOSMirrorApp(title: $0.displayName, systemApp: $0)
        },
        appLibrary: [],
        exportedAt: nil
    )

    static func guided(
        screenshots: [String],
        mirroredApps: [SKYOSAppID],
        dockApps: [SKYOSAppID] = SKYOSState.defaultDockLayout
    ) -> SKYOSDesktopMirrorLayout {
        let base: [SKYOSAppID] = [.phone, .settings, .files, .photos, .camera, .notes, .safari, .terminal, .services, .logViewer, .network, .openSSH, .about]
        let merged = base + mirroredApps.filter { base.contains($0) == false }
        let pageItems = Array(merged.prefix(20)).map {
            SKYOSMirrorItem(kind: .app, title: $0.displayName, app: SKYOSMirrorApp(title: $0.displayName, systemApp: $0))
        }
        return SKYOSDesktopMirrorLayout(
            enabled: true,
            referenceScreenshots: screenshots,
            wallpaperReference: nil,
            pages: [SKYOSMirrorPage(title: "Page 1", items: pageItems)],
            dock: dockApps.map { SKYOSMirrorApp(title: $0.displayName, systemApp: $0) },
            appLibrary: mirroredApps.map { SKYOSMirrorApp(title: $0.displayName, systemApp: $0) },
            exportedAt: nil
        )
    }
}

struct SKYOSSettings: Codable, Equatable {
    var isDarkMode: Bool
    var wallpaperName: String
    var hapticsEnabled: Bool
    var onboardingAccepted: Bool
    var preferredPackageManager: String
    var immersiveModeEnabled: Bool
    var prefersGuidedAccess: Bool
    var appearanceStyle: SKYOSAppearanceStyle
    var dailyDriverMirrorEnabled: Bool
    var enabledBridgePermissions: [SKYOSPermission]
    var mirroredApps: [SKYOSAppID]
    var desktopMirror: SKYOSDesktopMirrorLayout
    var dailyDriverSetupCompleted: Bool
    var dailyDriverSetupCompletedAt: Date?

    enum CodingKeys: String, CodingKey {
        case isDarkMode
        case wallpaperName
        case hapticsEnabled
        case onboardingAccepted
        case preferredPackageManager
        case immersiveModeEnabled
        case prefersGuidedAccess
        case appearanceStyle
        case dailyDriverMirrorEnabled
        case enabledBridgePermissions
        case mirroredApps
        case desktopMirror
        case dailyDriverSetupCompleted
        case dailyDriverSetupCompletedAt
    }

    init(
        isDarkMode: Bool,
        wallpaperName: String,
        hapticsEnabled: Bool,
        onboardingAccepted: Bool,
        preferredPackageManager: String,
        immersiveModeEnabled: Bool,
        prefersGuidedAccess: Bool,
        appearanceStyle: SKYOSAppearanceStyle,
        dailyDriverMirrorEnabled: Bool,
        enabledBridgePermissions: [SKYOSPermission],
        mirroredApps: [SKYOSAppID],
        desktopMirror: SKYOSDesktopMirrorLayout,
        dailyDriverSetupCompleted: Bool,
        dailyDriverSetupCompletedAt: Date?
    ) {
        self.isDarkMode = isDarkMode
        self.wallpaperName = wallpaperName
        self.hapticsEnabled = hapticsEnabled
        self.onboardingAccepted = onboardingAccepted
        self.preferredPackageManager = preferredPackageManager
        self.immersiveModeEnabled = immersiveModeEnabled
        self.prefersGuidedAccess = prefersGuidedAccess
        self.appearanceStyle = appearanceStyle
        self.dailyDriverMirrorEnabled = dailyDriverMirrorEnabled
        self.enabledBridgePermissions = enabledBridgePermissions
        self.mirroredApps = mirroredApps
        self.desktopMirror = desktopMirror
        self.dailyDriverSetupCompleted = dailyDriverSetupCompleted
        self.dailyDriverSetupCompletedAt = dailyDriverSetupCompletedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isDarkMode = try container.decodeIfPresent(Bool.self, forKey: .isDarkMode) ?? false
        wallpaperName = try container.decodeIfPresent(String.self, forKey: .wallpaperName) ?? "Aqua"
        hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        onboardingAccepted = try container.decodeIfPresent(Bool.self, forKey: .onboardingAccepted) ?? false
        preferredPackageManager = try container.decodeIfPresent(String.self, forKey: .preferredPackageManager) ?? "None"
        immersiveModeEnabled = try container.decodeIfPresent(Bool.self, forKey: .immersiveModeEnabled) ?? true
        prefersGuidedAccess = try container.decodeIfPresent(Bool.self, forKey: .prefersGuidedAccess) ?? false
        appearanceStyle = try container.decodeIfPresent(SKYOSAppearanceStyle.self, forKey: .appearanceStyle) ?? .currentDevice
        dailyDriverMirrorEnabled = try container.decodeIfPresent(Bool.self, forKey: .dailyDriverMirrorEnabled) ?? false
        enabledBridgePermissions = try container.decodeIfPresent([SKYOSPermission].self, forKey: .enabledBridgePermissions) ?? []
        mirroredApps = try container.decodeIfPresent([SKYOSAppID].self, forKey: .mirroredApps) ?? []
        desktopMirror = try container.decodeIfPresent(SKYOSDesktopMirrorLayout.self, forKey: .desktopMirror) ?? .default
        dailyDriverSetupCompleted = try container.decodeIfPresent(Bool.self, forKey: .dailyDriverSetupCompleted) ?? false
        dailyDriverSetupCompletedAt = try container.decodeIfPresent(Date.self, forKey: .dailyDriverSetupCompletedAt)
    }

    static let `default` = SKYOSSettings(
        isDarkMode: false,
        wallpaperName: "Aqua",
        hapticsEnabled: true,
        onboardingAccepted: false,
        preferredPackageManager: "None",
        immersiveModeEnabled: true,
        prefersGuidedAccess: false,
        appearanceStyle: .currentDevice,
        dailyDriverMirrorEnabled: false,
        enabledBridgePermissions: [],
        mirroredApps: [],
        desktopMirror: .default,
        dailyDriverSetupCompleted: false,
        dailyDriverSetupCompletedAt: nil
    )
}

struct SKYOSSaveSlot: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var createdAt: Date
    var payload: Data

    init(id: UUID = UUID(), name: String, createdAt: Date = Date(), payload: Data) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.payload = payload
    }
}

struct SKYOSNote: Codable, Equatable, Identifiable {
    let id: UUID
    var title: String
    var body: String
    var modifiedAt: Date

    init(id: UUID = UUID(), title: String, body: String, modifiedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.modifiedAt = modifiedAt
    }
}

struct SafariSessionMetadata: Codable, Equatable {
    var addressText: String
    var lastLoadedURL: URL?

    static let `default` = SafariSessionMetadata(addressText: "https://www.apple.com", lastLoadedURL: nil)
}

struct SKYOSNotification: Codable, Equatable, Identifiable {
    let id: UUID
    var title: String
    var message: String
    var createdAt: Date

    init(id: UUID = UUID(), title: String, message: String, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.message = message
        self.createdAt = createdAt
    }
}

struct SKYOSHomeScreenIcon: Codable, Equatable, Identifiable {
    var id: String { appID.rawValue }
    var appID: SKYOSAppID
    var displayName: String
    var customName: String?
    var iconAsset: String
    var page: Int
    var row: Int
    var column: Int
    var folderID: UUID?
    var removable: Bool
    var hidden: Bool
    var systemApp: Bool

    var effectiveName: String {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? displayName : trimmed
    }

    static func defaultLayout(from apps: [SKYOSAppID] = SKYOSState.defaultHomeLayout) -> [SKYOSHomeScreenIcon] {
        apps.enumerated().map { index, app in
            SKYOSHomeScreenIcon(
                appID: app,
                displayName: app.displayName,
                customName: nil,
                iconAsset: app.rawValue,
                page: index / 24,
                row: (index % 24) / 4,
                column: index % 4,
                folderID: nil,
                removable: app.isRemovableFromHomeScreen,
                hidden: false,
                systemApp: app.isSystemApp
            )
        }
    }
}

struct SKYOSHomeScreenIPATile: Codable, Equatable, Identifiable {
    var id: UUID
    var libraryItemID: UUID
    var displayName: String
    var customName: String?
    var page: Int
    var row: Int
    var column: Int
    var hidden: Bool

    var effectiveName: String {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? displayName : trimmed
    }
}

struct SKYOSHomeScreenFolder: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var page: Int
    var row: Int
    var column: Int
    var iconIDs: [SKYOSAppID]
}

enum SKYOSHomeScreenWidgetKind: String, Codable, CaseIterable {
    case clock
    case calendar
    case workspace
    case connectionStatus

    var title: String {
        switch self {
        case .clock: "Clock"
        case .calendar: "Calendar"
        case .workspace: "Workspace"
        case .connectionStatus: "Connections"
        }
    }
}

struct SKYOSHomeScreenWidget: Codable, Equatable, Identifiable {
    var id: UUID
    var kind: SKYOSHomeScreenWidgetKind
    var page: Int
    var row: Int
    var column: Int
    var hidden: Bool

    static let defaults: [SKYOSHomeScreenWidget] = [
        SKYOSHomeScreenWidget(id: UUID(), kind: .clock, page: 0, row: 0, column: 0, hidden: true),
        SKYOSHomeScreenWidget(id: UUID(), kind: .calendar, page: 0, row: 0, column: 0, hidden: true),
        SKYOSHomeScreenWidget(id: UUID(), kind: .workspace, page: 0, row: 0, column: 0, hidden: true),
        SKYOSHomeScreenWidget(id: UUID(), kind: .connectionStatus, page: 0, row: 0, column: 0, hidden: true)
    ]
}

struct SKYOSHomeScreenLayout: Codable, Equatable {
    var icons: [SKYOSHomeScreenIcon]
    var ipaTiles: [SKYOSHomeScreenIPATile]
    var folders: [SKYOSHomeScreenFolder]
    var widgets: [SKYOSHomeScreenWidget]
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case icons
        case ipaTiles
        case folders
        case widgets
        case updatedAt
    }

    init(icons: [SKYOSHomeScreenIcon], ipaTiles: [SKYOSHomeScreenIPATile] = [], folders: [SKYOSHomeScreenFolder], widgets: [SKYOSHomeScreenWidget] = SKYOSHomeScreenWidget.defaults, updatedAt: Date) {
        self.icons = icons
        self.ipaTiles = ipaTiles
        self.folders = folders
        self.widgets = widgets
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        icons = try container.decode([SKYOSHomeScreenIcon].self, forKey: .icons)
        ipaTiles = try container.decodeIfPresent([SKYOSHomeScreenIPATile].self, forKey: .ipaTiles) ?? []
        folders = try container.decode([SKYOSHomeScreenFolder].self, forKey: .folders)
        widgets = try container.decodeIfPresent([SKYOSHomeScreenWidget].self, forKey: .widgets) ?? SKYOSHomeScreenWidget.defaults
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    static func `default`() -> SKYOSHomeScreenLayout {
        SKYOSHomeScreenLayout(icons: SKYOSHomeScreenIcon.defaultLayout(), ipaTiles: [], folders: [], updatedAt: Date())
    }
}

struct SKYOSViewportLayout: Equatable {
    var viewport: CGSize
    var columns: Int
    var rows: Int
    var iconsPerPage: Int
    var iconSize: CGFloat
    var horizontalPadding: CGFloat
    var verticalGap: CGFloat
    var usableGridHeight: CGFloat
    var pageCount: Int

    var statusBarHeight: CGFloat { 34 }
    var dockHeight: CGFloat { 96 }
}

enum SKYOSHomeScreenLayoutEngine {
    static func layout(for viewport: CGSize, itemCount: Int) -> SKYOSViewportLayout {
        let width = max(viewport.width, 240)
        let height = max(viewport.height, 320)
        let horizontalPadding = min(max(width * 0.055, 12), 28)
        let iconSize = min(max((width - horizontalPadding * 2) / 5.2, 46), 68)
        let labelHeight: CGFloat = 28
        let verticalGap = min(max(height * 0.018, 8), 18)
        let cellHeight = iconSize + labelHeight + verticalGap
        let reservedHeight: CGFloat = 34 + 96 + 44
        let usableGridHeight = max(height - reservedHeight, cellHeight)
        let columns = max(3, min(5, Int((width - horizontalPadding * 2) / max(iconSize + 14, 1))))
        let rows = max(1, Int(usableGridHeight / max(cellHeight, 1)))
        let iconsPerPage = max(1, columns * rows)
        let pageCount = max(1, Int(ceil(Double(max(itemCount, 1)) / Double(iconsPerPage))))
        return SKYOSViewportLayout(
            viewport: viewport,
            columns: columns,
            rows: rows,
            iconsPerPage: iconsPerPage,
            iconSize: iconSize,
            horizontalPadding: horizontalPadding,
            verticalGap: verticalGap,
            usableGridHeight: usableGridHeight,
            pageCount: pageCount
        )
    }

    static func paginate(_ layout: SKYOSHomeScreenLayout, viewport: CGSize) -> SKYOSHomeScreenLayout {
        var updated = layout
        let visibleIconCount = updated.icons.filter { !$0.hidden && $0.folderID == nil }.count
        let visibleTileCount = updated.ipaTiles.filter { !$0.hidden }.count
        let visibleWidgetCount = updated.widgets.filter { !$0.hidden }.count
        let viewportLayout = Self.layout(for: viewport, itemCount: visibleIconCount + visibleTileCount + visibleWidgetCount)
        let perPage = viewportLayout.iconsPerPage
        var position = 0
        for index in updated.icons.indices {
            guard !updated.icons[index].hidden, updated.icons[index].folderID == nil else { continue }
            updated.icons[index].page = position / perPage
            updated.icons[index].row = (position % perPage) / viewportLayout.columns
            updated.icons[index].column = (position % perPage) % viewportLayout.columns
            position += 1
        }
        for index in updated.ipaTiles.indices {
            guard !updated.ipaTiles[index].hidden else { continue }
            updated.ipaTiles[index].page = position / perPage
            updated.ipaTiles[index].row = (position % perPage) / viewportLayout.columns
            updated.ipaTiles[index].column = (position % perPage) % viewportLayout.columns
            position += 1
        }
        for index in updated.widgets.indices {
            guard !updated.widgets[index].hidden else { continue }
            updated.widgets[index].page = position / perPage
            updated.widgets[index].row = (position % perPage) / viewportLayout.columns
            updated.widgets[index].column = (position % perPage) % viewportLayout.columns
            position += 1
        }
        return updated
    }

    static func reorderIcon(_ appID: SKYOSAppID, before targetID: SKYOSAppID, in layout: SKYOSHomeScreenLayout, viewport: CGSize) -> SKYOSHomeScreenLayout {
        var updated = layout
        guard appID != targetID,
              let from = updated.icons.firstIndex(where: { $0.appID == appID }),
              let to = updated.icons.firstIndex(where: { $0.appID == targetID }) else {
            return paginate(updated, viewport: viewport)
        }
        let item = updated.icons.remove(at: from)
        let insertIndex = from < to ? max(0, to - 1) : to
        updated.icons.insert(item, at: insertIndex)
        updated.updatedAt = Date()
        return paginate(updated, viewport: viewport)
    }

    static func createFolder(with firstID: SKYOSAppID, and secondID: SKYOSAppID, named name: String = "Folder", in layout: SKYOSHomeScreenLayout, viewport: CGSize) -> SKYOSHomeScreenLayout {
        var updated = layout
        guard firstID != secondID,
              let first = updated.icons.firstIndex(where: { $0.appID == firstID }),
              let second = updated.icons.firstIndex(where: { $0.appID == secondID }) else {
            return paginate(updated, viewport: viewport)
        }
        let folderID = UUID()
        let page = updated.icons[first].page
        let row = updated.icons[first].row
        let column = updated.icons[first].column
        updated.icons[first].folderID = folderID
        updated.icons[second].folderID = folderID
        updated.folders.append(SKYOSHomeScreenFolder(id: folderID, name: name.isEmpty ? "Folder" : name, page: page, row: row, column: column, iconIDs: [firstID, secondID]))
        updated.updatedAt = Date()
        return paginate(updated, viewport: viewport)
    }

    static func renameFolder(_ folderID: UUID, to name: String, in layout: SKYOSHomeScreenLayout) -> SKYOSHomeScreenLayout {
        var updated = layout
        guard let index = updated.folders.firstIndex(where: { $0.id == folderID }) else { return updated }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.folders[index].name = trimmed.isEmpty ? "Folder" : trimmed
        updated.updatedAt = Date()
        return updated
    }

    static func cleanedFolders(in layout: SKYOSHomeScreenLayout, viewport: CGSize) -> SKYOSHomeScreenLayout {
        var updated = layout
        for folder in updated.folders {
            let members = updated.icons.filter { $0.folderID == folder.id && !$0.hidden }
            if members.count <= 1 {
                for index in updated.icons.indices where updated.icons[index].folderID == folder.id {
                    updated.icons[index].folderID = nil
                }
                updated.folders.removeAll { $0.id == folder.id }
            }
        }
        updated.updatedAt = Date()
        return paginate(updated, viewport: viewport)
    }
}

struct SKYOSState: Codable, Equatable {
    var isLocked: Bool
    var homeLayout: [SKYOSAppID]
    var dockLayout: [SKYOSAppID]
    var openWindows: [SKYOSWindow]
    var activeWindowID: UUID?
    var notes: [SKYOSNote]
    var settings: SKYOSSettings
    var filesystem: SimulatedFileSystem
    var safariSession: SafariSessionMetadata
    var notifications: [SKYOSNotification]
    var manifests: [SKYOSAppManifest]
    var permissionLabels: [SKYOSPermission: PermissionStatusLabel]
    var privacyReport: [PrivacyAccessLog]
    var installedPackages: [SKYOSInstalledPackage]
    var jailbreakProfile: JailbreakProfile
    var jailbreakExperienceProfile: SKYOSJailbreakExperienceProfile
    var realismSettings: SKYOSRealismSettings
    var diagnostics: [SKYOSDiagnosticEvent]
    var terminalHistory: [String]
    var terminalWorkingDirectory: String
    var terminalEnvironment: [String: String]
    var terminalAliases: [String: String]
    var userPasswords: [String: String]
    var rootLoginEnabled: Bool
    var terminalPendingPasswordUser: String?
    var ipaReports: [IPAInspectionReport]
    var ipaLibrary: [SKYOSIPALibraryItem]
    var sileoWrapper: SileoWrapperMetadata?
    var debReports: [DebInspectionReport]
    var hookConsoleEntries: [HookConsoleEntry]
    var repos: [SimulatedRepo]
    var packageQueue: [SKYOSQueuedPackage]
    var packageLogs: [SKYOSPackageLogEntry]
    var installedTweaks: [SKYOSTweakManifest]
    var tweakSettings: [String: [String: String]]
    var hookInvocations: [HookInvocation]
    var tweakPrivacyReport: [TweakPrivacyAccessLog]
    var services: [SKYOSService]
    var openSSHConfiguration: SKYOSOpenSSHConfiguration
    var callHistory: [SKYOSCallHistoryEntry]
    var currentWorkspaceName: String
    var workspaces: [SKYOSWorkspace]
    var connectionProfiles: [SKYOSConnectionProfile]
    var researchCases: [SKYOSResearchCase]
    var evidenceRecords: [SKYOSEvidenceRecord]
    var saveSlots: [SKYOSSaveSlot]
    var resourcesBootstrapped: Bool
    var fakerootEnabled: Bool
    var rootShellEnabled: Bool
    var packageManagersEnabled: Bool
    var tweakLoaderEnabled: Bool
    var fakeServicesEnabled: Bool
    var safeModeEnabled: Bool
    var startupPhase: SKYOSStartupPhase
    var startupFailure: SKYOSStartupFailure?

    static let defaultHomeLayout: [SKYOSAppID] = [
        .workspaceManager, .researchNotebook, .evidenceLocker, .connectionHub,
        .settings, .files, .terminal, .services,
        .logViewer, .phone, .network, .openSSH,
        .about, .notes, .photos, .camera
    ]
    static let defaultDockLayout: [SKYOSAppID] = [.terminal, .files, .settings, .connectionHub]

    enum CodingKeys: String, CodingKey {
        case isLocked
        case homeLayout
        case dockLayout
        case openWindows
        case activeWindowID
        case notes
        case settings
        case filesystem
        case safariSession
        case notifications
        case manifests
        case permissionLabels
        case privacyReport
        case installedPackages
        case jailbreakProfile
        case jailbreakExperienceProfile
        case realismSettings
        case diagnostics
        case terminalHistory
        case terminalWorkingDirectory
        case terminalEnvironment
        case terminalAliases
        case userPasswords
        case rootLoginEnabled
        case terminalPendingPasswordUser
        case ipaReports
        case ipaLibrary
        case sileoWrapper
        case debReports
        case hookConsoleEntries
        case repos
        case packageQueue
        case packageLogs
        case installedTweaks
        case tweakSettings
        case hookInvocations
        case tweakPrivacyReport
        case services
        case openSSHConfiguration
        case callHistory
        case currentWorkspaceName
        case workspaces
        case connectionProfiles
        case researchCases
        case evidenceRecords
        case saveSlots
        case resourcesBootstrapped
        case fakerootEnabled
        case rootShellEnabled
        case packageManagersEnabled
        case tweakLoaderEnabled
        case fakeServicesEnabled
        case safeModeEnabled
        case startupPhase
        case startupFailure
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isLocked = try container.decode(Bool.self, forKey: .isLocked)
        homeLayout = try container.decode([SKYOSAppID].self, forKey: .homeLayout)
        dockLayout = try container.decode([SKYOSAppID].self, forKey: .dockLayout)
        openWindows = try container.decode([SKYOSWindow].self, forKey: .openWindows)
        activeWindowID = try container.decodeIfPresent(UUID.self, forKey: .activeWindowID)
        notes = try container.decode([SKYOSNote].self, forKey: .notes)
        settings = try container.decode(SKYOSSettings.self, forKey: .settings)
        filesystem = try container.decode(SimulatedFileSystem.self, forKey: .filesystem)
        safariSession = try container.decode(SafariSessionMetadata.self, forKey: .safariSession)
        notifications = try container.decode([SKYOSNotification].self, forKey: .notifications)
        manifests = try container.decode([SKYOSAppManifest].self, forKey: .manifests)
        permissionLabels = try container.decode([SKYOSPermission: PermissionStatusLabel].self, forKey: .permissionLabels)
        privacyReport = try container.decode([PrivacyAccessLog].self, forKey: .privacyReport)
        installedPackages = try container.decode([SKYOSInstalledPackage].self, forKey: .installedPackages)
        jailbreakProfile = try container.decode(JailbreakProfile.self, forKey: .jailbreakProfile)
        jailbreakExperienceProfile = try container.decodeIfPresent(SKYOSJailbreakExperienceProfile.self, forKey: .jailbreakExperienceProfile) ?? .unc0ver14
        realismSettings = try container.decodeIfPresent(SKYOSRealismSettings.self, forKey: .realismSettings) ?? .default
        diagnostics = try container.decodeIfPresent([SKYOSDiagnosticEvent].self, forKey: .diagnostics) ?? []
        terminalHistory = try container.decode([String].self, forKey: .terminalHistory)
        terminalWorkingDirectory = try container.decodeIfPresent(String.self, forKey: .terminalWorkingDirectory) ?? "/var/mobile"
        terminalEnvironment = try container.decodeIfPresent([String: String].self, forKey: .terminalEnvironment) ?? SKYOSState.defaultTerminalEnvironment
        terminalAliases = try container.decodeIfPresent([String: String].self, forKey: .terminalAliases) ?? SKYOSState.defaultTerminalAliases
        userPasswords = try container.decodeIfPresent([String: String].self, forKey: .userPasswords) ?? SKYOSState.defaultUserPasswords
        rootLoginEnabled = try container.decodeIfPresent(Bool.self, forKey: .rootLoginEnabled) ?? true
        terminalPendingPasswordUser = try container.decodeIfPresent(String.self, forKey: .terminalPendingPasswordUser)
        ipaReports = try container.decode([IPAInspectionReport].self, forKey: .ipaReports)
        ipaLibrary = try container.decodeIfPresent([SKYOSIPALibraryItem].self, forKey: .ipaLibrary) ?? ipaReports.map {
            SKYOSIPALibraryItem(id: $0.id, report: $0, importedAt: Date(), sourceFileName: $0.fileName, cachedIconPath: $0.extractedIconPath, userIconPath: nil)
        }
        sileoWrapper = try container.decodeIfPresent(SileoWrapperMetadata.self, forKey: .sileoWrapper)
        debReports = try container.decode([DebInspectionReport].self, forKey: .debReports)
        hookConsoleEntries = try container.decode([HookConsoleEntry].self, forKey: .hookConsoleEntries)
        repos = try container.decode([SimulatedRepo].self, forKey: .repos)
        packageQueue = try container.decodeIfPresent([SKYOSQueuedPackage].self, forKey: .packageQueue) ?? []
        packageLogs = try container.decodeIfPresent([SKYOSPackageLogEntry].self, forKey: .packageLogs) ?? []
        installedTweaks = try container.decode([SKYOSTweakManifest].self, forKey: .installedTweaks)
        tweakSettings = try container.decode([String: [String: String]].self, forKey: .tweakSettings)
        hookInvocations = try container.decode([HookInvocation].self, forKey: .hookInvocations)
        tweakPrivacyReport = try container.decode([TweakPrivacyAccessLog].self, forKey: .tweakPrivacyReport)
        services = try container.decodeIfPresent([SKYOSService].self, forKey: .services) ?? SKYOSState.defaultServices
        openSSHConfiguration = try container.decodeIfPresent(SKYOSOpenSSHConfiguration.self, forKey: .openSSHConfiguration) ?? .default
        callHistory = try container.decodeIfPresent([SKYOSCallHistoryEntry].self, forKey: .callHistory) ?? []
        currentWorkspaceName = try container.decodeIfPresent(String.self, forKey: .currentWorkspaceName) ?? "Research"
        workspaces = try container.decodeIfPresent([SKYOSWorkspace].self, forKey: .workspaces) ?? SKYOSState.defaultWorkspaces
        connectionProfiles = try container.decodeIfPresent([SKYOSConnectionProfile].self, forKey: .connectionProfiles) ?? []
        researchCases = try container.decodeIfPresent([SKYOSResearchCase].self, forKey: .researchCases) ?? []
        evidenceRecords = try container.decodeIfPresent([SKYOSEvidenceRecord].self, forKey: .evidenceRecords) ?? []
        saveSlots = try container.decode([SKYOSSaveSlot].self, forKey: .saveSlots)
        resourcesBootstrapped = try container.decode(Bool.self, forKey: .resourcesBootstrapped)
        fakerootEnabled = try container.decode(Bool.self, forKey: .fakerootEnabled)
        rootShellEnabled = try container.decode(Bool.self, forKey: .rootShellEnabled)
        packageManagersEnabled = try container.decode(Bool.self, forKey: .packageManagersEnabled)
        tweakLoaderEnabled = try container.decode(Bool.self, forKey: .tweakLoaderEnabled)
        fakeServicesEnabled = try container.decode(Bool.self, forKey: .fakeServicesEnabled)
        safeModeEnabled = try container.decode(Bool.self, forKey: .safeModeEnabled)
        startupPhase = try container.decodeIfPresent(SKYOSStartupPhase.self, forKey: .startupPhase) ?? .notStarted
        startupFailure = try container.decodeIfPresent(SKYOSStartupFailure.self, forKey: .startupFailure)
    }

    init(
        isLocked: Bool,
        homeLayout: [SKYOSAppID],
        dockLayout: [SKYOSAppID],
        openWindows: [SKYOSWindow],
        activeWindowID: UUID?,
        notes: [SKYOSNote],
        settings: SKYOSSettings,
        filesystem: SimulatedFileSystem,
        safariSession: SafariSessionMetadata,
        notifications: [SKYOSNotification],
        manifests: [SKYOSAppManifest],
        permissionLabels: [SKYOSPermission: PermissionStatusLabel],
        privacyReport: [PrivacyAccessLog],
        installedPackages: [SKYOSInstalledPackage],
        jailbreakProfile: JailbreakProfile,
        jailbreakExperienceProfile: SKYOSJailbreakExperienceProfile,
        realismSettings: SKYOSRealismSettings,
        diagnostics: [SKYOSDiagnosticEvent],
        terminalHistory: [String],
        terminalWorkingDirectory: String,
        terminalEnvironment: [String: String],
        terminalAliases: [String: String],
        userPasswords: [String: String],
        rootLoginEnabled: Bool,
        terminalPendingPasswordUser: String?,
        ipaReports: [IPAInspectionReport],
        ipaLibrary: [SKYOSIPALibraryItem],
        sileoWrapper: SileoWrapperMetadata?,
        debReports: [DebInspectionReport],
        hookConsoleEntries: [HookConsoleEntry],
        repos: [SimulatedRepo],
        packageQueue: [SKYOSQueuedPackage],
        packageLogs: [SKYOSPackageLogEntry],
        installedTweaks: [SKYOSTweakManifest],
        tweakSettings: [String: [String: String]],
        hookInvocations: [HookInvocation],
        tweakPrivacyReport: [TweakPrivacyAccessLog],
        services: [SKYOSService],
        openSSHConfiguration: SKYOSOpenSSHConfiguration,
        callHistory: [SKYOSCallHistoryEntry],
        currentWorkspaceName: String,
        workspaces: [SKYOSWorkspace],
        connectionProfiles: [SKYOSConnectionProfile],
        researchCases: [SKYOSResearchCase],
        evidenceRecords: [SKYOSEvidenceRecord],
        saveSlots: [SKYOSSaveSlot],
        resourcesBootstrapped: Bool,
        fakerootEnabled: Bool,
        rootShellEnabled: Bool,
        packageManagersEnabled: Bool,
        tweakLoaderEnabled: Bool,
        fakeServicesEnabled: Bool,
        safeModeEnabled: Bool,
        startupPhase: SKYOSStartupPhase = .notStarted,
        startupFailure: SKYOSStartupFailure? = nil
    ) {
        self.isLocked = isLocked
        self.homeLayout = homeLayout
        self.dockLayout = dockLayout
        self.openWindows = openWindows
        self.activeWindowID = activeWindowID
        self.notes = notes
        self.settings = settings
        self.filesystem = filesystem
        self.safariSession = safariSession
        self.notifications = notifications
        self.manifests = manifests
        self.permissionLabels = permissionLabels
        self.privacyReport = privacyReport
        self.installedPackages = installedPackages
        self.jailbreakProfile = jailbreakProfile
        self.jailbreakExperienceProfile = jailbreakExperienceProfile
        self.realismSettings = realismSettings
        self.diagnostics = diagnostics
        self.terminalHistory = terminalHistory
        self.terminalWorkingDirectory = terminalWorkingDirectory
        self.terminalEnvironment = terminalEnvironment
        self.terminalAliases = terminalAliases
        self.userPasswords = userPasswords
        self.rootLoginEnabled = rootLoginEnabled
        self.terminalPendingPasswordUser = terminalPendingPasswordUser
        self.ipaReports = ipaReports
        self.ipaLibrary = ipaLibrary
        self.sileoWrapper = sileoWrapper
        self.debReports = debReports
        self.hookConsoleEntries = hookConsoleEntries
        self.repos = repos
        self.packageQueue = packageQueue
        self.packageLogs = packageLogs
        self.installedTweaks = installedTweaks
        self.tweakSettings = tweakSettings
        self.hookInvocations = hookInvocations
        self.tweakPrivacyReport = tweakPrivacyReport
        self.services = services
        self.openSSHConfiguration = openSSHConfiguration
        self.callHistory = callHistory
        self.currentWorkspaceName = currentWorkspaceName
        self.workspaces = workspaces
        self.connectionProfiles = connectionProfiles
        self.researchCases = researchCases
        self.evidenceRecords = evidenceRecords
        self.saveSlots = saveSlots
        self.resourcesBootstrapped = resourcesBootstrapped
        self.fakerootEnabled = fakerootEnabled
        self.rootShellEnabled = rootShellEnabled
        self.packageManagersEnabled = packageManagersEnabled
        self.tweakLoaderEnabled = tweakLoaderEnabled
        self.fakeServicesEnabled = fakeServicesEnabled
        self.safeModeEnabled = safeModeEnabled
        self.startupPhase = startupPhase
        self.startupFailure = startupFailure
    }

    static var defaultServices: [SKYOSService] {
        [
            SKYOSService(
                id: "com.liquidsky.skyos.services.openssh",
                name: "OpenSSH Server",
                description: "SKYOS-contained SSH service. Disabled by default and limited to the SKYOS Filesystem.",
                status: .stopped,
                port: 2222,
                fingerprint: "SHA256:SKYOS-LOCAL-RESEARCH",
                requiresPermission: .localNetwork,
                logs: ["Installed disabled by default."]
            ),
            SKYOSService(
                id: "com.liquidsky.skyos.services.ui",
                name: "SKYOS UI",
                description: "Home screen, windowing, layout persistence, and local app lifecycle.",
                status: .running,
                port: nil,
                fingerprint: nil,
                requiresPermission: nil,
                logs: ["UI service loaded."]
            )
        ]
    }

    static var defaultWorkspaces: [SKYOSWorkspace] {
        ["Research", "Development", "Travel", "Personal"].map { SKYOSWorkspace.named($0) }
    }

    static var defaultTerminalEnvironment: [String: String] {
        [
            "HOME": "/var/mobile",
            "USER": "mobile",
            "SHELL": "/usr/bin/skyos-bash",
            "PATH": "/usr/bin:/usr/sbin:/bin:/sbin:/Applications",
            "TERM": "xterm-256color",
            "SKYOS_ROOT": "mounted"
        ]
    }

    static var defaultTerminalAliases: [String: String] {
        [
            "ll": "ls -la",
            "la": "ls -a",
            "cls": "clear"
        ]
    }

    static var defaultUserPasswords: [String: String] {
        [
            "mobile": "skyssh",
            "root": "skyssh"
        ]
    }

    static func fresh() -> SKYOSState {
        var fs = SimulatedFileSystem()
        fs.createDirectory("/Documents")
        fs.writeFile("/Documents/readme.txt", contents: "Welcome to SKYOS Environment.\nThis is your SKYOS Root.")
        fs.createDirectory("/Photos")
        fs.writeFile("/Photos/library.txt", contents: "SKYOS Photos metadata lives here.")
        fs.installJailbreakSkeleton(profile: .disabled)

        return SKYOSState(
            isLocked: true,
            homeLayout: defaultHomeLayout,
            dockLayout: defaultDockLayout,
            openWindows: [],
            activeWindowID: nil,
            notes: [
                SKYOSNote(title: "Welcome", body: "SKYOS Environment is ready. Technical boundaries are available in Settings, Privacy, and Diagnostics.")
            ],
            settings: .default,
            filesystem: fs,
            safariSession: .default,
            notifications: [
                SKYOSNotification(title: "SKYOS Environment", message: "Your SKYOS workspace is ready.")
            ],
            manifests: SKYOSAppManifest.builtIns,
            permissionLabels: Dictionary(uniqueKeysWithValues: SKYOSPermission.allCases.map { ($0, .notDetermined) }),
            privacyReport: [],
            installedPackages: [],
            jailbreakProfile: .iOS15Mode,
            jailbreakExperienceProfile: .unc0ver14,
            realismSettings: .default,
            diagnostics: [],
            terminalHistory: [],
            terminalWorkingDirectory: "/var/mobile",
            terminalEnvironment: defaultTerminalEnvironment,
            terminalAliases: defaultTerminalAliases,
            userPasswords: defaultUserPasswords,
            rootLoginEnabled: false,
            terminalPendingPasswordUser: nil,
            ipaReports: [],
            ipaLibrary: [],
            sileoWrapper: .default,
            debReports: [],
            hookConsoleEntries: [],
            repos: SimulatedRepo.defaults,
            packageQueue: [],
            packageLogs: [],
            installedTweaks: [],
            tweakSettings: [:],
            hookInvocations: [],
            tweakPrivacyReport: [],
            services: defaultServices,
            openSSHConfiguration: .default,
            callHistory: [],
            currentWorkspaceName: "Research",
            workspaces: defaultWorkspaces,
            connectionProfiles: [],
            researchCases: [
                SKYOSResearchCase(
                    workspaceName: "Research",
                    title: "Default Research Case",
                    summary: "Timeline for SKYOS research notes and evidence.",
                    tags: ["research"],
                    priority: .medium,
                    timeline: []
                )
            ],
            evidenceRecords: [],
            saveSlots: [],
            resourcesBootstrapped: false,
            fakerootEnabled: true,
            rootShellEnabled: true,
            packageManagersEnabled: false,
            tweakLoaderEnabled: true,
            fakeServicesEnabled: true,
            safeModeEnabled: false,
            startupPhase: .notStarted,
            startupFailure: nil
        )
    }
}
