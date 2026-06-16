import Foundation

enum SKYOSHostPlatform: String, Codable, CaseIterable, Equatable {
    case iOSApp = "iOS App"
    case macOSIntel = "Intel macOS"
    case macOSAppleSilicon = "Apple Silicon macOS"
    case linux = "Linux"
    case windows = "Windows"
}

struct SKYOSHostCapabilities: Codable, Equatable {
    var platform: SKYOSHostPlatform
    var supportsExternalNetworkListener: Bool
    var supportsInAppSSHConsole: Bool
    var supportsFilePickerBridge: Bool
    var supportsClipboardBridge: Bool
    var supportsCameraBridge: Bool
    var supportsPhotosBridge: Bool
    var supportsContactsBridge: Bool
    var supportsNotificationsBridge: Bool
    var supportsLocationBridge: Bool
    var supportsBluetoothBridge: Bool
    var supportsLocalNetworkBridge: Bool
    var supportsHypervisor: Bool
    var supportsIOSKernelBoot: Bool
    var supportsHostNativePayloadExecution: Bool

    static func portableDefault(platform: SKYOSHostPlatform) -> SKYOSHostCapabilities {
        SKYOSHostCapabilities(
            platform: platform,
            supportsExternalNetworkListener: platform != .iOSApp,
            supportsInAppSSHConsole: true,
            supportsFilePickerBridge: platform == .iOSApp,
            supportsClipboardBridge: true,
            supportsCameraBridge: platform == .iOSApp,
            supportsPhotosBridge: platform == .iOSApp,
            supportsContactsBridge: platform == .iOSApp,
            supportsNotificationsBridge: platform == .iOSApp,
            supportsLocationBridge: platform == .iOSApp,
            supportsBluetoothBridge: platform == .iOSApp,
            supportsLocalNetworkBridge: true,
            supportsHypervisor: false,
            supportsIOSKernelBoot: false,
            supportsHostNativePayloadExecution: false
        )
    }
}

enum SKYOSHostOperation: String, Codable, Equatable {
    case bootImage
    case mountRootFS
    case readWorkspaceFile
    case writeWorkspaceFile
    case createSnapshot
    case restoreSnapshot
    case startService
    case stopService
    case openSSHConsole
    case requestPermissionBridge
    case installPackage
    case removePackage
}

enum SKYOSHostRuntimeError: Error, Equatable {
    case unsupportedOperation(String)
    case permissionDenied(String)
    case outsideWorkspace(String)
}

protocol SKYOSHostRuntimeAdapter {
    var capabilities: SKYOSHostCapabilities { get }
    var workspaceRoot: String { get }

    func validate(operation: SKYOSHostOperation) throws
    func containedPath(for skyosPath: String) throws -> String
    func canExecuteHostNativePayload(at skyosPath: String) -> Bool
}

struct SKYOSContainedHostRuntimeAdapter: SKYOSHostRuntimeAdapter {
    let capabilities: SKYOSHostCapabilities
    let workspaceRoot: String

    init(platform: SKYOSHostPlatform = .iOSApp, workspaceRoot: String = "/var/skyos") {
        self.capabilities = .portableDefault(platform: platform)
        self.workspaceRoot = workspaceRoot
    }

    func validate(operation: SKYOSHostOperation) throws {
        switch operation {
        case .openSSHConsole:
            guard capabilities.supportsInAppSSHConsole else {
                throw SKYOSHostRuntimeError.unsupportedOperation("SSH Console is unavailable on this host adapter.")
            }
        default:
            break
        }
    }

    func containedPath(for skyosPath: String) throws -> String {
        let normalized = SimulatedFileSystem().normalize(skyosPath)
        guard normalized.hasPrefix("/") else {
            throw SKYOSHostRuntimeError.outsideWorkspace(skyosPath)
        }
        return workspaceRoot + normalized
    }

    func canExecuteHostNativePayload(at skyosPath: String) -> Bool {
        false
    }
}

struct SKYOSPortableRuntimeContract: Codable, Equatable {
    var requiredSubsystems: [String]
    var preservedWorkflows: [String]
    var forbiddenDependencies: [String]

    static let vphoneCLIInspired = SKYOSPortableRuntimeContract(
        requiredSubsystems: [
            "Host abstraction layer",
            "Boot lifecycle manager",
            "Root filesystem manager",
            "Service manager",
            "User manager",
            "Terminal subsystem",
            "Snapshot and restore manager",
            "SSH Console"
        ],
        preservedWorkflows: [
            "Boot SKYOS image",
            "Mount isolated RootFS",
            "Manage mobile/root users",
            "Register contained services",
            "Open SSH Console into SKYOS filesystem",
            "Create checkpoint and rollback environment"
        ],
        forbiddenDependencies: [
            "Virtualization.framework",
            "PCC",
            "vphone-cli binaries",
            "iOS kernel boot",
            "Apple hypervisor APIs",
            "Apple private APIs",
            "Host native iOS payload execution"
        ]
    )
}
