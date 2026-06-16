import Foundation

struct SKYOSPersistenceStore {
    var url: URL
    var encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
    var decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static var live: SKYOSPersistenceStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return SKYOSPersistenceStore(url: base.appendingPathComponent("SKYOSRuntime/state.json"))
    }

    func load() -> SKYOSState? {
        if let data = try? Data(contentsOf: url),
           let state = try? decoder.decode(SKYOSState.self, from: data) {
            return state
        }

        let legacyURL = url
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("NewOSRuntime/state.json")
        guard let data = try? Data(contentsOf: legacyURL),
              let state = try? decoder.decode(SKYOSState.self, from: data) else {
            return nil
        }
        save(state)
        return state
    }

    func save(_ state: SKYOSState) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try encoder.encode(state)
            try data.write(to: url, options: [.atomic])
        } catch {
            assertionFailure("Failed to save SKYOS state: \(error)")
        }
    }
}

enum SKYOSBackupManager {
    static func encode(state: SKYOSState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(state)
    }

    static func decode(data: Data) throws -> SKYOSState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SKYOSState.self, from: data)
    }

    static func export(state: SKYOSState, to url: URL) throws {
        var target = url
        if target.pathExtension != "skyosbundle" {
            target.deletePathExtension()
            target.appendPathExtension("skyosbundle")
        }
        let payload = try encode(state: state)
        try payload.write(to: target, options: [.atomic])
    }

    static func importState(from url: URL) throws -> SKYOSState {
        let data = try Data(contentsOf: url)
        return try decode(data: data)
    }
}
