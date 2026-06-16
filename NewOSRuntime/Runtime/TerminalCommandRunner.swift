import Foundation

struct TerminalCommandRunner {
    var filesystem: SimulatedFileSystem
    var jailbreakProfile: JailbreakProfile
    var isRootSession: Bool

    init(filesystem: inout SimulatedFileSystem, jailbreakProfile: JailbreakProfile = .disabled, isRootSession: Bool = false) {
        self.filesystem = filesystem
        self.jailbreakProfile = jailbreakProfile
        self.isRootSession = isRootSession
    }

    mutating func run(_ command: String) -> String {
        var state = SKYOSState.fresh()
        state.filesystem = filesystem
        state.jailbreakProfile = jailbreakProfile
        state.fakerootEnabled = jailbreakProfile != .disabled
        let result = SKYOSShell.run(command, state: &state, isRootSession: &isRootSession)
        filesystem = state.filesystem
        return result.output
    }
}

struct SKYOSShellResult {
    var output: String
    var requestedRespring = false
    var requestedReboot = false
}

enum SKYOSShell {
    static func run(_ rawCommand: String, state: inout SKYOSState, isRootSession: inout Bool) -> SKYOSShellResult {
        loadStartupFiles(state: &state)
        let command = expandAlias(rawCommand.trimmingCharacters(in: .whitespacesAndNewlines), state: state)
        guard command.isEmpty == false else { return SKYOSShellResult(output: "") }
        if let pendingUser = state.terminalPendingPasswordUser {
            if command == state.userPasswords[pendingUser] {
                state.terminalPendingPasswordUser = nil
                state.terminalEnvironment["USER"] = pendingUser
                isRootSession = pendingUser == "root"
                return SKYOSShellResult(output: "")
            }
            state.terminalPendingPasswordUser = nil
            return SKYOSShellResult(output: "su: Sorry")
        }
        if command == "exit" { return SKYOSShellResult(output: "logout") }
        if command == "clear" { return SKYOSShellResult(output: "__CLEAR__") }

        if let redirected = handleRedirect(command, state: &state, isRootSession: &isRootSession) {
            return redirected
        }
        if command.contains("|") {
            return runPipeline(command, state: &state, isRootSession: &isRootSession)
        }

        return runSimple(command, input: nil, state: &state, isRootSession: &isRootSession)
    }

    static func completions(prefix: String, state: SKYOSState) -> [String] {
        let commands = builtinCommands + Array(state.terminalAliases.keys)
        let pathMatches = state.filesystem.nodes.keys
            .map { $0.split(separator: "/").last.map(String.init) ?? "/" }
        return Array(Set((commands + pathMatches).filter { $0.hasPrefix(prefix) })).sorted()
    }

    private static let builtinCommands = [
        "pwd", "ls", "cd", "cat", "echo", "printf", "whoami", "id", "hostname", "uname",
        "touch", "mkdir", "rmdir", "rm", "cp", "mv", "ln", "readlink", "stat", "chmod", "chown",
        "find", "grep", "sed", "awk", "head", "tail", "wc", "sort", "uniq", "basename", "dirname",
        "du", "df", "env", "export", "alias", "unalias", "history", "true", "false", "yes", "sleep",
        "ps", "service", "passwd", "ssh", "sshd", "scp", "sftp", "ssh-keygen",
        "ping", "curl", "wget", "nslookup", "dig", "host", "traceroute", "ifconfig", "ip",
        "route", "netstat", "ss", "nc", "whois", "arp", "help", "date", "clear", "exit"
    ]

    private static let networkCommands = Set([
        "ssh", "sshd", "scp", "sftp", "ssh-keygen",
        "ping", "curl", "wget", "nslookup", "dig", "host", "traceroute", "ifconfig", "ip",
        "route", "netstat", "ss", "nc", "whois", "arp"
    ])

