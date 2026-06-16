import CryptoKit
import Foundation

enum SkyOSDataManager {
    static let schemaVersion = 1
    static let rootPath = "/var/mobile/Library/SKYOS"
    static let workspacesPath = "\(rootPath)/Workspaces"

    static func ensureBaseFolders(in filesystem: inout SimulatedFileSystem) {
        for path in [
            "/var",
            "/var/mobile",
            "/var/mobile/Library",
            rootPath,
            workspacesPath,
            "/var/log",
            "/var/log/skyos"
        ] {
            filesystem.createDirectory(path)
        }
    }

    static func workspacePath(_ name: String) -> String {
        "\(workspacesPath)/\(safeName(name))"
    }

    static func safeName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let filtered = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return filtered.isEmpty ? "Workspace" : filtered
    }

    static func writeJSON<T: Encodable>(_ value: T, to path: String, filesystem: inout SimulatedFileSystem, logPath: String? = nil) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(value)
            guard let string = String(data: data, encoding: .utf8) else { throw CocoaError(.fileWriteUnknown) }
            let parent = path.split(separator: "/").dropLast().joined(separator: "/")
            if parent.isEmpty == false { filesystem.createDirectory("/" + parent) }
            let backupPath = "\(path).bak"
            if let existing = try? filesystem.readFile(path), existing.isEmpty == false {
                filesystem.writeFile(backupPath, contents: existing)
            }
            filesystem.writeFile(path, contents: string)
        } catch {
            if let logPath {
                appendLog(logPath, "JSON write failed for \(path): \(error.localizedDescription)", filesystem: &filesystem)
            }
        }
    }

    static func readJSON<T: Decodable>(_ type: T.Type, from path: String, filesystem: inout SimulatedFileSystem, logPath: String? = nil) -> T? {
        do {
            let string = try filesystem.readFile(path)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(T.self, from: Data(string.utf8))
        } catch {
            if let existing = try? filesystem.readFile(path), existing.isEmpty == false {
                filesystem.writeFile("\(path).corrupt-\(Int(Date().timeIntervalSince1970))", contents: existing)
            }
            if let logPath {
                appendLog(logPath, "JSON parse failed for \(path): \(error.localizedDescription)", filesystem: &filesystem)
            }
            return nil
        }
    }

    static func appendLog(_ path: String, _ message: String, filesystem: inout SimulatedFileSystem) {
        filesystem.createDirectory("/var/log")
        filesystem.createDirectory("/var/log/skyos")
        let current = (try? filesystem.readFile(path)) ?? ""
        let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(redacted(message))"
        filesystem.writeFile(path, contents: current + (current.hasSuffix("\n") || current.isEmpty ? "" : "\n") + line + "\n")
    }

    static func hash(_ contents: String) -> String {
        SHA256.hash(data: Data(contents.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func redacted(_ text: String) -> String {
        var output = text
        for key in ["password", "token", "secret"] {
            output = output.replacingOccurrences(
                of: #"(?i)\#(key)\s*[:=]\s*[^ \n]+"#,
                with: "\(key)=REDACTED",
                options: .regularExpression
            )
        }
        return output.replacingOccurrences(of: #"(?i)(ssh\s+\S+:)[^@\s]+@"#, with: "$1REDACTED@", options: .regularExpression)
    }
}

struct SKYOSSchemaEnvelope: Codable, Equatable {
    var schemaVersion: Int
    var createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    static func now() -> SKYOSSchemaEnvelope {
        let date = Date()
        return SKYOSSchemaEnvelope(schemaVersion: SkyOSDataManager.schemaVersion, createdAt: date, updatedAt: date)
    }

    mutating func touch() {
        updatedAt = Date()
    }
}

enum SKYOSConnectionKind: String, Codable, CaseIterable {
    case ssh = "SSH"
    case web = "Web"
    case vnc = "VNC"
    case rdp = "RDP"
    case serial = "Serial"
}

enum SKYOSConnectionAuthType: String, Codable, CaseIterable {
    case password
    case keyPlaceholder
}

struct SKYOSConnectionProfile: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var kind: SKYOSConnectionKind
    var name: String
    var host: String
    var port: Int?
    var username: String
    var authType: SKYOSConnectionAuthType
    var workspaceName: String
    var url: String?
    var tags: [String]
    var notes: String
    var lastConnectedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, schema, kind, name, host, port, username, authType, workspaceName, url, tags, notes, lastConnectedAt
    }
}

enum SKYOSTimelineEntryType: String, Codable, CaseIterable {
    case note
    case commandOutput
    case screenshot
    case importedFile
    case link
    case connectionLog
}

enum SKYOSPriorityLabel: String, Codable, CaseIterable {
    case low
    case medium
    case high
    case critical
}

struct SKYOSEvidenceRecord: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var fileName: String
    var workspaceName: String
    var caseID: UUID?
    var storagePath: String
    var sha256: String
    var createdAt: Date
    var modifiedAt: Date
    var importedAt: Date
    var comments: String
    var tags: [String]
}

struct SKYOSTimelineEntry: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var timestamp: Date
    var type: SKYOSTimelineEntryType
    var title: String
    var body: String
    var tags: [String]
    var priority: SKYOSPriorityLabel
    var linkedEvidenceIDs: [UUID]
    var linkedConnectionProfileID: UUID?
    var linkedTerminalSessionID: UUID?
}

struct SKYOSResearchCase: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var workspaceName: String
    var title: String
    var summary: String
    var tags: [String]
    var priority: SKYOSPriorityLabel
    var timeline: [SKYOSTimelineEntry]
}

struct SKYOSWorkspaceSnapshot: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var workspaceName: String
    var timestamp: Date
    var userNotes: String
    var diffSummary: SKYOSWorkspaceDiffSummary
    var capturedWorkspace: SKYOSWorkspace
    var connections: [SKYOSConnectionProfile]
    var cases: [SKYOSResearchCase]
    var evidence: [SKYOSEvidenceRecord]
}

struct SKYOSWorkspaceDiffSummary: Codable, Equatable {
    var filesAdded: Int
    var filesRemoved: Int
    var notesChanged: Int
    var connectionsChanged: Int
    var servicesChanged: Int

    static let empty = SKYOSWorkspaceDiffSummary(filesAdded: 0, filesRemoved: 0, notesChanged: 0, connectionsChanged: 0, servicesChanged: 0)
}

struct SKYOSWorkspace: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var schema: SKYOSSchemaEnvelope = .now()
    var name: String
    var homeLayout: [SKYOSAppID]
    var dockLayout: [SKYOSAppID]
    var services: [SKYOSService]
    var openSSHConfiguration: SKYOSOpenSSHConfiguration
    var terminalSessionMetadata: [String]
    var appSettings: [String: String]
    var recentlyOpenedFiles: [String]
    var snapshots: [SKYOSWorkspaceSnapshot]

    static func named(_ name: String) -> SKYOSWorkspace {
        SKYOSWorkspace(
            name: name,
            homeLayout: SKYOSState.defaultHomeLayout,
            dockLayout: SKYOSState.defaultDockLayout,
            services: SKYOSState.defaultServices,
            openSSHConfiguration: .default,
            terminalSessionMetadata: [],
            appSettings: [:],
            recentlyOpenedFiles: [],
            snapshots: []
        )
    }
}
