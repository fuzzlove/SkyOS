import SwiftUI
import UIKit

struct WorkspaceManagerAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var newName = "Lab Workspace"
    @State private var snapshotNotes = ""

    var body: some View {
        List {
            Section("Current Workspace") {
                Text(runtime.state.currentWorkspaceName)
                    .font(.title3.weight(.semibold))
                Text("/var/mobile/Library/SKYOS/Workspaces/\(runtime.state.currentWorkspaceName)/")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                TextField("Snapshot notes", text: $snapshotNotes)
                Button("Snapshot Current Workspace") {
                    _ = runtime.snapshotCurrentWorkspace(notes: snapshotNotes)
                    snapshotNotes = ""
                }
                .buttonStyle(.borderedProminent)
                Button("Export Workspace") {
                    _ = runtime.exportWorkspace(runtime.state.currentWorkspaceName)
                }
            }

            Section("Create") {
                TextField("Workspace name", text: $newName)
                Button("Create Workspace") {
                    runtime.createWorkspace(named: newName)
                }
            }

            Section("Workspaces") {
                ForEach(runtime.state.workspaces) { workspace in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(workspace.name)
                                    .font(.headline)
                                Text("\(workspace.snapshots.count) snapshots")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if workspace.name == runtime.state.currentWorkspaceName {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                        HStack {
                            Button("Switch") { runtime.switchWorkspace(named: workspace.name) }
                            Button("Duplicate") { runtime.duplicateWorkspace(workspace.id) }
                            Button("Delete") { runtime.deleteWorkspace(workspace.id) }
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.bordered)
                        if workspace.snapshots.isEmpty == false {
                            ForEach(workspace.snapshots.prefix(3)) { snapshot in
                                VStack(alignment: .leading) {
                                    Text(snapshot.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    Text("Added \(snapshot.diffSummary.filesAdded), removed \(snapshot.diffSummary.filesRemoved), notes \(snapshot.diffSummary.notesChanged), connections \(snapshot.diffSummary.connectionsChanged), services \(snapshot.diffSummary.servicesChanged)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Button("Restore Snapshot") {
                                        runtime.restoreWorkspaceSnapshot(snapshot.id)
                                    }
                                    .buttonStyle(.bordered)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Workspaces")
    }
}

struct ResearchNotebookAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var caseTitle = "Investigation"
    @State private var noteTitle = "Observation"
    @State private var noteBody = ""
    @State private var selectedCaseID: UUID?

    var body: some View {
        List {
            Section("Case") {
                Text("Workspace: \(runtime.state.currentWorkspaceName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Case title", text: $caseTitle)
                Button("Create Case") {
                    let created = runtime.createResearchCase(title: caseTitle)
                    selectedCaseID = created.id
                }
                .buttonStyle(.borderedProminent)
            }

            Section("Add Timeline Entry") {
                Picker("Case", selection: Binding(
                    get: { selectedCaseID ?? runtime.activeWorkspaceCases.first?.id },
                    set: { selectedCaseID = $0 }
                )) {
                    ForEach(runtime.activeWorkspaceCases) { researchCase in
                        Text(researchCase.title).tag(Optional(researchCase.id))
                    }
                }
                TextField("Title", text: $noteTitle)
                TextEditor(text: $noteBody)
                    .frame(minHeight: 120)
                Button("Add Note") {
                    guard let id = selectedCaseID ?? runtime.activeWorkspaceCases.first?.id else { return }
                    _ = runtime.addTimelineEntry(caseID: id, type: .note, title: noteTitle, body: noteBody, tags: ["note"])
                    noteBody = ""
                }
                Button("Save Last Terminal Output") {
                    guard let id = selectedCaseID ?? runtime.activeWorkspaceCases.first?.id else { return }
                    runtime.saveTerminalOutputToNotebook(caseID: id, command: runtime.state.terminalHistory.last ?? "history", output: runtime.state.terminalHistory.suffix(8).joined(separator: "\n"))
                }
            }

            Section("Timeline") {
                ForEach(runtime.activeWorkspaceCases) { researchCase in
                    DisclosureGroup("\(researchCase.title) (\(researchCase.timeline.count))") {
                        Button("Export Case Bundle") {
                            _ = runtime.exportCaseBundle(caseID: researchCase.id)
                        }
                        ForEach(researchCase.timeline) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.title).font(.headline)
                                Text("\(entry.type.rawValue) - \(entry.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(entry.body)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Research")
        .onAppear {
            selectedCaseID = selectedCaseID ?? runtime.activeWorkspaceCases.first?.id
        }
    }
}

struct EvidenceLockerAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var fileName = "evidence.txt"
    @State private var contents = "Imported evidence contents"
    @State private var comments = ""

    var body: some View {
        List {
            Section("Attach Evidence") {
                Text("Evidence is stored under the active workspace and hashed with SHA256.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("File name", text: $fileName)
                TextField("Comments", text: $comments)
                TextEditor(text: $contents)
                    .frame(minHeight: 120)
                Button("Attach to Evidence Locker") {
                    _ = runtime.attachEvidence(caseID: runtime.activeWorkspaceCases.first?.id, fileName: fileName, contents: contents, comments: comments, tags: ["evidence"])
                }
                .buttonStyle(.borderedProminent)
            }

            Section("Evidence Index") {
                ForEach(runtime.activeWorkspaceEvidence) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.fileName).font(.headline)
                        Text(record.storagePath)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        Text("SHA256 \(record.sha256)")
                            .font(.caption.monospaced())
                        if record.comments.isEmpty == false {
                            Text(record.comments).font(.caption)
                        }
                    }
                }
            }
        }
        .navigationTitle("Evidence")
    }
}

struct ConnectionHubAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @Environment(\.openURL) private var openURL
    @State private var kind: SKYOSConnectionKind = .ssh
    @State private var name = "Lab SSH"
    @State private var host = "127.0.0.1"
    @State private var port = "22"
    @State private var username = "mobile"
    @State private var url = "https://example.com"
    @State private var tags = "lab"
    @State private var notes = ""
    @State private var status = "Passwords are prompted at connection time and are not saved."

    var body: some View {
        List {
            Section("New Connection") {
                Picker("Type", selection: $kind) {
                    ForEach(SKYOSConnectionKind.allCases, id: \.self) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                TextField("Name", text: $name)
                if kind == .web {
                    TextField("URL", text: $url)
                        .textInputAutocapitalization(.never)
                } else {
                    TextField("Host", text: $host)
                        .textInputAutocapitalization(.never)
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    TextField("Username", text: $username)
                        .textInputAutocapitalization(.never)
                }
                TextField("Tags, comma separated", text: $tags)
                TextField("Notes", text: $notes)
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Add Connection") {
                    let profile = SKYOSConnectionProfile(
                        kind: kind,
                        name: name,
                        host: kind == .web ? url : host,
                        port: defaultedPort(for: kind),
                        username: kind == .web ? "" : username,
                        authType: .password,
                        workspaceName: runtime.state.currentWorkspaceName,
                        url: kind == .web ? url : nil,
                        tags: tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) },
                        notes: notes,
                        lastConnectedAt: nil
                    )
                    _ = runtime.addConnectionProfile(profile)
                }
                .buttonStyle(.borderedProminent)
            }

            Section("Profiles") {
                ForEach(runtime.activeWorkspaceConnections) { profile in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(profile.name).font(.headline)
                        Text("\(profile.kind.rawValue) - \(profile.kind == .web ? (profile.url ?? profile.host) : "\(profile.username)@\(profile.host):\(profile.port ?? 22)")")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                        if profile.tags.isEmpty == false {
                            Text(profile.tags.joined(separator: ", "))
                                .font(.caption)
                        }
                        HStack {
                            Button("Test") { status = runtime.testConnection(profile.id) }
                            Button("Open") { open(profile) }
                            Button("Save Log") {
                                if let caseID = runtime.activeWorkspaceCases.first?.id {
                                    runtime.saveConnectionLogToNotebook(connectionID: profile.id, caseID: caseID)
                                    status = "Connection log saved to notebook."
                                }
                            }
                            Button("Delete") { runtime.deleteConnectionProfile(profile.id) }
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle("Connections")
        .onChange(of: kind) { _, newKind in
            switch newKind {
            case .ssh:
                name = name.isEmpty || name == "Lab VNC" || name == "Lab RDP" ? "Lab SSH" : name
                port = "22"
            case .vnc:
                name = name.isEmpty || name == "Lab SSH" || name == "Lab RDP" ? "Lab VNC" : name
                port = "5900"
            case .rdp:
                name = name.isEmpty || name == "Lab SSH" || name == "Lab VNC" ? "Lab RDP" : name
                port = "3389"
            case .web:
                name = name.isEmpty ? "Web Link" : name
            case .serial:
                name = name.isEmpty ? "Serial Bridge" : name
            }
        }
    }

    private func defaultedPort(for kind: SKYOSConnectionKind) -> Int? {
        switch kind {
        case .ssh:
            return Int(port) ?? 22
        case .vnc:
            return Int(port) ?? 5900
        case .rdp:
            return Int(port) ?? 3389
        case .web, .serial:
            return nil
        }
    }

    private func open(_ profile: SKYOSConnectionProfile) {
        let result = runtime.openConnection(profile.id)
        guard let value = runtime.connectionURLString(for: profile), let url = URL(string: value) else {
            status = result
            return
        }
        UIApplication.shared.open(url, options: [:]) { accepted in
            status = accepted
                ? "Opened \(profile.kind.rawValue) handoff: \(value)"
                : "\(profile.kind.rawValue) client unavailable for \(value). Install a compatible client or use the SKYOS SSH Console for local SKYOS shell access."
        }
    }
}
