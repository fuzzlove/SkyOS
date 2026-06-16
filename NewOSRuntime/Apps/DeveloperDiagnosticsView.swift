import SwiftUI

struct DeveloperDiagnosticsView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var snapshotStatus = "Checkpoints capture the complete SKYOS workspace."
    @State private var slotName = "Daily Driver"
    @State private var debugBundleStatus = "Debug bundles include logs, layout, and diagnostics summary."

    var body: some View {
        List {
            Section("Runtime Overview") {
                Text("SKYOS is a persistent contained iOS-style workspace for files, terminal, services, logs, phone handoff, and network-aware tools.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("SKYOS is a contained operating environment. Runtime actions affect only SKYOS and never modify host iOS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Administrator access is scoped to SKYOS only. It cannot modify host iOS, access host /System, other app containers, or bypass permission bridges.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Label("Contained", systemImage: "switch.2")
                Text("Services: \(runtime.state.services.count)")
                Text("Open windows: \(runtime.state.openWindows.count)")
                Text("Local call history: \(runtime.state.callHistory.count)")
                Text("Current workspace: \(runtime.state.currentWorkspaceName)")
                Text("Layout file: /var/mobile/Library/SKYOS/HomeScreen/layout.json")
                Text("Home pages: \(homePageCount)")
                Text("Home icons: \(homeIconCount)")
                Text("Screen: \(Int(UIScreen.main.bounds.width))x\(Int(UIScreen.main.bounds.height))")
                Text("Safe area: host-managed")
            }

            Section("Diagnostics") {
                ForEach(runtime.state.diagnostics) { event in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.title)
                            .font(.headline)
                        Text("Component: \(event.component)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(event.detail)
                            .font(.caption)
                        Text("Suggested fix: \(event.suggestedFix)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Action: \(event.action)")
                            .font(.caption.weight(.semibold))
                    }
                }
            }

            Section("Resource Usage") {
                Text("Filesystem nodes: \(runtime.state.filesystem.nodes.count)")
                Text("Open windows: \(runtime.state.openWindows.count)")
                Text("Events: \(runtime.state.hookInvocations.count + runtime.state.privacyReport.count + runtime.state.tweakPrivacyReport.count)")
                Text("Checkpoints: \(runtime.state.saveSlots.count)")
            }

            Section("Environment Variables") {
                Text("SKYOS_MODE=Contained")
                Text("SKYOS_FILESYSTEM=app_container")
                Text("SKYOS_SERVICES=\(runtime.state.fakeServicesEnabled ? "enabled" : "disabled")")
                Text("SKYOS_OPENSSH=\(runtime.state.openSSHConfiguration.status.rawValue)")
            }

            Section("SKYOS Service Manager") {
                ForEach(runtime.state.services) { service in
                    Label("\(service.name): \(service.status.rawValue)", systemImage: service.status == .running ? "checkmark.circle" : "pause.circle")
                }
                HStack {
                    Button("Start Services") {
                        runtime.startServices()
                    }
                    Button("Stop Services") {
                        runtime.stopServices()
                    }
                }
                .buttonStyle(.bordered)
            }

            Section("Filesystem Browser") {
                ForEach(runtime.state.filesystem.nodes.values.sorted { $0.path < $1.path }) { node in
                    Label(node.path, systemImage: node.isDirectory ? "folder" : "doc.text")
                }
            }

            Section("Runtime Permissions") {
                ForEach(runtime.state.privacyReport) { entry in
                    Text("\(entry.appID.displayName): \(entry.permission.displayName) \(entry.status.rawValue)")
                }
                ForEach(runtime.state.tweakPrivacyReport) { entry in
                    Text("\(entry.tweakID): \(entry.permission.displayName) \(entry.status.rawValue)")
                }
            }

            Section("Event Log") {
                ForEach(runtime.state.notifications.prefix(20)) { notification in
                    VStack(alignment: .leading) {
                        Text(notification.title)
                        Text(notification.message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Visual QA") {
                Text("OpenSSH: \(runtime.state.openSSHConfiguration.status.rawValue)")
                Text("Last notification: \(runtime.state.notifications.first?.title ?? "None")")
                Text("Last diagnostic: \(runtime.state.diagnostics.first?.title ?? "None")")
                Text(debugBundleStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Export Debug Bundle") {
                    debugBundleStatus = "Exported to \(runtime.exportDebugBundle())"
                }
            }

            Section("Snapshot Manager") {
                Text(snapshotStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Create Checkpoint") {
                    let url = FileManager.default.temporaryDirectory
                        .appendingPathComponent("SKYOS-Diagnostics")
                        .appendingPathExtension("skyosbundle")
                    do {
                        try runtime.exportEnvironment(to: url)
                        snapshotStatus = "Exported workspace checkpoint to \(url.lastPathComponent)."
                    } catch {
                        snapshotStatus = error.localizedDescription
                    }
                }
                TextField("Checkpoint Name", text: $slotName)
                Button("Save Checkpoint") {
                    do {
                        try runtime.createSaveSlot(named: slotName.isEmpty ? "SKYOS Slot" : slotName)
                        snapshotStatus = "Created checkpoint."
                    } catch {
                        snapshotStatus = error.localizedDescription
                    }
                }
                ForEach(runtime.state.saveSlots) { slot in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(slot.name)
                        Text(slot.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Rollback") {
                                do {
                                    try runtime.restoreSaveSlot(slot.id)
                                    snapshotStatus = "Rolled back to \(slot.name)."
                                } catch {
                                    snapshotStatus = error.localizedDescription
                                }
                            }
                            Button("Delete") {
                                runtime.deleteSaveSlot(slot.id)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Button(role: .destructive) {
                    do {
                        let url = try runtime.emergencyReset(preserveBackup: true)
                        snapshotStatus = "Emergency reset complete. Checkpoint: \(url?.lastPathComponent ?? "none")"
                    } catch {
                        snapshotStatus = error.localizedDescription
                    }
                } label: {
                    Text("Emergency Reset with Checkpoint")
                }
            }
        }
    }

    private var homeIconCount: Int {
        runtime.loadHomeScreenLayout().icons.filter { !$0.hidden }.count
    }

    private var homePageCount: Int {
        let layout = runtime.loadHomeScreenLayout()
        let pages = layout.icons.filter { !$0.hidden }.map(\.page)
            + layout.ipaTiles.filter { !$0.hidden }.map(\.page)
            + layout.widgets.filter { !$0.hidden }.map(\.page)
        return (pages.max() ?? 0) + 1
    }
}
