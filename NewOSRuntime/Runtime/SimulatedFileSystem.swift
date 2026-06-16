import Foundation

enum SimulatedFileSystemError: Error, Equatable {
    case invalidPath
    case notFound
    case notDirectory
}

struct SimulatedFileNode: Codable, Equatable, Identifiable {
    var id: String { path }
    var path: String
    var isDirectory: Bool
    var contents: String?
    var modifiedAt: Date
}

struct SimulatedFileSystem: Codable, Equatable {
    private(set) var nodes: [String: SimulatedFileNode] = [
        "/": SimulatedFileNode(path: "/", isDirectory: true, contents: nil, modifiedAt: Date())
    ]

    mutating func createDirectory(_ path: String) {
        let normalized = normalize(path)
        nodes[normalized] = SimulatedFileNode(path: normalized, isDirectory: true, contents: nil, modifiedAt: Date())
    }

    mutating func writeFile(_ path: String, contents: String) {
        let normalized = normalize(path)
        nodes[normalized] = SimulatedFileNode(path: normalized, isDirectory: false, contents: contents, modifiedAt: Date())
    }

    mutating func chmod(_ path: String, mode: String) throws {
        let normalized = normalize(path)
        guard var node = nodes[normalized] else { throw SimulatedFileSystemError.notFound }
        node.contents = (node.contents ?? "") + "\n# simulated chmod \(mode)"
        node.modifiedAt = Date()
        nodes[normalized] = node
    }

    mutating func chown(_ path: String, owner: String) throws {
        let normalized = normalize(path)
        guard var node = nodes[normalized] else { throw SimulatedFileSystemError.notFound }
        node.contents = (node.contents ?? "") + "\n# simulated chown \(owner)"
        node.modifiedAt = Date()
        nodes[normalized] = node
    }

    mutating func touch(_ path: String) {
        let normalized = normalize(path)
        if var node = nodes[normalized] {
            node.modifiedAt = Date()
            nodes[normalized] = node
        } else {
            writeFile(normalized, contents: "")
        }
    }

    mutating func remove(_ path: String) throws {
        let normalized = normalize(path)
        guard normalized != "/", nodes[normalized] != nil else { throw SimulatedFileSystemError.notFound }
        nodes.keys.filter { $0 == normalized || $0.hasPrefix(normalized + "/") }.forEach {
            nodes.removeValue(forKey: $0)
        }
    }

    mutating func copy(_ source: String, to destination: String) throws {
        let sourcePath = normalize(source)
        let destinationPath = normalize(destination)
        guard let sourceNode = nodes[sourcePath] else { throw SimulatedFileSystemError.notFound }
        if sourceNode.isDirectory {
            createDirectory(destinationPath)
            let prefix = sourcePath == "/" ? "/" : sourcePath + "/"
            for node in nodes.values where node.path.hasPrefix(prefix) {
                let suffix = String(node.path.dropFirst(prefix.count))
                let target = normalize(destinationPath + "/" + suffix)
                if node.isDirectory {
                    createDirectory(target)
                } else {
                    writeFile(target, contents: node.contents ?? "")
                }
            }
        } else {
            writeFile(destinationPath, contents: sourceNode.contents ?? "")
        }
    }

    mutating func move(_ source: String, to destination: String) throws {
        try copy(source, to: destination)
        try remove(source)
    }

    mutating func rename(_ path: String, to newName: String) throws {
        let normalized = normalize(path)
        guard normalized != "/", nodes[normalized] != nil else { throw SimulatedFileSystemError.notFound }
        let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
        let target = "/" + ([parent, newName].filter { $0.isEmpty == false }.joined(separator: "/"))
        try move(normalized, to: target)
    }

    func readFile(_ path: String) throws -> String {
        let normalized = normalize(path)
        guard let node = nodes[normalized] else { throw SimulatedFileSystemError.notFound }
        guard !node.isDirectory else { throw SimulatedFileSystemError.notDirectory }
        return node.contents ?? ""
    }

    func list(_ path: String = "/") throws -> [SimulatedFileNode] {
        let normalized = normalize(path)
        guard nodes[normalized] != nil else { throw SimulatedFileSystemError.notFound }
        let prefix = normalized == "/" ? "/" : normalized + "/"
        return nodes.values
            .filter { $0.path != normalized && $0.path.hasPrefix(prefix) }
            .filter { String($0.path.dropFirst(prefix.count)).contains("/") == false }
            .sorted { $0.path < $1.path }
    }

    func normalize(_ path: String) -> String {
        guard path.isEmpty == false else { return "/" }
        var components = path.split(separator: "/").map(String.init)
        components.removeAll { $0 == "." }
        var stack: [String] = []
        for component in components {
            if component == ".." {
                _ = stack.popLast()
            } else {
                stack.append(component)
            }
        }
        return "/" + stack.joined(separator: "/")
    }

    mutating func installJailbreakSkeleton(profile: JailbreakProfile) {
        ["/Applications", "/var", "/var/mobile", "/Library", "/System", "/System/Library"].forEach {
            createDirectory($0)
        }
        switch profile {
        case .disabled:
            break
        case .iOS14Mode:
            ["/Library/MobileSubstrate", "/var/lib", "/var/lib/dpkg", "/etc", "/etc/apt"].forEach { createDirectory($0) }
            writeFile("/etc/apt/sources.list", contents: "# SKYOS package sources")
        case .iOS15Mode:
            let uuid = "SIMULATED-ROOTLESS-UUID"
            ["/var/jb", "/private", "/private/preboot", "/private/preboot/\(uuid)", "/private/preboot/\(uuid)/jb"].forEach { createDirectory($0) }
            writeFile("/var/jb/README.txt", contents: "Simulated rootless jailbreak prefix.")
        }
        let profileText = profile == .disabled ? "sandboxed demo profile disabled" : "\(profile.displayName): simulated jailbreak environment"
        writeFile("/var/jb/profile.txt", contents: profileText)
        writeFile("/Library/MobileSubstrate/README.txt", contents: "Simulated MobileSubstrate directory. No native tweaks are loaded.")
    }
}