    private static func runSimple(_ command: String, input: String?, state: inout SKYOSState, isRootSession: inout Bool) -> SKYOSShellResult {
        let parts = tokenize(command)
        guard let verb = parts.first else { return SKYOSShellResult(output: "") }
        let args = Array(parts.dropFirst())

        switch verb {
        case "help":
            return out("""
            Builtins: \(builtinCommands.joined(separator: ", "))
            Recursive rm requires: rm -r --confirm PATH
            Network tools are SKYOS-contained diagnostics. They do not scan, bind, or expose host iOS.
            """)
        case "date":
            return out(Date().formatted(date: .abbreviated, time: .standard))
        case "pwd":
            return out(state.terminalWorkingDirectory)
        case "cd":
            let target = resolve(args.first ?? state.terminalEnvironment["HOME"] ?? "/var/mobile", state: state)
            guard state.filesystem.nodes[target]?.isDirectory == true else { return out("cd: no such directory: \(target)") }
            state.terminalWorkingDirectory = target
            return out("")
        case "ls":
            let target = resolve(args.first(where: { !$0.hasPrefix("-") }) ?? state.terminalWorkingDirectory, state: state)
            do {
                let showAll = args.contains("-a") || args.contains("-la") || args.contains("-al")
                let long = args.contains("-l") || args.contains("-la") || args.contains("-al")
                let nodes = try state.filesystem.list(target).filter { showAll || $0.path.split(separator: "/").last?.hasPrefix(".") == false }
                return out(nodes.map { node in
                    let name = node.path.split(separator: "/").last.map(String.init) ?? node.path
                    if long {
                        return "\(node.isDirectory ? "drwxr-xr-x" : "-rw-r--r--") \(isRootSession ? "root" : "mobile") \(name)\(node.isDirectory ? "/" : "")"
                    }
                    return "\(name)\(node.isDirectory ? "/" : "")"
                }.joined(separator: "\n"))
            } catch { return out("ls: \(target): No such file or directory") }
        case "cat":
            return out(readFiles(args, state: state, fallback: input))
        case "echo":
            return out(args.joined(separator: " "))
        case "printf":
            return out(args.joined(separator: " ").replacingOccurrences(of: "\\n", with: "\n"))
        case "touch":
            guard let path = args.first else { return out("touch: missing file operand") }
            state.filesystem.touch(resolve(path, state: state))
            return out("")
        case "mkdir":
            guard let path = args.last else { return out("mkdir: missing operand") }
            state.filesystem.createDirectory(resolve(path, state: state))
            return out("")
        case "rmdir":
            guard let path = args.last else { return out("rmdir: missing operand") }
            let resolved = resolve(path, state: state)
            let children = (try? state.filesystem.list(resolved)) ?? []
            guard children.isEmpty else { return out("rmdir: \(path): Directory not empty") }
            do { try state.filesystem.remove(resolved); return out("") } catch { return out("rmdir: \(path): No such directory") }
        case "rm":
            guard let path = args.last else { return out("rm: missing operand") }
            let recursive = args.contains("-r") || args.contains("-rf") || args.contains("-fr") || args.contains("--recursive")
            if recursive && args.contains("--confirm") == false {
                return out("rm: recursive delete requires --confirm")
            }
            do { try state.filesystem.remove(resolve(path, state: state)); return out("") } catch { return out("rm: \(path): No such file or directory") }
        case "cp":
            guard args.count >= 2 else { return out("cp: usage cp SOURCE DEST") }
            do { try state.filesystem.copy(resolve(args[0], state: state), to: resolve(args[1], state: state)); return out("") } catch { return out("cp: failed") }
        case "mv":
            guard args.count >= 2 else { return out("mv: usage mv SOURCE DEST") }
            do { try state.filesystem.move(resolve(args[0], state: state), to: resolve(args[1], state: state)); return out("") } catch { return out("mv: failed") }
        case "ln":
            guard args.count >= 2 else { return out("ln: usage ln SOURCE TARGET") }
            let source = resolve(args[0], state: state)
            state.filesystem.writeFile(resolve(args[1], state: state), contents: "SKYOS symlink -> \(source)")
            return out("")
        case "readlink":
            guard let path = args.first else { return out("readlink: missing operand") }
            return out(((try? state.filesystem.readFile(resolve(path, state: state))) ?? "").replacingOccurrences(of: "SKYOS symlink -> ", with: ""))
        case "stat":
            guard let path = args.first else { return out("stat: missing operand") }
            let resolved = resolve(path, state: state)
            guard let node = state.filesystem.nodes[resolved] else { return out("stat: \(path): No such file or directory") }
            return out("""
              File: \(node.path)
              Size: \(node.contents?.count ?? 0)
              Type: \(node.isDirectory ? "directory" : "regular file")
              Modify: \(node.modifiedAt.formatted(date: .abbreviated, time: .standard))
            """)
        case "chmod":
            guard args.count >= 2 else { return out("chmod: usage chmod MODE PATH") }
            do { try state.filesystem.chmod(resolve(args[1], state: state), mode: args[0]); return out("") } catch { return out("chmod: path not found") }
        case "chown":
            guard args.count >= 2 else { return out("chown: usage chown OWNER PATH") }
            do { try state.filesystem.chown(resolve(args[1], state: state), owner: args[0]); return out("") } catch { return out("chown: path not found") }
        case "find":
            let root = resolve(args.first(where: { !$0.hasPrefix("-") }) ?? state.terminalWorkingDirectory, state: state)
            return out(state.filesystem.nodes.keys.filter { $0 == root || $0.hasPrefix(root == "/" ? "/" : root + "/") }.sorted().joined(separator: "\n"))
        case "grep":
            guard let pattern = args.first else { return out("grep: usage grep PATTERN [PATH]") }
            let text = args.count >= 2 ? readFiles([args[1]], state: state, fallback: nil) : (input ?? "")
            return out(text.split(separator: "\n").filter { $0.localizedCaseInsensitiveContains(pattern) }.joined(separator: "\n"))
        case "sed":
            return out(runSed(args: args, input: input, state: state))
        case "awk":
            return out(input ?? (args.last.map { readFiles([$0], state: state, fallback: nil) } ?? ""))
        case "head":
            return out(lines(args: args, input: input, state: state).prefix(countOption(args, defaultCount: 10)).joined(separator: "\n"))
        case "tail":
            let all = lines(args: args, input: input, state: state)
            return out(all.suffix(countOption(args, defaultCount: 10)).joined(separator: "\n"))
        case "wc":
            let text = args.last.map { readFiles([$0], state: state, fallback: input) } ?? (input ?? "")
            return out("\(text.split(separator: "\n").count) \(text.split(whereSeparator: { $0.isWhitespace }).count) \(text.count)")
        case "sort":
            return out(lines(args: args, input: input, state: state).sorted().joined(separator: "\n"))
        case "uniq":
            var previous: String?
            let unique = lines(args: args, input: input, state: state).filter { line in
                defer { previous = line }
                return line != previous
            }
            return out(unique.joined(separator: "\n"))
        case "basename":
            guard let path = args.first else { return out("basename: missing operand") }
            return out(path.split(separator: "/").last.map(String.init) ?? path)
        case "dirname":
            guard let path = args.first else { return out("dirname: missing operand") }
            let parts = path.split(separator: "/").dropLast()
            return out(parts.isEmpty ? "." : "/" + parts.joined(separator: "/"))
        case "du":
            let root = resolve(args.first ?? state.terminalWorkingDirectory, state: state)
            let bytes = state.filesystem.nodes.values
                .filter { $0.path == root || $0.path.hasPrefix(root == "/" ? "/" : root + "/") }
                .map { $0.contents?.count ?? 0 }
                .reduce(0, +)
            return out("\(max(1, bytes / 1024))K\t\(root)")
        case "df":
            return out("Filesystem 512-blocks Used Available Mounted on\nskyosfs 1048576 \(state.filesystem.nodes.count * 8) 1040000 /")
        case "ps":
            return out(state.services.enumerated().map { "\($0.offset + 100) \($0.element.status.rawValue.lowercased()) \($0.element.id)" }.joined(separator: "\n"))
        case "whoami":
            return out(isRootSession ? "root" : "mobile")
        case "id":
            return out(isRootSession ? "uid=0(root) gid=0(wheel) groups=0(wheel) scope=skyos" : "uid=501(mobile) gid=501(mobile) groups=501(mobile) scope=skyos")
        case "hostname":
            return out("skyos")
        case "uname":
            return out(args.contains("-a") ? "SKYOS skyos 26.0 SKYOS-Sandbox arm64 contained" : "SKYOS")
        case "env":
            return out(state.terminalEnvironment.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n"))
        case "export":
            for assignment in args { setEnvironment(assignment, state: &state) }
            return out("")
        case "alias":
            return alias(args: args, state: &state)
        case "unalias":
            for name in args { state.terminalAliases.removeValue(forKey: name) }
            return out("")
        case "history":
            return out(state.terminalHistory.enumerated().map { "\($0.offset + 1)  \($0.element)" }.joined(separator: "\n"))
        case "true":
            return out("")
        case "false":
            return out("")
        case "yes":
            return out(Array(repeating: args.first ?? "y", count: 16).joined(separator: "\n"))
        case "sleep":
            return out("")
        case "service":
            return service(args: args, state: &state)
        case "passwd":
            return passwd(args: args, state: &state, isRootSession: isRootSession)
        case let command where networkCommands.contains(command):
            return network(command: command, args: args, state: &state)
        default:
            return out("\(verb): command not found")
        }
    }

    private static func apt(args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard let subcommand = args.first else {
            return out("apt 2.x (SKYOS)\nUsage: apt update | apt install PACKAGE | apt remove PACKAGE")
        }
        switch subcommand {
        case "update":
            return out(SileoPackageBackend.refresh(manager: "apt", state: &state))
        case "install":
            guard let query = args.dropFirst().first else { return out("apt install: missing package") }
            guard let package = findPackage(query, state: state) else { return out("E: Unable to locate package \(query)") }
            let result = SileoPackageBackend.installWithPipeline(package, manager: "apt", state: &state)
            return SKYOSShellResult(output: result.log)
        case "remove":
            guard let query = args.dropFirst().first else { return out("apt remove: missing package") }
            return out(SileoPackageBackend.remove(packageID: query, state: &state))
        default:
            return out("apt: unsupported command \(subcommand)")
        }
    }

    private static func dpkg(args: [String], state: SKYOSState) -> SKYOSShellResult {
        if args.first == "-l" || args.first == "--list" {
            return out(state.installedPackages.map { "ii  \($0.id) \($0.version) \($0.name)" }.joined(separator: "\n"))
        }
        if args.first == "--audit" {
            return out("dpkg audit: package database consistent. Database: /var/lib/dpkg/status")
        }
        return out((try? state.filesystem.readFile("/var/lib/dpkg/status")) ?? "dpkg status database is empty.")
    }

    private static func network(command: String, args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        let target = args.first(where: { !$0.hasPrefix("-") }) ?? "localhost"
        switch command {
        case "ifconfig":
            return out("""
            lo0: flags=8049<UP,LOOPBACK,RUNNING,MULTICAST> mtu 16384
                inet 127.0.0.1 netmask 0xff000000
            sky0: flags=8863<UP,BROADCAST,RUNNING,SIMPLEX,MULTICAST> mtu 1500
                inet 10.0.2.15 netmask 0xffffff00
                scope SKYOS virtual network
            """)
        case "ip":
            return ip(args: args)
        case "route":
            return out("default via 10.0.2.1 dev sky0\n127.0.0.0/8 dev lo0\n10.0.2.0/24 dev sky0")
        case "netstat", "ss":
            return out("""
            Proto Local Address          Foreign Address        State
            tcp   127.0.0.1:\(state.openSSHConfiguration.port)  0.0.0.0:*          \(state.openSSHConfiguration.status == .running ? "LISTEN" : state.openSSHConfiguration.status.rawValue.uppercased())
            udp   127.0.0.1:5353        0.0.0.0:*              SKYOS
            """)
        case "ping":
            return out("""
            PING \(target) (SKYOS virtual): 56 data bytes
            64 bytes from \(target): icmp_seq=0 ttl=64 time=0.4 ms
            64 bytes from \(target): icmp_seq=1 ttl=64 time=0.5 ms
            --- \(target) ping statistics ---
            2 packets transmitted, 2 packets received, 0.0% packet loss
            """)
        case "curl", "wget":
            return httpTool(command: command, args: args, state: &state)
        case "nslookup", "dig", "host":
            return out("""
            \(target) has address 93.184.216.34
            ;; SKYOS virtual resolver; no host DNS database exposed
            """)
        case "traceroute":
            return out("""
            traceroute to \(target), 3 hops max
             1  skyos-gateway (10.0.2.1)  0.4 ms
             2  skyos-network-policy (10.0.2.2)  0.6 ms
             3  \(target) (93.184.216.34)  1.1 ms
            """)
        case "nc":
            let port = args.dropFirst().first ?? "\(state.openSSHConfiguration.port)"
            return out("Connection to \(target) \(port) port [tcp/*] succeeded inside SKYOS virtual network.")
        case "ssh":
            return out("""
            SKYOS SSH client wrapper
            Target: \(target)
            External listener status: \(state.openSSHConfiguration.status.rawValue)
            Use in-app SSH Console for a local SKYOS shell. Scope: SKYOS filesystem only.
            """)
        case "scp", "sftp":
            return out("\(command): external file transfer is unavailable in this environment. Use Files or SSH Console; SKYOS filesystem only.")
        case "ssh-keygen":
            return sshKeygen(args: args, state: &state)
        case "sshd":
            return service(args: ["ssh", args.first ?? "status"], state: &state)
        case "whois":
            return out("Domain Name: \(target.uppercased())\nRegistrar: SKYOS virtual whois\nStatus: informational-only")
        case "arp":
            return out("? (10.0.2.1) at 02:00:00:00:00:01 on sky0 ifscope [ethernet]")
        default:
            return out("\(command): network tool unavailable")
        }
    }

    private static func ip(args: [String]) -> SKYOSShellResult {
        switch args.first {
        case "addr", "a":
            return out("1: lo0: <LOOPBACK,UP> inet 127.0.0.1/8\n2: sky0: <BROADCAST,UP> inet 10.0.2.15/24")
        case "route", "r":
            return out("default via 10.0.2.1 dev sky0\n10.0.2.0/24 dev sky0")
        default:
            return out("Usage: ip addr | ip route")
        }
    }

    private static func httpTool(command: String, args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard let url = args.last, url.contains("://") else {
            return out("\(command): usage \(command) URL")
        }
        let body = """
        SKYOS virtual HTTP response
        URL: \(url)
        Network access is mediated by iOS and this command does not expose host files.
        """
        if let outputIndex = args.firstIndex(where: { $0 == "-o" || $0 == "-O" }),
           args.indices.contains(outputIndex + 1) {
            state.filesystem.writeFile(resolve(args[outputIndex + 1], state: state), contents: body)
            return out("")
        }
        return out(body)
    }

    private static func sshKeygen(args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        let outputPath: String
        if let index = args.firstIndex(of: "-f"), args.indices.contains(index + 1) {
            outputPath = resolve(args[index + 1], state: state)
        } else {
            outputPath = "/var/mobile/.ssh/id_ed25519"
        }
        state.filesystem.createDirectory("/var/mobile/.ssh")
        state.filesystem.writeFile(outputPath, contents: "SKYOS PRIVATE KEY PLACEHOLDER\nScope: SKYOS filesystem only\n")
        state.filesystem.writeFile("\(outputPath).pub", contents: "ssh-ed25519 SKYOSVIRTUALKEY mobile@skyos\n")
        return out("Generated SKYOS virtual key pair: \(outputPath)")
    }

    private static func service(args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard args.count >= 2 else {
            return out("Usage: service ssh status|start|stop|restart|config")
        }
        let serviceName = args[0]
        let action = args[1]
        guard ["ssh", "sshd", "openssh"].contains(serviceName) else {
            return out("service: unknown service \(serviceName)")
        }
        guard let index = state.services.firstIndex(where: { $0.id.contains("openssh") }) else {
            return out("ssh: unrecognized service. Install openssh-server first.")
        }
        switch action {
        case "status":
            let service = state.services[index]
            return out("""
            OpenSSH Server: \(service.status.rawValue)
            Host: SKYOS
            Bind: \(state.openSSHConfiguration.bindAddress):\(state.openSSHConfiguration.port)
            Port: \(state.openSSHConfiguration.port)
            Config: /etc/ssh/sshd_config
            Keys: /etc/ssh/keys/
            Log: /var/log/skyos/sshd.log
            Scope: SKYOS filesystem only
            External listener: \(state.openSSHConfiguration.statusReason)
            """)
        case "start":
            let port = state.openSSHConfiguration.port
            guard (1...65535).contains(port) else {
                state.services[index].status = .failed
                state.openSSHConfiguration.status = .failed
                state.openSSHConfiguration.statusReason = "Port must be between 1 and 65535."
                appendSSHDLog("Start refused: \(state.openSSHConfiguration.statusReason)", state: &state)
                return out(state.openSSHConfiguration.statusReason)
            }
            if state.openSSHConfiguration.isEnabled, [.running, .unsupported].contains(state.openSSHConfiguration.status) {
                appendSSHDLog("Duplicate start ignored for \(state.openSSHConfiguration.bindAddress):\(port).", state: &state)
                return out(state.openSSHConfiguration.statusReason)
            }
            guard let password = state.userPasswords["mobile"], password.isEmpty == false, password != "alpine" else {
                state.services[index].status = .failed
                state.openSSHConfiguration.status = .failed
                state.openSSHConfiguration.statusReason = "Set a non-default mobile password before enabling OpenSSH."
                appendSSHDLog("Enable refused: \(state.openSSHConfiguration.statusReason)", state: &state)
                return out(state.openSSHConfiguration.statusReason)
            }
            state.services[index].status = .unsupported
            state.openSSHConfiguration.isEnabled = true
            state.openSSHConfiguration.status = .unsupported
            state.openSSHConfiguration.statusReason = "External SSH listener unavailable in this environment. Use in-app SSH Console."
            state.services[index].logs.append("OpenSSH requested by Terminal; external listener unsupported.")
            appendSSHDLog("OpenSSH requested by Terminal. Scope: SKYOS filesystem only. \(state.openSSHConfiguration.statusReason)", state: &state)
            return out(state.openSSHConfiguration.statusReason)
        case "stop":
            state.services[index].status = .stopped
            state.openSSHConfiguration.isEnabled = false
            state.openSSHConfiguration.status = .stopped
            state.openSSHConfiguration.statusReason = "Disabled."
            state.services[index].logs.append("Stopped by Terminal service command.")
            appendSSHDLog("Stopped by Terminal service command.", state: &state)
            return out("OpenSSH Server stopped.")
        case "restart":
            state.services[index].status = .stopped
            state.openSSHConfiguration.isEnabled = false
            appendSSHDLog("Restart requested by Terminal service command.", state: &state)
            return service(args: [serviceName, "start"], state: &state)
        case "config":
            return out("""
            Status: \(state.openSSHConfiguration.status.rawValue)
            Bind: \(state.openSSHConfiguration.bindAddress):\(state.openSSHConfiguration.port)
            Config: /etc/ssh/sshd_config
            Keys: /etc/ssh/keys/
            Log: /var/log/skyos/sshd.log
            Root login: disabled
            Filesystem scope: SKYOS virtual filesystem only
            """)
        default:
            return out("Usage: service ssh status|start|stop|restart|config")
        }
    }

    private static func appendSSHDLog(_ line: String, state: inout SKYOSState) {
        state.filesystem.createDirectory("/var/log")
        state.filesystem.createDirectory("/var/log/skyos")
        let existing = (try? state.filesystem.readFile("/var/log/skyos/sshd.log")) ?? ""
        state.filesystem.writeFile("/var/log/skyos/sshd.log", contents: existing + line + "\n")
    }

    private static func passwd(args: [String], state: inout SKYOSState, isRootSession: Bool) -> SKYOSShellResult {
        let currentUser = state.terminalEnvironment["USER"] ?? "mobile"
        let user: String
        let password: String?
        if args.count >= 2 {
            user = args[0]
            password = args[1]
        } else if args.count == 1 {
            user = currentUser
            password = args[0]
        } else {
            return out("passwd: usage passwd [user] NEW_PASSWORD")
        }
        guard state.userPasswords[user] != nil else { return out("passwd: unknown user \(user)") }
        guard user == currentUser || isRootSession else { return out("passwd: permission denied") }
        guard let password, password.isEmpty == false else { return out("passwd: empty password rejected") }
        state.userPasswords[user] = password
        return out("passwd: password updated for \(user)")
    }

    private static func findPackage(_ query: String, state: SKYOSState) -> SimulatedRepoPackage? {
        let packages = state.repos.flatMap(\.packages)
        return packages.first { $0.id == query }
            ?? packages.first { $0.name.caseInsensitiveCompare(query) == .orderedSame }
            ?? packages.first { $0.id.hasSuffix(".\(query)") }
            ?? packages.first { $0.name.localizedCaseInsensitiveContains(query) || $0.id.localizedCaseInsensitiveContains(query) }
    }

    private static func runPipeline(_ command: String, state: inout SKYOSState, isRootSession: inout Bool) -> SKYOSShellResult {
        let commands = command.split(separator: "|").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        var input: String?
        var result = SKYOSShellResult(output: "")
        for command in commands {
            result = runSimple(command, input: input, state: &state, isRootSession: &isRootSession)
            input = result.output
        }
        return result
    }

    private static func handleRedirect(_ command: String, state: inout SKYOSState, isRootSession: inout Bool) -> SKYOSShellResult? {
        let append = command.contains(">>")
        let separator = append ? ">>" : ">"
        guard command.contains(separator) else { return nil }
        let pieces = command.components(separatedBy: separator)
        guard pieces.count >= 2 else { return out("redirect: missing target") }
        let result = runSimple(pieces[0].trimmingCharacters(in: .whitespacesAndNewlines), input: nil, state: &state, isRootSession: &isRootSession)
        let target = resolve(pieces[1].trimmingCharacters(in: .whitespacesAndNewlines), state: state)
        let existing = append ? ((try? state.filesystem.readFile(target)) ?? "") : ""
        state.filesystem.writeFile(target, contents: existing + result.output + (result.output.isEmpty ? "" : "\n"))
        return out("")
    }

    private static func readFiles(_ args: [String], state: SKYOSState, fallback: String?) -> String {
        guard args.isEmpty == false else { return fallback ?? "" }
        return args.map { path in
            (try? state.filesystem.readFile(resolve(path, state: state))) ?? "cat: \(path): No such file"
        }.joined(separator: "\n")
    }

    private static func lines(args: [String], input: String?, state: SKYOSState) -> [String] {
        let paths = args.enumerated().compactMap { index, arg -> String? in
            if arg == "-n" { return nil }
            if index > 0, args[index - 1] == "-n" { return nil }
            if arg.hasPrefix("-n") { return nil }
            if arg.hasPrefix("-") { return nil }
            return arg
        }
        let text = paths.last.map { readFiles([$0], state: state, fallback: input) } ?? (input ?? "")
        return text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private static func countOption(_ args: [String], defaultCount: Int) -> Int {
        if let index = args.firstIndex(of: "-n"),
           args.indices.contains(index + 1),
           let value = Int(args[index + 1]) {
            return max(value, 0)
        }
        if let compact = args.first(where: { $0.hasPrefix("-n") && $0.count > 2 }),
           let value = Int(compact.dropFirst(2)) {
            return max(value, 0)
        }
        return defaultCount
    }

    private static func archive(verb: String, args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard let target = args.last else { return out("\(verb): missing operand") }
        let path = resolve(target, state: state)
        let archive = verb == "tar" ? "\(path).tar" : "\(path).zip"
        state.filesystem.writeFile(archive, contents: "SKYOS archive manifest for \(path)")
        return out("created \(archive)")
    }

    private static func edit(args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard let path = args.first else { return out("nano: usage nano PATH [text...]") }
        let contents = args.dropFirst().joined(separator: " ")
        state.filesystem.writeFile(resolve(path, state: state), contents: contents)
        return out("wrote \(path)")
    }

    private static func runSed(args: [String], input: String?, state: SKYOSState) -> String {
        let text = args.count >= 2 ? readFiles([args[1]], state: state, fallback: nil) : (input ?? "")
        guard let expression = args.first, expression.hasPrefix("s/") else { return text }
        let parts = expression.dropFirst(2).split(separator: "/", maxSplits: 2).map(String.init)
        guard parts.count >= 2 else { return text }
        return text.replacingOccurrences(of: parts[0], with: parts[1])
    }

    private static func alias(args: [String], state: inout SKYOSState) -> SKYOSShellResult {
        guard let assignment = args.first else {
            return out(state.terminalAliases.sorted { $0.key < $1.key }.map { "alias \($0.key)='\($0.value)'" }.joined(separator: "\n"))
        }
        let pieces = assignment.components(separatedBy: "=")
        guard pieces.count >= 2 else { return out("alias: usage alias name=command") }
        state.terminalAliases[pieces[0]] = pieces.dropFirst().joined(separator: "=").trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
        return out("")
    }

    private static func setEnvironment(_ assignment: String, state: inout SKYOSState) {
        let pieces = assignment.components(separatedBy: "=")
        guard pieces.count >= 2 else { return }
        state.terminalEnvironment[pieces[0]] = pieces.dropFirst().joined(separator: "=")
    }

    private static func loadStartupFiles(state: inout SKYOSState) {
        for path in ["/var/mobile/.skyosrc", "/var/mobile/.profile"] {
            guard let contents = try? state.filesystem.readFile(path) else { continue }
            for line in contents.split(separator: "\n").map(String.init) where line.hasPrefix("export ") {
                setEnvironment(String(line.dropFirst(7)), state: &state)
            }
        }
    }

    private static func expandAlias(_ command: String, state: SKYOSState) -> String {
        let parts = tokenize(command)
        guard let first = parts.first, let replacement = state.terminalAliases[first] else { return command }
        return ([replacement] + parts.dropFirst()).joined(separator: " ")
    }

    private static func resolve(_ path: String, state: SKYOSState) -> String {
        var expanded = path
        if expanded == "~" || expanded.hasPrefix("~/") {
            expanded = (state.terminalEnvironment["HOME"] ?? "/var/mobile") + expanded.dropFirst()
        }
        if expanded.hasPrefix("/") {
            return state.filesystem.normalize(expanded)
        }
        return state.filesystem.normalize(state.terminalWorkingDirectory + "/" + expanded)
    }

    private static func tokenize(_ command: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quote: Character?
        for character in command {
            if character == "\"" || character == "'" {
                if quote == character { quote = nil } else if quote == nil { quote = character } else { current.append(character) }
            } else if character == " ", quote == nil {
                if current.isEmpty == false { tokens.append(current); current = "" }
            } else {
                current.append(character)
            }
        }
        if current.isEmpty == false { tokens.append(current) }
        return tokens
    }

    private static func out(_ output: String) -> SKYOSShellResult {
        SKYOSShellResult(output: output)
    }
}
