import Darwin
import SwiftUI

enum SKYOSNetworkIdentity {
    static func localIPv4Addresses() -> [String] {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0, let first = interfaces else { return [] }
        defer { freeifaddrs(interfaces) }

        var addresses: [String] = []
        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, !isLoopback,
                  let address = current.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                address,
                socklen_t(address.pointee.sa_len),
                &host,
                socklen_t(host.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            if result == 0 {
                let end = host.firstIndex(of: 0) ?? host.endIndex
                addresses.append(String(decoding: host[..<end].map(UInt8.init(bitPattern:)), as: UTF8.self))
            }
        }
        return Array(Set(addresses)).sorted()
    }
}

struct SKYOSServiceManagerView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var showingSSHConsole = false
    @State private var lanAddresses = SKYOSNetworkIdentity.localIPv4Addresses()
    @State private var portText = "2222"
    @State private var copied = false

    var body: some View {
        List {
            Section("SKYOS Services") {
                Text("Services run inside SKYOS Runtime and expose only the SKYOS Filesystem.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Start Runtime Services") {
                        runtime.startServices()
                    }
                    Button("Stop Runtime Services") {
                        runtime.stopServices()
                    }
                }
                .buttonStyle(.bordered)
            }

            Section("OpenSSH Server") {
                if let service = runtime.state.services.first(where: { $0.id.contains("openssh") }) {
                    let config = runtime.state.openSSHConfiguration
                    Label(config.status.rawValue, systemImage: statusIcon(config.status))
                    Text(runtime.state.openSSHConfiguration.statusReason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Port", text: $portText)
                        .keyboardType(.numberPad)
                    Toggle("Allow LAN Bind", isOn: Binding(
                        get: { runtime.state.openSSHConfiguration.allowLANBind },
                        set: { allowLAN in runtime.configureOpenSSH(port: Int(portText) ?? config.port, allowLANBind: allowLAN) }
                    ))
                    if runtime.state.openSSHConfiguration.allowLANBind {
                        Text("LAN bind can expose the SKYOS SSH service to your local network if a listener is available. It never exposes the host filesystem.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else {
                        Text("Default bind address: localhost.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Listen")
                        Spacer()
                        Text("\(runtime.state.openSSHConfiguration.bindAddress):\(runtime.state.openSSHConfiguration.port)")
                            .foregroundStyle(.secondary)
                    }
                    if Int(portText) == 22 {
                        Text("Port 22 can be selected. If iOS blocks privileged port binding, use 2222.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Text("Fingerprint: \(service.fingerprint ?? "Unavailable")")
                    Text(service.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(config.status == .unsupported ? "External SSH listener unavailable in this environment. Use SSH Console." : runtime.openSSHConnectionCommand())
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                    Button(primaryOpenSSHActionTitle(for: config.status)) {
                        performPrimaryOpenSSHAction(serviceID: service.id, status: config.status)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(config.status == .unsupported)
                    Button("Save Config") {
                        runtime.configureOpenSSH(port: Int(portText) ?? config.port, allowLANBind: runtime.state.openSSHConfiguration.allowLANBind)
                    }
                    .buttonStyle(.bordered)
                    Button(copied ? "Copied" : "Copy Connection Command") {
                        UIPasteboard.general.string = runtime.openSSHConnectionCommand()
                        copied = true
                    }
                    .buttonStyle(.bordered)
                    Button("View Logs") {
                        runtime.launch(.logViewer)
                    }
                    .buttonStyle(.bordered)
                    Button("Reset to Defaults") {
                        runtime.resetOpenSSHDefaults()
                        portText = "\(runtime.state.openSSHConfiguration.port)"
                    }
                    .buttonStyle(.bordered)
                    Button("Refresh IP") {
                        lanAddresses = SKYOSNetworkIdentity.localIPv4Addresses()
                    }
                    .buttonStyle(.bordered)
                    Button("Open SSH Console") {
                        showingSSHConsole = true
                    }
                    .buttonStyle(.bordered)
                    Text(runtime.openSSHConfigSummary())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Service Logs") {
                ForEach(runtime.state.services) { service in
                    VStack(alignment: .leading) {
                        Text(service.name)
                        ForEach(service.logs.suffix(4), id: \.self) { log in
                            Text(log)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingSSHConsole) {
            SKYOSSSHConsoleView()
                .environmentObject(runtime)
        }
        .onAppear {
            lanAddresses = SKYOSNetworkIdentity.localIPv4Addresses()
            portText = "\(runtime.state.openSSHConfiguration.port)"
        }
    }

    private func statusIcon(_ status: SKYOSServiceStatus) -> String {
        switch status {
        case .running: "checkmark.circle"
        case .stopped: "pause.circle"
        case .failed: "xmark.octagon"
        case .unsupported: "exclamationmark.triangle"
        }
    }

    private func primaryOpenSSHActionTitle(for status: SKYOSServiceStatus) -> String {
        switch status {
        case .running: "Stop"
        case .stopped: "Start"
        case .failed: "Restart"
        case .unsupported: "Unsupported"
        }
    }

    private func performPrimaryOpenSSHAction(serviceID: String, status: SKYOSServiceStatus) {
        runtime.configureOpenSSH(port: Int(portText) ?? runtime.state.openSSHConfiguration.port, allowLANBind: runtime.state.openSSHConfiguration.allowLANBind)
        switch status {
        case .running:
            runtime.stopService(id: serviceID)
        case .stopped:
            runtime.startOpenSSH()
        case .failed:
            runtime.restartOpenSSH()
        case .unsupported:
            break
        }
    }
}

struct SKYOSSSHConsoleView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @Environment(\.dismiss) private var dismiss
    @State private var username = "mobile"
    @State private var password = ""
    @State private var isAuthenticated = false
    @State private var command = "pwd"
    @State private var transcript = #"""
  ======================================
   SSSSS  K   K  Y   Y     SSSSS  SSSSS  H   H
  S       K  K    Y Y     S       S      H   H
   SSSS   KKK      Y       SSSS   SSSS   HHHHH
       S  K  K     Y           S      S  H   H
  SSSSS   K   K    Y      SSSSS  SSSSS  H   H
  ======================================

  SKY SSH Console
  Scope: SKYOS filesystem only

  """#

    var body: some View {
        NavigationStack {
            List {
                if isAuthenticated == false {
                    Section("Login") {
                        Text("Use SKYOS users only. Set the mobile password in Settings before logging in. Root is disabled by default.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("User", text: $username)
                            .textInputAutocapitalization(.never)
                        SecureField("Password", text: $password)
                        Button("Login") {
                            authenticate()
                        }
                    }
                } else {
                    Section("Session") {
                        Text("Logged in as \(username)@skyos")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("Command", text: $command)
                            .textInputAutocapitalization(.never)
                        Button("Run") {
                            runCommand()
                        }
                        Text(transcript)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("SSH Console")
            .toolbar {
                Button("Done") { dismiss() }
            }
        }
    }

    private func authenticate() {
        guard username != "root" || runtime.state.rootLoginEnabled else {
            transcript += "root login is disabled\n"
            return
        }
        guard runtime.state.userPasswords[username] == password else {
            transcript += "login failed for \(username)\n"
            return
        }
        isAuthenticated = true
        transcript += "Last login: \(Date().formatted(date: .abbreviated, time: .standard)) on skyos\n"
        transcript += "\(prompt) "
    }

    private func runCommand() {
        let issued = command
        let output = runtime.runTerminal(command: command)
        transcript += "\(issued)\n"
        if output.isEmpty == false {
            transcript += "\(output)\n"
        }
        transcript += "\(prompt) "
        command = ""
    }

    private var prompt: String {
        let marker = username == "root" ? "#" : "$"
        let home = runtime.state.terminalEnvironment["HOME"] ?? "/var/mobile"
        let cwd = runtime.state.terminalWorkingDirectory == home
            ? "~"
            : runtime.state.terminalWorkingDirectory.replacingOccurrences(of: home + "/", with: "~/")
        return "\(username)@skyos:\(cwd)\(marker)"
    }
}

struct SKYOSSnapshotManagerView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var name = "Research Checkpoint"
    @State private var status = "SKYOS Images capture packages, extensions, filesystem, services, and app state."

    var body: some View {
        List {
            Section("SKYOS Image") {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Checkpoint Name", text: $name)
                Button("Create Snapshot") {
                    do {
                        try runtime.createSaveSlot(named: name.isEmpty ? "SKYOS Image" : name)
                        status = "Snapshot created."
                    } catch {
                        status = error.localizedDescription
                    }
                }
                Button("Export Image") {
                    let url = FileManager.default.temporaryDirectory
                        .appendingPathComponent("SKYOS-Image")
                        .appendingPathExtension("skyosbundle")
                    do {
                        try runtime.exportEnvironment(to: url)
                        status = "Exported image to \(url.lastPathComponent)."
                    } catch {
                        status = error.localizedDescription
                    }
                }
            }

            Section("Rollback") {
                ForEach(runtime.state.saveSlots) { slot in
                    VStack(alignment: .leading) {
                        Text(slot.name)
                        Text(slot.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Rollback") {
                                do {
                                    try runtime.restoreSaveSlot(slot.id)
                                    status = "Rolled back to \(slot.name)."
                                } catch {
                                    status = error.localizedDescription
                                }
                            }
                            Button("Clone Environment") {
                                do {
                                    try runtime.createSaveSlot(named: "\(slot.name) Clone")
                                    status = "Cloned environment checkpoint."
                                } catch {
                                    status = error.localizedDescription
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

struct DEBAnalyzerView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var status = "Import packages from SKYOS Store to scan compatibility."

    var body: some View {
        List {
            Section("Package Inspector") {
                Text("Imported .deb archives are unpacked for metadata and compatibility analysis. Native payloads are not executed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Reports") {
                ForEach(runtime.state.debReports) { report in
                    VStack(alignment: .leading) {
                        Text(report.name ?? report.fileName)
                        Text("\(report.skyosScan.rating.rawValue): \(report.compatibility.explanation)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if report.skyosScan.detectedItems.isEmpty == false {
                            Text("Detected: \(report.skyosScan.detectedItems.joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if report.skyosScan.conversionPlan.isEmpty == false {
                            Text("Conversion: \(report.skyosScan.conversionPlan.joined(separator: " | "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if report.unsupportedNativePayloads.isEmpty == false {
                            Text("Unsupported: \(report.unsupportedNativePayloads.joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Button("Auto Convert to SKYOS Extension") {
                            status = runtime.convertDebReport(report)
                        }
                        .buttonStyle(.bordered)
                        .disabled(report.skyosScan.rating != .autoConvertible && report.skyosScan.rating != .partialConversion)
                    }
                }
            }
        }
    }
}

enum ResearchModeKind {
    case plist
    case entitlements
    case macho
    case urlSchemes
    case filesystemDiff

    var title: String {
        switch self {
        case .plist: "Plist Viewer"
        case .entitlements: "Entitlements Viewer"
        case .macho: "Mach-O Metadata Viewer"
        case .urlSchemes: "URL Scheme Inspector"
        case .filesystemDiff: "Filesystem Diff Viewer"
        }
    }
}

struct ResearchModeView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let mode: ResearchModeKind

    var body: some View {
        List {
            Section("SKYOS Research Mode") {
                Text(mode.title)
                    .font(.headline)
                Text("Use imported IPA and DEB artifacts to inspect metadata, permissions, entitlements, package contents, and filesystem changes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            switch mode {
            case .plist:
                Section("Plist Metadata") {
                    ForEach(runtime.state.ipaReports) { report in
                        Text("\(report.displayName ?? report.fileName): \(report.bundleIdentifier ?? "No bundle ID")")
                    }
                }
            case .entitlements:
                Section("Entitlements") {
                    ForEach(runtime.state.ipaReports) { report in
                        VStack(alignment: .leading) {
                            Text(report.displayName ?? report.fileName)
                            ForEach(report.entitlements, id: \.self) { Text($0).font(.caption) }
                        }
                    }
                }
            case .macho:
                Section("Mach-O Metadata") {
                    ForEach(runtime.state.ipaReports) { report in
                        VStack(alignment: .leading) {
                            Text(report.displayName ?? report.fileName)
                            ForEach(report.machOArchitectures, id: \.self) { Text($0).font(.caption) }
                        }
                    }
                }
            case .urlSchemes:
                Section("URL Schemes") {
                    ForEach(runtime.state.ipaReports) { report in
                        VStack(alignment: .leading) {
                            Text(report.displayName ?? report.fileName)
                            ForEach(report.urlSchemes, id: \.self) { Text($0).font(.caption) }
                        }
                    }
                }
            case .filesystemDiff:
                Section("Filesystem Diff") {
                    Text("Current SKYOS Filesystem contains \(runtime.state.filesystem.nodes.count) nodes.")
                    ForEach(runtime.state.filesystem.nodes.values.sorted { $0.modifiedAt > $1.modifiedAt }.prefix(40)) { node in
                        Label(node.path, systemImage: node.isDirectory ? "folder" : "doc.text")
                    }
                }
            }
        }
    }
}

struct LogViewerAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime

    var body: some View {
        List {
            Section("Files") {
                logBlock("/var/log/skyos/startup.log")
                logBlock("/var/log/skyos/ui.log")
                logBlock("/var/log/skyos/services.log")
                logBlock("/var/log/skyos/sshd.log")
                logBlock("/var/log/skyos/workspaces.log")
                logBlock("/var/log/skyos/notebook.log")
                logBlock("/var/log/skyos/evidence.log")
                logBlock("/var/log/skyos/connections.log")
            }
            Section("Event Log") {
                ForEach(runtime.state.notifications) { notification in
                    VStack(alignment: .leading) {
                        Text(notification.title)
                        Text(notification.message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Permission Logs") {
                ForEach(runtime.state.privacyReport) { entry in
                    Text("\(entry.appID.displayName): \(entry.permission.displayName) \(entry.status.rawValue)")
                }
                ForEach(runtime.state.tweakPrivacyReport) { entry in
                    Text("\(entry.tweakID): \(entry.permission.displayName) \(entry.status.rawValue)")
                }
            }
        }
    }

    private func logBlock(_ path: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(path)
                .font(.caption.weight(.semibold))
            Text((try? runtime.state.filesystem.readFile(path)) ?? "Log not initialized.")
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
    }
}
