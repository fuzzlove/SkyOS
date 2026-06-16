import Contacts
import EventKit
import MapKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit
import UserNotifications
import WebKit

struct SettingsAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var mobilePassword = ""
    @State private var rootPassword = ""
    @State private var showingDesktopMirrorEditor = false
    @State private var privacyStatus = "Privacy dashboard reflects current iOS authorization state."

    var body: some View {
        List {
            Section("System") {
                Toggle("Dark Mode", isOn: Binding(
                    get: { runtime.state.settings.isDarkMode },
                    set: {
                        var settings = runtime.state.settings
                        settings.isDarkMode = $0
                        runtime.updateSettings(settings)
                    }
                ))
                Picker("Wallpaper", selection: Binding(
                    get: { runtime.state.settings.wallpaperName },
                    set: {
                        var settings = runtime.state.settings
                        settings.wallpaperName = $0
                        runtime.updateSettings(settings)
                    }
                )) {
                    ForEach(["Classic Glass", "Rootless Indigo", "Graphite", "Aqua"], id: \.self) {
                        Text($0).tag($0)
                    }
                }
            }

            Section("Desktop Mirror") {
                Toggle("Enable SKYOS Desktop Mirror", isOn: Binding(
                    get: { runtime.state.settings.desktopMirror.enabled },
                    set: { enabled in
                        var layout = runtime.state.settings.desktopMirror
                        layout.enabled = enabled
                        runtime.updateDesktopMirror(layout)
                    }
                ))
                Button {
                    showingDesktopMirrorEditor = true
                } label: {
                    Label("Guided Mirror Setup", systemImage: "rectangle.inset.filled.and.person.filled")
                }
                Text("Build your SKYOS desktop from screenshots, user-provided icons, folders, widgets, and app mirrors. SKYOS does not read SpringBoard or extract installed app icons.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("SKYOS Environment") {
                HStack {
                    Text("Filesystem")
                    Spacer()
                    Text("Contained")
                        .foregroundStyle(.secondary)
                }
                Button {
                    runtime.respringSKYOS()
                } label: {
                    Label("Reload Home Screen", systemImage: "arrow.clockwise")
                }
                Label("All SKYOS files stay inside the app container.", systemImage: "checkmark.seal.fill")
                Label("No host jailbreak or system file changes.", systemImage: "lock.shield.fill")
            }

            Section("Users & Passwords") {
                Text("Credentials apply only inside the SKYOS contained environment. They do not create host iOS users, enable host root, or expose the host filesystem.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SecureField("mobile password", text: $mobilePassword)
                Button("Change mobile Password") {
                    runtime.updateSKYOSPassword(user: "mobile", password: mobilePassword)
                    mobilePassword = ""
                }
                .disabled(mobilePassword.isEmpty)
                SecureField("root password", text: $rootPassword)
                Button("Change root Password") {
                    runtime.updateSKYOSPassword(user: "root", password: rootPassword)
                    rootPassword = ""
                }
                .disabled(rootPassword.isEmpty)
                Toggle("Allow root login", isOn: Binding(
                    get: { runtime.state.rootLoginEnabled },
                    set: { runtime.setRootLoginEnabled($0) }
                ))
                Button("Reset Credentials") {
                    runtime.resetSKYOSCredentials()
                    mobilePassword = ""
                    rootPassword = ""
                }
            }

            Section("Privacy") {
                Text("Daily Driver Readiness: \(readinessScore)%")
                    .font(.headline)
                Text(privacyStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("SKYOS is a contained operating environment. Real device features use official iOS permissions and user consent.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(dailyDriverPermissions, id: \.self) { permission in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(permission.displayName)
                            Text(permissionExplanation(permission))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(statusText(for: permission))
                            .foregroundStyle(.secondary)
                    }
                    Button("Request \(permission.displayName)") {
                        Task {
                            let label = await runtime.requestPermission(permission, for: .settings, purpose: "Enable \(permission.displayName) bridge from Settings > Privacy.")
                            privacyStatus = "\(permission.displayName): \(label.rawValue)"
                        }
                    }
                    .disabled(!canRequestInApp(permission))
                }
                HStack {
                    Button("Refresh Status") {
                        runtime.refreshPermissionStatusLabels()
                        privacyStatus = "Authorization statuses refreshed."
                    }
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                .buttonStyle(.bordered)
                Text("SKYOS does not access SMS databases, iMessage databases, call history, voicemail, SpringBoard layout, other app containers, system files, or private APIs.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy Report") {
                ForEach(runtime.state.privacyReport) { entry in
                    VStack(alignment: .leading) {
                        Text("\(entry.appID.displayName) requested \(entry.permission.displayName)")
                        Text("\(entry.status.rawValue) - \(entry.purpose)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Extension Privacy Report") {
                ForEach(runtime.state.tweakPrivacyReport) { entry in
                    VStack(alignment: .leading) {
                        Text("\(entry.tweakID) requested \(entry.permission.displayName)")
                        Text("\(entry.status.rawValue) - \(entry.purpose)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Developer") {
                Text("Diagnostics and runtime controls for the SKYOS image.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button { runtime.launch(.diagnostics) } label: {
                    Label("SKYOS Diagnostics", systemImage: SKYOSAppID.diagnostics.symbolName)
                }
                Button { runtime.launch(.services) } label: {
                    Label("SKYOS Services", systemImage: SKYOSAppID.services.symbolName)
                }
                Button { runtime.launch(.logViewer) } label: {
                    Label("Logs", systemImage: SKYOSAppID.logViewer.symbolName)
                }
                Button { runtime.launch(.openSSH) } label: {
                    Label("OpenSSH", systemImage: SKYOSAppID.openSSH.symbolName)
                }
            }

            Section("Runtime Realism") {
                realismToggle("Enable boot verbosity", \.bootVerbosity)
                realismToggle("Enable safe mode prompts", \.safeModePrompts)
                realismToggle("Enable profile-specific behavior", \.profileSpecificBehavior)
                realismToggle("Enable compatibility warnings", \.compatibilityWarnings)
            }

            Section("Recovery Actions") {
                Button("Boot with Extensions Disabled") {
                    runtime.enterSafeMode()
                }
                Button("Rebuild Icon Cache") {
                    _ = runtime.rebuildIconCache()
                }
            }

            Section("About SKYOS") {
                Text("SKYOS Environment")
                Text("SKYOS is a persistent contained iOS-inspired userland environment that behaves like a secondary device living inside your primary device.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("In SKYOS, root means administrator inside SKYOS only.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Runtime actions affect only SKYOS and never modify host iOS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("No host jailbreak, kernel exploit, sandbox escape, private APIs, native host injection, host root, or silent SMS/call/system access is used.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Host device features use official iOS permission APIs and user consent.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Emergency Reset") {
                Button(role: .destructive) {
                    _ = try? runtime.emergencyReset(preserveBackup: true)
                } label: {
                    Label("Checkpoint and Reset SKYOS Environment", systemImage: "arrow.counterclockwise.circle")
                }
                Button(role: .destructive) {
                    _ = try? runtime.emergencyReset(preserveBackup: false)
                } label: {
                    Label("Reset Without Checkpoint", systemImage: "trash")
                }
            }
        }
        .sheet(isPresented: $showingDesktopMirrorEditor) {
            DesktopMirrorEditorView()
                .environmentObject(runtime)
        }
    }

    private func realismToggle(_ title: String, _ keyPath: WritableKeyPath<SKYOSRealismSettings, Bool>) -> some View {
        Toggle(title, isOn: Binding(
            get: { runtime.state.realismSettings[keyPath: keyPath] },
            set: { value in
                var settings = runtime.state.realismSettings
                settings[keyPath: keyPath] = value
                runtime.updateRealismSettings(settings)
            }
        ))
    }

    private var dailyDriverPermissions: [SKYOSPermission] {
        [.camera, .microphone, .photos, .contacts, .calendars, .reminders, .location, .bluetooth, .localNetwork, .notifications, .filesystem, .clipboard]
    }

    private var readinessScore: Int {
        let ready = dailyDriverPermissions.filter {
            let status = runtime.state.permissionLabels[$0] ?? .notDetermined
            return status == .granted || status == .limited
        }.count
        return Int((Double(ready) / Double(dailyDriverPermissions.count)) * 100)
    }

    private func statusText(for permission: SKYOSPermission) -> String {
        switch runtime.state.permissionLabels[permission] ?? .notDetermined {
        case .notDetermined: "Not Yet Requested"
        case .granted: "Granted"
        case .denied: "Denied"
        case .restricted: "Restricted"
        case .limited: "Limited"
        case .unavailable: "Unavailable"
        case .demo: "Guided"
        }
    }

    private func canRequestInApp(_ permission: SKYOSPermission) -> Bool {
        switch permission {
        case .camera, .microphone, .photos, .contacts, .calendars, .reminders, .location, .notifications, .filesystem, .clipboard:
            true
        case .bluetooth, .localNetwork:
            false
        default:
            false
        }
    }

    private func permissionExplanation(_ permission: SKYOSPermission) -> String {
        switch permission {
        case .camera: "Camera bridge."
        case .microphone: "Recording and voice features."
        case .photos: "Photo picker and library-backed views."
        case .contacts: "Contacts bridge."
        case .calendars: "Calendar events."
        case .reminders: "Reminder access where iOS permits."
        case .location: "Maps and location-aware widgets."
        case .bluetooth: "Feature-guided Bluetooth prompts."
        case .localNetwork: "Feature-guided local network prompts."
        case .filesystem: "Document picker and security-scoped files."
        case .clipboard: "User-visible clipboard integration."
        case .notifications: "Local notifications."
        default: "Optional bridge."
        }
    }
}

struct AboutAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime

    var body: some View {
        List {
            Section("SKYOS") {
                Text("Clean iOS-style daily-driver shell")
                    .font(.headline)
                Text("SKYOS is a contained iOS-inspired operating environment. It does not install anything to host iOS, modify real system files, require jailbreak, or expose host filesystem paths.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Core Apps") {
                Button { runtime.launch(.settings) } label: { Label("Settings", systemImage: SKYOSAppID.settings.symbolName) }
                Button { runtime.launch(.files) } label: { Label("Files", systemImage: SKYOSAppID.files.symbolName) }
                Button { runtime.launch(.terminal) } label: { Label("Terminal", systemImage: SKYOSAppID.terminal.symbolName) }
                Button { runtime.launch(.services) } label: { Label("Services", systemImage: SKYOSAppID.services.symbolName) }
                Button { runtime.launch(.logViewer) } label: { Label("Logs", systemImage: SKYOSAppID.logViewer.symbolName) }
                Button { runtime.launch(.phone) } label: { Label("Phone", systemImage: SKYOSAppID.phone.symbolName) }
                Button { runtime.launch(.network) } label: { Label("Network", systemImage: SKYOSAppID.network.symbolName) }
                Button { runtime.launch(.openSSH) } label: { Label("OpenSSH", systemImage: SKYOSAppID.openSSH.symbolName) }
            }
            Section("Phone") {
                Text("SKYOS can start calls through iOS, but cannot fully proxy cellular audio or replace the native Phone app without restricted/private APIs.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("OpenSSH") {
                Text(runtime.state.openSSHConfiguration.status.rawValue)
                Text(runtime.state.openSSHConfiguration.statusReason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Shell scope: SKYOS virtual filesystem only.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct DesktopMirrorEditorView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @Environment(\.dismiss) private var dismiss
    @State private var newAppName = "New App"
    @State private var newURLScheme = ""
    @State private var selectedSystemApp: SKYOSAppID = .safari
    @State private var newFolderName = "Utilities"
    @State private var newWidgetName = "Calendar"
    @State private var newWidgetKind = "Medium"
    @State private var exportText = ""
    @State private var importStatus = "Mirror layout is stored inside the SKYOS Image."
    @State private var isImportingScreenshot = false
    @State private var isImportingWallpaper = false
    @State private var isImportingIcon = false
    @State private var isCroppingIconFromScreenshot = false
    @State private var isImportingLayout = false

    var body: some View {
        NavigationStack {
            List {
                Section("Reference Screenshots") {
                    Button {
                        isImportingScreenshot = true
                    } label: {
                        Label("Add Home Screen Screenshot", systemImage: "photo.badge.plus")
                    }
                    ForEach(layout.referenceScreenshots, id: \.self) { reference in
                        Label(reference, systemImage: "photo")
                    }
                    if layout.referenceScreenshots.isEmpty {
                        Text("Add screenshots of your real home screen pages, then recreate them below. Screenshots are visual references only.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Page 1") {
                    ForEach(firstPageItems) { item in
                        HStack {
                            Image(systemName: iconName(for: item))
                            VStack(alignment: .leading) {
                                Text(item.title)
                                Text(subtitle(for: item))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if item.app?.badgeCount ?? 0 > 0 {
                                Text("\(item.app?.badgeCount ?? 0)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.red, in: Capsule())
                            }
                        }
                    }
                    .onMove(perform: movePageItems)
                    Button {
                        addSystemMirror()
                    } label: {
                        Label("Add Selected App Mirror", systemImage: "plus.app")
                    }
                    Picker("Built-in Bridge", selection: $selectedSystemApp) {
                        ForEach(availableMirrorApps, id: \.self) { app in
                            Text(app.displayName).tag(app)
                        }
                    }
                    TextField("Custom app name", text: $newAppName)
                    TextField("URL scheme, optional", text: $newURLScheme)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                    Button {
                        addCustomMirror()
                    } label: {
                        Label("Add Custom App Card", systemImage: "app.badge")
                    }
                    Button {
                        isImportingIcon = true
                    } label: {
                        Label("Import Icon for Next Custom App", systemImage: "photo")
                    }
                    Button {
                        isCroppingIconFromScreenshot = true
                    } label: {
                        Label("Crop Icon from Screenshot", systemImage: "crop")
                    }
                }

                Section("Folders and Widgets") {
                    TextField("Folder name", text: $newFolderName)
                    Button {
                        addFolder()
                    } label: {
                        Label("Create Folder", systemImage: "folder.badge.plus")
                    }
                    TextField("Widget name", text: $newWidgetName)
                    Picker("Widget size", selection: $newWidgetKind) {
                        Text("Small").tag("Small")
                        Text("Medium").tag("Medium")
                        Text("Large").tag("Large")
                    }
                    Button {
                        addWidget()
                    } label: {
                        Label("Add Widget", systemImage: "rectangle.stack.badge.plus")
                    }
                }

                Section("Dock") {
                    ForEach(layout.dock) { app in
                        HStack {
                            Text(app.title)
                            Spacer()
                            if let systemApp = app.systemApp {
                                Text(systemApp.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onMove(perform: moveDockItems)
                    Button {
                        addSelectedAppToDock()
                    } label: {
                        Label("Add Selected App to Dock", systemImage: "dock.rectangle")
                    }
                    Text("Keep four dock items for the closest daily-driver match.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Wallpaper and Layout") {
                    Button {
                        isImportingWallpaper = true
                    } label: {
                        Label("Import Wallpaper Reference", systemImage: "photo.on.rectangle")
                    }
                    if let wallpaper = layout.wallpaperReference {
                        Text(wallpaper)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button("Export Mirror Layout") {
                        exportText = runtime.exportDesktopMirrorLayout()
                        importStatus = "Exported to /var/mobile/SKYOSMirror/mirror-layout.json"
                    }
                    Button {
                        isImportingLayout = true
                    } label: {
                        Label("Import Mirror Layout JSON", systemImage: "square.and.arrow.down")
                    }
                    Text(importStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if exportText.isEmpty == false {
                        TextEditor(text: $exportText)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 120)
                    }
                }

                Section("Boundaries") {
                    Text("SKYOS cannot secretly read SpringBoard, enumerate installed apps, or extract app icons. This mirror is built from your screenshots, imported icons, and manual app mirror configuration.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Desktop Mirror")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    EditButton()
                }
            }
            .fileImporter(isPresented: $isImportingScreenshot, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    runtime.addDesktopMirrorReference(url.lastPathComponent)
                }
            }
            .fileImporter(isPresented: $isImportingWallpaper, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    var next = layout
                    next.enabled = true
                    next.wallpaperReference = url.lastPathComponent
                    runtime.updateDesktopMirror(next)
                }
            }
            .fileImporter(isPresented: $isImportingIcon, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    let didAccess = url.startAccessingSecurityScopedResource()
                    defer {
                        if didAccess { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        let data = try Data(contentsOf: url)
                        newAppName = newAppName.isEmpty ? "Custom App" : newAppName
                        addCustomMirror(iconReference: SKYOSImportedIcon.dataURL(from: data))
                    } catch {
                        importStatus = "Icon import failed: \(error.localizedDescription)"
                    }
                }
            }
            .fileImporter(isPresented: $isCroppingIconFromScreenshot, allowedContentTypes: [.image]) { result in
                if case .success(let url) = result {
                    let didAccess = url.startAccessingSecurityScopedResource()
                    defer {
                        if didAccess { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        let data = try Data(contentsOf: url)
                        guard let cropped = cropCenterIconData(from: data) else {
                            importStatus = "Could not crop an icon from that image."
                            return
                        }
                        newAppName = newAppName.isEmpty ? "Custom App" : newAppName
                        addCustomMirror(iconReference: SKYOSImportedIcon.dataURL(from: cropped))
                        importStatus = "Cropped icon stored locally in SKYOS Desktop Mirror."
                    } catch {
                        importStatus = "Screenshot crop failed: \(error.localizedDescription)"
                    }
                }
            }
            .fileImporter(isPresented: $isImportingLayout, allowedContentTypes: [.json, .data]) { result in
                switch result {
                case .success(let url):
                    let didAccess = url.startAccessingSecurityScopedResource()
                    defer {
                        if didAccess { url.stopAccessingSecurityScopedResource() }
                    }
                    do {
                        let json = try String(contentsOf: url)
                        importStatus = runtime.importDesktopMirrorLayout(json: json) ? "Imported mirror layout." : "Import failed."
                    } catch {
                        importStatus = error.localizedDescription
                    }
                case .failure(let error):
                    importStatus = error.localizedDescription
                }
            }
        }
    }

    private var layout: SKYOSDesktopMirrorLayout {
        runtime.state.settings.desktopMirror
    }

    private var firstPageItems: [SKYOSMirrorItem] {
        layout.pages.first?.items ?? []
    }

    private var availableMirrorApps: [SKYOSAppID] {
        [.phone, .messages, .mail, .safari, .photos, .camera, .files, .settings, .notes, .terminal, .services, .logViewer, .network, .openSSH, .about]
    }

    private func updateFirstPage(_ items: [SKYOSMirrorItem]) {
        var next = layout
        next.enabled = true
        if next.pages.isEmpty {
            next.pages = [SKYOSMirrorPage(title: "Page 1", items: items)]
        } else {
            next.pages[0].items = items
        }
        runtime.updateDesktopMirror(next)
    }

    private func movePageItems(from source: IndexSet, to destination: Int) {
        var items = firstPageItems
        items.move(fromOffsets: source, toOffset: destination)
        updateFirstPage(items)
    }

    private func moveDockItems(from source: IndexSet, to destination: Int) {
        var next = layout
        next.dock.move(fromOffsets: source, toOffset: destination)
        runtime.updateDesktopMirror(next)
    }

    private func addSystemMirror() {
        var items = firstPageItems
        items.append(SKYOSMirrorItem(kind: .app, title: selectedSystemApp.displayName, app: SKYOSMirrorApp(title: selectedSystemApp.displayName, systemApp: selectedSystemApp)))
        updateFirstPage(items)
    }

    private func addCustomMirror(iconReference: String? = nil) {
        var items = firstPageItems
        let scheme = newURLScheme.trimmingCharacters(in: .whitespacesAndNewlines)
        let app = SKYOSMirrorApp(
            title: newAppName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Custom App" : newAppName,
            urlScheme: scheme.isEmpty ? nil : scheme,
            iconReference: iconReference
        )
        items.append(SKYOSMirrorItem(kind: .app, title: app.title, app: app))
        updateFirstPage(items)
        newAppName = "New App"
        newURLScheme = ""
    }

    private func addFolder() {
        var items = firstPageItems
        items.append(SKYOSMirrorItem(kind: .folder, title: newFolderName.isEmpty ? "Folder" : newFolderName, children: []))
        updateFirstPage(items)
    }

    private func addWidget() {
        var items = firstPageItems
        items.append(SKYOSMirrorItem(kind: .widget, title: newWidgetName.isEmpty ? "Widget" : newWidgetName, widgetKind: newWidgetKind, widgetSize: newWidgetKind))
        updateFirstPage(items)
    }

    private func addSelectedAppToDock() {
        var next = layout
        next.enabled = true
        next.dock.append(SKYOSMirrorApp(title: selectedSystemApp.displayName, systemApp: selectedSystemApp))
        next.dock = Array(next.dock.prefix(4))
        runtime.updateDesktopMirror(next)
    }

    private func cropCenterIconData(from data: Data) -> Data? {
        guard let image = UIImage(data: data),
              let cgImage = image.cgImage else {
            return nil
        }
        let side = min(cgImage.width, cgImage.height) / 5
        let originX = max((cgImage.width - side) / 2, 0)
        let originY = max((cgImage.height - side) / 2, 0)
        guard let cropped = cgImage.cropping(to: CGRect(x: originX, y: originY, width: side, height: side)) else {
            return nil
        }
        return UIImage(cgImage: cropped).pngData()
    }

    private func iconName(for item: SKYOSMirrorItem) -> String {
        switch item.kind {
        case .app: item.app?.systemApp?.symbolName ?? "app"
        case .folder: "folder"
        case .widget: "rectangle.stack"
        }
    }

    private func subtitle(for item: SKYOSMirrorItem) -> String {
        switch item.kind {
        case .app:
            if let scheme = item.app?.urlScheme { return scheme }
            return item.app?.systemApp?.displayName ?? "Local SKYOS app card"
        case .folder:
            return "\(item.children.count) items"
        case .widget:
            return item.widgetSize ?? "Widget"
        }
    }
}

struct NotesAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var title = ""
    @State private var bodyText = ""

    var body: some View {
        List {
            Section("New Note") {
                TextField("Title", text: $title)
                TextField("Body", text: $bodyText, axis: .vertical)
                Button("Save") {
                    runtime.addNote(title: title.isEmpty ? "Untitled" : title, body: bodyText)
                    title = ""
                    bodyText = ""
                }
            }
            Section("Notes") {
                ForEach(runtime.state.notes) { note in
                    VStack(alignment: .leading) {
                        Text(note.title).font(.headline)
                        Text(note.body).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct FilesAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var isImporting = false
    @State private var status = "Browsing SKYOS Filesystem."
    @State private var currentPath = "/"
    @State private var searchText = ""
    @State private var viewMode = 0
    @State private var selectedNode: SimulatedFileNode?
    @State private var favorites: [String] = ["/Applications", "/var/mobile", "/usr/bin"]
    @State private var bookmarks: [String] = ["/Library", "/System", "/private"]
    @State private var recent: [String] = []
    @State private var renameText = ""
    @State private var destinationText = "/var/mobile"
    @State private var newFileName = "untitled.txt"
    @State private var newFolderName = "New Folder"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filesToolbar
                pathBar
                if viewMode == 0 {
                    List {
                        quickLocationsSection
                        fileListSection
                    }
                    .listStyle(.insetGrouped)
                } else {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 16) {
                            ForEach(filteredNodes) { node in
                                fileTile(node)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("SKYOS Files")
            .searchable(text: $searchText, prompt: "Search SKYOS")
            .sheet(item: $selectedNode) { node in
                fileInspector(node: node)
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.item]) { result in
                switch result {
                case .success(let url):
                    runtime.createFile(path: "\(currentPathForChild)/\(url.lastPathComponent)", contents: "Security-scoped reference imported into SKYOS Files: \(url.lastPathComponent)")
                    status = "Imported reference into SKYOS Files."
                case .failure(let error):
                    status = error.localizedDescription
                }
            }
        }
    }

    private var filesToolbar: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("View", selection: $viewMode) {
                    Label("List", systemImage: "list.bullet").tag(0)
                    Label("Grid", systemImage: "square.grid.2x2").tag(1)
                }
                .pickerStyle(.segmented)
                Button {
                    Task {
                        _ = await runtime.requestPermission(.filesystem, for: .files, purpose: "Import a user-selected file reference into SKYOS Files.")
                        isImporting = true
                    }
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
            }
            HStack {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(runtime.state.fakerootEnabled ? "Safe Root" : "Userland")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(runtime.state.fakerootEnabled ? .green : .secondary)
            }
        }
        .padding()
        .background(.regularMaterial)
    }

    private var pathBar: some View {
        HStack(spacing: 8) {
            Button {
                currentPath = parentPath
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(currentPath == "/")
            Text(currentPath)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                addRecent(currentPath)
                favorites.appendUnique(currentPath)
            } label: {
                Image(systemName: "star")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground))
    }

    private var quickLocationsSection: some View {
        Section("Locations") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(["/", "/Applications", "/Library", "/usr/bin", "/var", "/var/mobile", "/var/jb", "/private"], id: \.self) { path in
                        Button(path) {
                            open(path)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            if favorites.isEmpty == false {
                labeledPaths("Favorites", favorites)
            }
            if bookmarks.isEmpty == false {
                labeledPaths("Bookmarks", bookmarks)
            }
            if recent.isEmpty == false {
                labeledPaths("Recent", recent)
            }
        }
    }

    private var fileListSection: some View {
        Section("Files") {
            HStack {
                TextField("New file", text: $newFileName)
                Button("Create") {
                    runtime.createFile(path: "\(currentPathForChild)/\(newFileName)", contents: "")
                    status = "Created \(newFileName)."
                }
            }
            HStack {
                TextField("New folder", text: $newFolderName)
                Button("Create") {
                    runtime.createDirectory(path: "\(currentPathForChild)/\(newFolderName)")
                    status = "Created \(newFolderName)."
                }
            }
            ForEach(filteredNodes) { node in
                fileRow(node)
            }
        }
    }

    private func labeledPaths(_ title: String, _ paths: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(paths, id: \.self) { path in
                        Button(path) { open(path) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            }
        }
    }

    private func fileRow(_ node: SimulatedFileNode) -> some View {
        Button {
            select(node)
        } label: {
            HStack {
                Label(displayName(for: node), systemImage: icon(for: node))
                Spacer()
                Text(fileKind(for: node))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contextMenu {
            fileActions(node)
        }
    }

    private func fileTile(_ node: SimulatedFileNode) -> some View {
        Button {
            select(node)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon(for: node))
                    .font(.system(size: 30))
                    .frame(width: 64, height: 64)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                Text(displayName(for: node))
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            fileActions(node)
        }
    }

    @ViewBuilder
    private func fileActions(_ node: SimulatedFileNode) -> some View {
        Button("Info") { selectedNode = node }
        Button("Favorite") { favorites.appendUnique(node.path) }
        Button("Bookmark") { bookmarks.appendUnique(node.path) }
        Button("Copy to Destination") { perform { try runtime.copyFile(path: node.path, to: "\(destinationText)/\(displayName(for: node))") } }
        Button("Move to Destination") { perform { try runtime.moveFile(path: node.path, to: "\(destinationText)/\(displayName(for: node))") } }
        Button("Zip") { perform { _ = try runtime.archiveFile(path: node.path, format: "zip") } }
        Button("Tar") { perform { _ = try runtime.archiveFile(path: node.path, format: "tar") } }
        Button("Delete", role: .destructive) { perform { try runtime.deleteFile(path: node.path) } }
    }

    private func fileInspector(node: SimulatedFileNode) -> some View {
        NavigationStack {
            List {
                Section("Information") {
                    Label(node.path, systemImage: icon(for: node))
                    Text("Kind: \(fileKind(for: node))")
                    Text("Modified: \(node.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
                    Text("Root Mode: \(runtime.state.fakerootEnabled ? "Safe Root" : "Userland")")
                }
                Section("Rename") {
                    TextField(displayName(for: node), text: $renameText)
                    Button("Rename") {
                        guard renameText.isEmpty == false else { return }
                        perform { try runtime.renameFile(path: node.path, to: renameText) }
                        selectedNode = nil
                    }
                }
                Section("Copy / Move") {
                    TextField("Destination", text: $destinationText)
                    Button("Copy") { perform { try runtime.copyFile(path: node.path, to: "\(destinationText)/\(displayName(for: node))") } }
                    Button("Move") {
                        perform { try runtime.moveFile(path: node.path, to: "\(destinationText)/\(displayName(for: node))") }
                        selectedNode = nil
                    }
                }
                if node.isDirectory {
                    Section("Package Contents") {
                        ForEach((try? runtime.state.filesystem.list(node.path)) ?? []) { child in
                            Label(child.path, systemImage: icon(for: child))
                        }
                    }
                } else {
                    viewerSection(node)
                }
            }
            .navigationTitle(displayName(for: node))
            .toolbar {
                Button("Done") { selectedNode = nil }
            }
            .onAppear {
                renameText = displayName(for: node)
                addRecent(node.path)
            }
        }
    }

    @ViewBuilder
    private func viewerSection(_ node: SimulatedFileNode) -> some View {
        let contents = (try? runtime.state.filesystem.readFile(node.path)) ?? ""
        Section(viewerTitle(for: node)) {
            if isImage(node) {
                Image(systemName: "photo")
                    .font(.system(size: 64))
                    .frame(maxWidth: .infinity)
            } else if node.path.hasSuffix(".sqlite") || node.path.hasSuffix(".db") {
                Text("SQLite viewer")
                Text(contents.isEmpty ? "No rows available in SKYOS metadata viewer." : contents)
                    .font(.system(.caption, design: .monospaced))
            } else if node.path.hasSuffix(".deb") {
                Text("Package viewer")
                Text("Open in DEB Analyzer for control metadata, dependencies, and extractable contents.")
                    .foregroundStyle(.secondary)
            } else if node.path.hasSuffix(".ipa") {
                Text("IPA browser")
                Text("Open in IPA Analyzer for bundle metadata, entitlements, URL schemes, and Mach-O metadata.")
                    .foregroundStyle(.secondary)
            } else if node.path.hasSuffix(".plist") {
                Text("Plist inspector")
                Text(contents)
                    .font(.system(.caption, design: .monospaced))
            } else if node.path.hasSuffix(".json") {
                Text("JSON viewer")
                Text(contents)
                    .font(.system(.caption, design: .monospaced))
            } else {
                Text(contents.isEmpty ? hexPreview(for: node) : contents)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
    }

    private var filteredNodes: [SimulatedFileNode] {
        let nodes = (try? runtime.state.filesystem.list(currentPath)) ?? []
        guard searchText.isEmpty == false else { return nodes }
        return nodes.filter { $0.path.localizedCaseInsensitiveContains(searchText) || ($0.contents ?? "").localizedCaseInsensitiveContains(searchText) }
    }

    private var parentPath: String {
        let normalized = runtime.state.filesystem.normalize(currentPath)
        guard normalized != "/" else { return "/" }
        let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
        return parent.isEmpty ? "/" : "/\(parent)"
    }

    private var currentPathForChild: String {
        currentPath == "/" ? "" : currentPath
    }

    private func open(_ path: String) {
        let normalized = runtime.state.filesystem.normalize(path)
        if runtime.state.filesystem.nodes[normalized]?.isDirectory == true {
            currentPath = normalized
            addRecent(normalized)
        } else if let node = runtime.state.filesystem.nodes[normalized] {
            selectedNode = node
        }
    }

    private func select(_ node: SimulatedFileNode) {
        if node.isDirectory {
            open(node.path)
        } else {
            selectedNode = node
        }
    }

    private func addRecent(_ path: String) {
        recent.removeAll { $0 == path }
        recent.insert(path, at: 0)
        recent = Array(recent.prefix(8))
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
            status = "Operation completed."
        } catch {
            status = "Operation failed: \(error)"
        }
    }

    private func displayName(for node: SimulatedFileNode) -> String {
        node.path == "/" ? "/" : String(node.path.split(separator: "/").last ?? "/")
    }

    private func icon(for node: SimulatedFileNode) -> String {
        if node.isDirectory { return "folder.fill" }
        if isImage(node) { return "photo.fill" }
        if node.path.hasSuffix(".json") { return "curlybraces" }
        if node.path.hasSuffix(".plist") { return "list.bullet.rectangle" }
        if node.path.hasSuffix(".deb") { return "shippingbox.fill" }
        if node.path.hasSuffix(".ipa") { return "app.dashed" }
        if node.path.hasSuffix(".zip") || node.path.hasSuffix(".tar") { return "archivebox.fill" }
        if node.path.hasSuffix(".db") || node.path.hasSuffix(".sqlite") { return "tablecells" }
        return "doc.text"
    }

    private func fileKind(for node: SimulatedFileNode) -> String {
        if node.isDirectory { return "Folder" }
        if node.path.hasSuffix(".deb") { return "Package" }
        if node.path.hasSuffix(".ipa") { return "IPA" }
        if node.path.hasSuffix(".plist") { return "Plist" }
        if node.path.hasSuffix(".json") { return "JSON" }
        if node.path.hasSuffix(".db") || node.path.hasSuffix(".sqlite") { return "SQLite" }
        if isImage(node) { return "Image" }
        if node.path.hasSuffix(".zip") || node.path.hasSuffix(".tar") { return "Archive" }
        return "File"
    }

    private func viewerTitle(for node: SimulatedFileNode) -> String {
        if node.path.hasSuffix(".json") { return "JSON Viewer" }
        if node.path.hasSuffix(".plist") { return "Plist Viewer" }
        if node.path.hasSuffix(".db") || node.path.hasSuffix(".sqlite") { return "SQLite Viewer" }
        if node.path.hasSuffix(".deb") { return "Package Viewer" }
        if node.path.hasSuffix(".ipa") { return "IPA Browser" }
        if isImage(node) { return "Image Viewer" }
        return "Text / Hex Viewer"
    }

    private func isImage(_ node: SimulatedFileNode) -> Bool {
        [".png", ".jpg", ".jpeg", ".heic"].contains { node.path.lowercased().hasSuffix($0) }
    }

    private func hexPreview(for node: SimulatedFileNode) -> String {
        node.path.utf8.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

private extension Array where Element == String {
    mutating func appendUnique(_ value: String) {
        removeAll { $0 == value }
        append(value)
    }
}

struct PhotosAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var selectedItem: PhotosPickerItem?
    @State private var status = "SKYOS Photos is ready. Select photos to add references."

    var body: some View {
        VStack(spacing: 16) {
            PhotosPicker(selection: $selectedItem, matching: .images) {
                Label("Select Photo", systemImage: "photo")
            }
            Text(status).foregroundStyle(.secondary)
            RoundedRectangle(cornerRadius: 8)
                .fill(.blue.opacity(0.2))
                .overlay(Text("SKYOS Photo Grid"))
        }
        .padding()
        .task(id: selectedItem) {
            guard selectedItem != nil else { return }
            let status = await runtime.requestPermission(.photos, for: .photos, purpose: "Show photos selected or authorized by the user.")
            self.status = status == .denied ? "Photos access is off. SKYOS will keep using local placeholders." : "Photo reference selected."
        }
    }
}

struct SafariLiteAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var address = "https://www.apple.com"
    @State private var url = URL(string: "https://www.apple.com")

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("URL", text: $address)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                Button("Go") {
                    Task {
                        _ = await runtime.requestPermission(.network, for: .safari, purpose: "Load the web address typed by the user.")
                        url = URL(string: address)
                        runtime.updateSafariSession(addressText: address, url: url)
                    }
                }
            }
            .padding()
            WebView(url: url)
        }
    }
}

struct WebView: UIViewRepresentable {
    let url: URL?

    func makeUIView(context: Context) -> WKWebView {
        WKWebView()
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if let url {
            webView.load(URLRequest(url: url))
        }
    }
}

struct TerminalAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var command = ""
    @State private var output = "SKYOS shell. Type help. Tools are available through PATH under /usr/bin."
    @State private var historyIndex: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(runtime.terminalPrompt)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.green)
                Text(runtime.state.terminalWorkingDirectory)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            ScrollView {
                Text(output)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if completions.isEmpty == false {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(completions.prefix(8), id: \.self) { completion in
                            Button(completion) {
                                applyCompletion(completion)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
            HStack {
                Button {
                    navigateHistory(delta: -1)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.bordered)
                Button {
                    navigateHistory(delta: 1)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.bordered)
                TextField("command", text: $command)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(run)
                Button("Run", action: run)
            }
        }
        .padding()
    }

    private var completions: [String] {
        guard let token = command.split(separator: " ").last.map(String.init), token.isEmpty == false else {
            return []
        }
        return runtime.terminalCompletions(prefix: token)
    }

    private func run() {
        guard command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return }
        let prompt = runtime.terminalPrompt
        let issued = command
        let result = runtime.runTerminal(command: issued)
        output = result == "__CLEAR__" ? "" : output + "\n\(prompt) \(issued)\n\(result)"
        command = ""
        historyIndex = nil
    }

    private func navigateHistory(delta: Int) {
        guard runtime.state.terminalHistory.isEmpty == false else { return }
        let maxIndex = runtime.state.terminalHistory.count - 1
        let current = historyIndex ?? (delta < 0 ? runtime.state.terminalHistory.count : maxIndex)
        let next = min(max(current + delta, 0), maxIndex)
        historyIndex = next
        command = runtime.state.terminalHistory[next]
    }

    private func applyCompletion(_ completion: String) {
        var parts = command.split(separator: " ").map(String.init)
        if parts.isEmpty {
            command = completion
        } else {
            parts[parts.count - 1] = completion
            command = parts.joined(separator: " ")
        }
        if runtime.terminalCompletions(prefix: completion).count == 1 {
            command += " "
        }
    }
}

struct CameraAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var showCamera = false
    @State private var status = "Camera opens when SKYOS Camera gets permission."

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.viewfinder").font(.system(size: 72))
            Text(status).multilineTextAlignment(.center)
            Button("Open Real Camera") {
                Task {
                    let label = await runtime.requestPermission(.camera, for: .camera, purpose: "Capture a photo inside SKYOS Camera.")
                    status = label == .granted ? "Camera ready." : "Camera access is off."
                    showCamera = label == .granted
                }
            }
        }
        .padding()
        .sheet(isPresented: $showCamera) {
            ImagePicker(sourceType: .camera)
        }
    }
}

struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(sourceType) ? sourceType : .photoLibrary
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
}
