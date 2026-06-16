import Contacts
import CoreLocation
import EventKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

struct ContactsAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var contacts: [String] = []
    @State private var status = "Contacts are hidden until permission is granted."

    var body: some View {
        List {
            Button("Load Authorized Contacts") {
                Task {
                    let label = await runtime.requestPermission(.contacts, for: .contacts, purpose: "Display contacts inside the old Contacts app.")
                    guard label == .granted else {
                        status = "Contacts access is off. Showing local SKYOS contact."
                        contacts = ["Demo Contact"]
                        return
                    }
                    contacts = loadContacts()
                    status = contacts.isEmpty ? "No contacts returned." : "Loaded authorized contacts."
                }
            }
            Text(status).font(.caption).foregroundStyle(.secondary)
            ForEach(contacts, id: \.self) { Text($0) }
        }
    }

    private func loadContacts() -> [String] {
        let store = CNContactStore()
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey] as [CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var names: [String] = []
        try? store.enumerateContacts(with: request) { contact, _ in
            names.append("\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces))
        }
        return names
    }
}

struct MapsAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var status = "Location is requested only when you ask Maps to locate you."

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "location.viewfinder").font(.system(size: 64))
            Text(status).multilineTextAlignment(.center)
            Button("Use Current Location") {
                Task {
                    let label = await runtime.requestPermission(.location, for: .maps, purpose: "Center the simulated Maps app on your current location.")
                    status = label == .granted ? "Location ready for SKYOS Maps." : "Location access is off."
                }
            }
            Button("Open Navigation") {
                if let url = URL(string: "http://maps.apple.com/?daddr=Current%20Location") {
                    UIApplication.shared.open(url)
                }
            }
        }
        .padding()
    }
}

struct VoiceMemosAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var status = "Microphone is requested before recording."

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.circle").font(.system(size: 70))
            Text(status)
            Button("Start Recording") {
                Task {
                    let label = await runtime.requestPermission(.microphone, for: .voiceMemos, purpose: "Record audio for a simulated Voice Memo.")
                    status = label == .granted ? "Microphone ready for SKYOS Voice Memos." : "Microphone access is off."
                }
            }
        }
        .padding()
    }
}

struct CalendarAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var status = "Calendar access is requested when loading events."

    var body: some View {
        List {
            Button("Load Calendar Access") {
                Task {
                    let label = await runtime.requestPermission(.calendars, for: .calendar, purpose: "Read and create events in the old Calendar app.")
                    status = label == .granted ? "Calendar ready." : "Calendar access is off."
                }
            }
            Text(status).font(.caption).foregroundStyle(.secondary)
            Label("Demo Event", systemImage: "calendar")
        }
    }
}

struct NotificationsAppView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var status = "Notifications are scheduled only after permission."

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bell.badge").font(.system(size: 64))
            Text(status)
            Button("Schedule Local Notification") {
                Task {
                    let label = await runtime.requestPermission(.notifications, for: .notifications, purpose: "Schedule a local SKYOS demo notification.")
                    guard label == .granted else {
                        status = "Notifications access is off. SKYOS notification remains in-app."
                        return
                    }
                    let content = UNMutableNotificationContent()
                    content.title = "SKYOS Runtime"
                    content.body = "Local notification from SKYOS Notifications."
                    let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
                    try? await UNUserNotificationCenter.current().add(request)
                    status = "Notification scheduled."
                }
            }
        }
        .padding()
    }
}

struct TrollStoreSimView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var importingPackage = false
    @State private var importingIPA = false
    @State private var importingDeb = false
    @State private var status = "TrollStore-style SKYOS container is ready."

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        SKYOSAppIconRenderer(asset: AppIconAsset.asset(for: .trollStore))
                            .frame(width: 58, height: 58)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("TrollStore Replica")
                                .font(.title3.weight(.semibold))
                            Text("Contained SKYOS app library")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Button("Load IPA") { importingIPA = true }
                            .buttonStyle(SKYOSGlassButtonStyle(prominent: true))
                        Button("Load .skyosapp") { importingPackage = true }
                            .buttonStyle(SKYOSGlassButtonStyle(prominent: false))
                    }
                    Button("Scan Tweak Package") { importingDeb = true }
                        .buttonStyle(.bordered)
                    Text("This replica can load many IPA files into the SKYOS contained root library, extract icons/metadata, and create App Tiles. Web-content IPAs can open through a SKYOS wrapper. Native iOS apps require a supported container runtime and are not faked as running.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
            Section("Container Status") {
                statusRow("Contained root", "Enabled", "checkmark.seal.fill", .green)
                statusRow("IPA capacity", "Library entries are unlimited by SKYOS", "square.stack.3d.up.fill", .blue)
                statusRow("Host install", "Supported installer handoff only", "arrowshape.turn.up.forward.fill", .orange)
                statusRow("Native app runtime", "Detected per IPA; unsupported apps stay as library items", "lock.shield.fill", .orange)
                Text("SKYOS root means the simulated filesystem rooted at /var/mobile/Library/SKYOS. It is not host iOS root.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Section("Loaded IPA Library") {
                ForEach(runtime.state.ipaLibrary) { item in
                    HStack(spacing: 12) {
                        if let image = item.iconPath.flatMap(SKYOSImportedIcon.image(from:)) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        } else {
                            SKYOSAppIconRenderer(asset: AppIconAsset.neutral(title: item.displayName))
                                .frame(width: 46, height: 46)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.displayName)
                                .font(.headline)
                            Text(item.report.bundleIdentifier ?? "Bundle ID unavailable")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("\(item.report.libraryStatus) - \(item.report.version ?? "unknown version")")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(item.report.skyosRuntimeMode)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(item.report.canLaunchInSKYOSWrapper ? .green : .orange)
                        }
                    }
                    Button("Add App Tile") {
                        status = runtime.addIPATileToHomeScreen(for: item.id)
                    }
                    Button(item.report.canLaunchInSKYOSWrapper ? "Launch SKYOS Wrapper" : "Check Runtime Support") {
                        status = item.report.canLaunchInSKYOSWrapper
                            ? "Launching SKYOS web wrapper for \(item.displayName)."
                            : "\(item.displayName) is loaded, but this build does not expose a compatible native IPA runtime. Use supported external install/container handoff if available."
                    }
                    Button("Install / Open With Supported Installer") {
                        status = "No supported installer detected. SKYOS can keep this IPA in the contained library or export it to your trusted installer."
                    }
                }
                if runtime.state.ipaLibrary.isEmpty {
                    Text("No IPA files loaded. Tap Load IPA to add one to the contained root library.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("SKYOS Packages") {
                ForEach(runtime.state.installedPackages) { package in
                    VStack(alignment: .leading) {
                        Text(package.name)
                        Text("\(package.bundleIdentifier) \(package.version)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Compatibility Reports") {
                ForEach(runtime.state.debReports) { report in
                    VStack(alignment: .leading) {
                        Text(report.name ?? report.fileName)
                        Text("\(report.skyosScan.rating.rawValue): \(report.compatibility.explanation)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if report.skyosScan.conversionPlan.isEmpty == false {
                            Text(report.skyosScan.conversionPlan.joined(separator: " | "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .fileImporter(isPresented: $importingPackage, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url):
                do {
                    try runtime.installSKYOSPackage(from: url)
                    status = "Installed to SKYOS: \(url.lastPathComponent)."
                } catch {
                    status = "Package install failed: \(error.localizedDescription)"
                }
            case .failure(let error):
                status = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importingIPA, allowedContentTypes: [.zip, .archive, UTType(filenameExtension: "ipa") ?? .data]) { result in
            switch result {
            case .success(let url):
                status = runtime.inspectIPA(at: url)
            case .failure(let error):
                status = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importingDeb, allowedContentTypes: [.archive, UTType(filenameExtension: "deb") ?? .data]) { result in
            switch result {
            case .success(let url):
                runtime.inspectDeb(at: url)
                status = "Scanned package for SKYOS conversion: \(url.lastPathComponent)."
            case .failure(let error):
                status = error.localizedDescription
            }
        }
    }

    private func statusRow(_ title: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(value)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct PackageManagerSimView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let managerName: String
    @State private var status = "Ready."
    @State private var sourceName = "SKYOS Community"
    @State private var sourceURL = "skyos://community"
    @State private var selectedPackage: SimulatedRepoPackage?
    @State private var installLog = "No queued operations."
    @State private var showRespringPrompt = false
    @State private var sileoTab = 0
    @State private var packageSearch = ""

    var body: some View {
        List {
            if managerName == "Sileo" {
                sileoRuntimeSection
                sileoTabsSection
            }
            Section {
                PackageManagerHeader(managerName: managerName, rootMounted: runtime.state.fakerootEnabled, installedCount: runtime.state.installedPackages.count)
            }
            Section(managerName == "Sileo" ? "Sileo" : "\(managerName) Status") {
                Text(status).font(.caption).foregroundStyle(.secondary)
                Text("\(runtime.state.jailbreakProfile.displayName) - dpkg \(runtime.state.fakerootEnabled ? "ready" : "waiting for SKYOS Root")")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Refresh Repos") {
                        status = runtime.refreshRepos(manager: managerName)
                    }
                    Button("Repair dpkg") {
                        status = runtime.repairPackageDatabase()
                    }
                }
                .buttonStyle(.bordered)
                if !runtime.state.fakerootEnabled {
                    Button {
                        runtime.jailbreakSKYOS()
                        status = "SKYOS Root is ready."
                    } label: {
                        Label("Jailbreak SKYOS", systemImage: "externaldrive.badge.plus")
                    }
                }
            }
            if shouldShowSources {
            Section("Sources") {
                TextField("Name", text: $sourceName)
                TextField("URL", text: $sourceURL)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                HStack {
                    Button("Add Source") {
                        status = runtime.addRepo(name: sourceName, url: sourceURL, manager: managerName)
                    }
                    Button("Refresh") {
                        status = runtime.refreshRepos(manager: managerName)
                    }
                }
                .buttonStyle(.bordered)
                ForEach(runtime.state.repos) { repo in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(repo.name)
                            Spacer()
                            Button("Remove") {
                                status = runtime.removeRepo(id: repo.id, manager: managerName)
                            }
                            .buttonStyle(.bordered)
                        }
                        Text(repo.release)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(repo.packages.count) packages cached")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            }
            if managerName == "Sileo", sileoTab == 3 {
                Section("Search") {
                    TextField("Search packages", text: $packageSearch)
                        .textInputAutocapitalization(.never)
                }
            }
            if shouldShowPackages {
            ForEach(runtime.state.repos) { repo in
                Section("\(repo.name) Packages") {
                    Text(repo.release)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(filteredPackages(in: repo)) { package in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(package.name).font(.headline)
                            Text(package.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack {
                                Text(package.version)
                                Text(package.architecture ?? "skyos")
                                if let section = package.section {
                                    Text(section)
                                }
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            Text("\(package.compatibility.rawValue): \(package.compatibility.explanation)")
                                .font(.caption2.weight(.semibold))
                            if package.unsupportedPayloads.isEmpty == false {
                                Text("Unsupported: \(package.unsupportedPayloads.joined(separator: ", "))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if package.dependencies.isEmpty == false {
                                Text("Depends: \(package.dependencies.joined(separator: ", "))")
                                    .font(.caption2)
                            }
                            if package.conflicts.isEmpty == false {
                                Text("Conflicts: \(package.conflicts.joined(separator: ", "))")
                                    .font(.caption2)
                            }
                            HStack {
                                Button("Details") {
                                    selectedPackage = package
                                }
                                if managerName == "Sileo" {
                                    Button("Install") {
                                        runtime.queueRepoPackage(package, manager: managerName)
                                        installLog = "Queued \(package.name)."
                                        sileoTab = 5
                                    }
                                }
                                Button("Remove") {
                                    status = runtime.removeRepoPackage(id: package.id)
                                    installLog = status
                                }
                                .disabled(!runtime.state.fakerootEnabled)
                            }
                            .buttonStyle(.bordered)
                            if status.contains(package.name) || status.contains(package.id) {
                                Text("Install log: resolving dependencies, checking conflicts, unpacking to RootFS, registering extensions.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            }
            if shouldShowLogs {
            Section("Logs") {
                if managerName == "Sileo" {
                    Text("Queue: \(runtime.state.packageQueue.count) item\(runtime.state.packageQueue.count == 1 ? "" : "s")")
                        .font(.caption.weight(.semibold))
                    ForEach(runtime.state.packageQueue) { item in
                        VStack(alignment: .leading) {
                            Text(item.packageName)
                                .font(.caption.weight(.semibold))
                            Text("\(item.action.rawValue) \(item.version) via \(item.manager)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Button("Install Queue") {
                            installQueuedPackages()
                        }
                        .disabled(runtime.state.packageQueue.isEmpty || !runtime.state.fakerootEnabled)
                    Button("Clear Queue") {
                        runtime.clearPackageQueue()
                        installLog = "Queue cleared."
                    }
                    .disabled(runtime.state.packageQueue.isEmpty)
                    Button("Copy Debug Log") {
                        UIPasteboard.general.string = ([installLog] + runtime.state.packageLogs.map(\.log)).joined(separator: "\n\n")
                        status = "Debug log copied."
                    }
                }
                .buttonStyle(.bordered)
            }
                Text(installLog)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                if managerName == "Sileo" {
                    ForEach(runtime.state.packageLogs) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(entry.action.capitalized): \(entry.packageID)")
                                .font(.caption.weight(.semibold))
                            Text(entry.status)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(entry.log)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(8)
                        }
                    }
                }
                if showRespringPrompt {
                    Button("Respring SKYOS") {
                        runtime.respringSKYOS()
                        showRespringPrompt = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button("Rollback Last Install") { status = runtime.rollbackLastInstall() }
                Button("Rebuild Icon Cache") { status = runtime.rebuildIconCache() }
            }
            }
            if shouldShowInstalled {
            Section("Installed Packages") {
                ForEach(runtime.state.installedPackages) { package in
                    VStack(alignment: .leading) {
                        Text(package.name)
                        Text("\(package.id) \(package.version) via \(package.manager)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if managerName == "Sileo" {
                            HStack {
                                Button("Update") {
                                    status = runtime.updateRepoPackage(id: package.id, manager: managerName)
                                    installLog = status
                                    showRespringPrompt = status.localizedCaseInsensitiveContains("updated")
                                }
                                Button("Remove") {
                                    status = runtime.removeRepoPackage(id: package.id)
                                    installLog = status
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            Section("Installed Extensions") {
                ForEach(runtime.state.installedTweaks) { tweak in
                    VStack(alignment: .leading) {
                        Text(tweak.name)
                        Text("\(tweak.compatibility.rawValue): \(tweak.compatibility.explanation)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Hooks: \(tweak.hooks.map(\.rawValue).joined(separator: ", "))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if tweak.permissions.isEmpty == false {
                            Text("Bridge permissions: \(tweak.permissions.map(\.displayName).joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            }
            if managerName != "Sileo" {
            Section("Filesystem") {
                ForEach((try? runtime.state.filesystem.list("/")) ?? []) { node in
                    Label(node.path, systemImage: node.isDirectory ? "folder" : "doc")
                }
            }
            }
        }
        .sheet(item: $selectedPackage) { package in
            packageDetail(package)
        }
    }

    private var sileoRuntimeSection: some View {
        Section("Sileo Runtime") {
            let metadata = SKYOSSileoRuntime.displayMetadata(from: runtime.state)
            HStack(spacing: 12) {
                SileoRuntimeIcon()
                    .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(metadata.appName)
                        .font(.headline)
                    Text("Managed by SKYOS")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(metadata.bundleIdentifier)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if let icon = metadata.iconReference {
                Text("Icon reference: \(icon)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text("Architectures: \(metadata.supportedArchitectures.joined(separator: ", "))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var sileoTabsSection: some View {
        Section {
            Picker("Sileo", selection: $sileoTab) {
                Text("Featured").tag(0)
                Text("Sources").tag(1)
                Text("Packages").tag(2)
                Text("Search").tag(3)
                Text("Installed").tag(4)
                Text("Queue").tag(5)
                Text("Logs").tag(6)
            }
            .pickerStyle(.segmented)
        }
    }

    private var shouldShowSources: Bool {
        managerName != "Sileo" || sileoTab == 1
    }

    private var shouldShowPackages: Bool {
        managerName != "Sileo" || sileoTab == 0 || sileoTab == 2 || sileoTab == 3
    }

    private var shouldShowInstalled: Bool {
        managerName != "Sileo" || sileoTab == 4
    }

    private var shouldShowLogs: Bool {
        managerName != "Sileo" || sileoTab == 5 || sileoTab == 6
    }

    private func filteredPackages(in repo: SimulatedRepo) -> [SimulatedRepoPackage] {
        guard managerName == "Sileo", sileoTab == 3, packageSearch.isEmpty == false else {
            return repo.packages
        }
        return repo.packages.filter {
            $0.name.localizedCaseInsensitiveContains(packageSearch)
                || $0.id.localizedCaseInsensitiveContains(packageSearch)
                || $0.description.localizedCaseInsensitiveContains(packageSearch)
        }
    }

    private func installQueuedPackages() {
        let result = runtime.installQueuedPackages(manager: managerName)
        installLog = result.log
        status = result.status
        showRespringPrompt = result.requiresRespring
    }

    private func packageDetail(_ package: SimulatedRepoPackage) -> some View {
        NavigationStack {
            List {
                Section("Package") {
                    Text(package.name).font(.title3.weight(.semibold))
                    Text(package.id)
                    Text("Version \(package.version)")
                    Text("Architecture \(package.architecture ?? "skyos")")
                    if let section = package.section {
                        Text("Section \(section)")
                    }
                    if let maintainer = package.maintainer {
                        Text("Maintainer \(maintainer)")
                    }
                    if let author = package.author {
                        Text("Author \(author)")
                    }
                    Text(package.description)
                        .foregroundStyle(.secondary)
                }
                Section("Dependencies") {
                    if package.dependencies.isEmpty {
                        Text("No dependencies.")
                    } else {
                        ForEach(package.dependencies, id: \.self) { Text($0) }
                    }
                    if package.conflicts.isEmpty == false {
                        Text("Conflicts: \(package.conflicts.joined(separator: ", "))")
                            .foregroundStyle(.red)
                    }
                    if let replaces = package.replaces, replaces.isEmpty == false {
                        Text("Replaces: \(replaces.joined(separator: ", "))")
                    }
                }
                Section("Repository Metadata") {
                    if let filename = package.filename {
                        Text("Filename: \(filename)")
                    }
                    if let size = package.size {
                        Text("Size: \(size)")
                    }
                    if let sha256 = package.sha256 {
                        Text("SHA256: \(sha256)")
                    }
                    if let md5 = package.md5sum {
                        Text("MD5sum: \(md5)")
                    }
                    if let icon = package.icon {
                        Text("Icon: \(icon)")
                    }
                    if let depiction = package.depiction ?? package.sileoDepiction {
                        Text("Depiction: \(depiction)")
                    }
                }
                Section("Filesystem Payload") {
                    ForEach(package.assets, id: \.self) { Text($0) }
                }
                Section("Install") {
                    Button("Install") {
                        runtime.queueRepoPackage(package, manager: managerName)
                        status = "Queued \(package.name)."
                        installLog = "Queued \(package.name).\nOpen Queue to review and install."
                        sileoTab = managerName == "Sileo" ? 5 : sileoTab
                        selectedPackage = nil
                    }
                    .disabled(!runtime.state.fakerootEnabled)
                }
            }
            .navigationTitle(package.name)
            .toolbar {
                Button("Done") { selectedPackage = nil }
            }
        }
    }
}

struct SileoWrapperApp: View {
    var body: some View {
        PackageManagerSimView(managerName: "Sileo")
            .navigationTitle("Sileo")
    }
}

struct SileoRuntimeIcon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13)
                .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
            VStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 3).frame(width: 24, height: 9)
                HStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 2).frame(width: 10, height: 10)
                    RoundedRectangle(cornerRadius: 2).frame(width: 10, height: 10)
                }
            }
            .foregroundStyle(.white)
        }
    }
}

struct PackageManagerHeader: View {
    let managerName: String
    let rootMounted: Bool
    let installedCount: Int

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(iconGradient)
                    .frame(width: 58, height: 58)
                if managerName == "Zebra" {
                    VStack(spacing: 3) {
                        ForEach([28, 18, 25, 14], id: \.self) { width in
                            RoundedRectangle(cornerRadius: 2).fill(.white).frame(width: CGFloat(width), height: 4)
                        }
                    }
                } else {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(managerName)
                    .font(.title3.weight(.semibold))
                Text(rootMounted ? "SKYOS Root mounted. \(installedCount) packages installed." : "Jailbreak SKYOS to enable package operations.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 6)
    }

    private var iconGradient: LinearGradient {
        managerName == "Zebra"
            ? LinearGradient(colors: [.black, .gray, .white], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct IPAAnalyzerView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var importingIPA = false
    @State private var status = "Contained IPA Loader is ready."

    var body: some View {
        List {
            Section("Contained IPA Loader") {
                Button("Load IPA File") { importingIPA = true }
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Loaded IPAs are stored as contained SKYOS library items with metadata, icon cache, manifest, and App Tiles. SKYOS identifies wrapper-launchable content separately from native iOS apps that require a supported container runtime.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Section("Loaded IPA Items") {
                ForEach(runtime.state.ipaLibrary) { item in
                    NavigationLink {
                        IPACompatibilityViewer(report: item.report)
                    } label: {
                        HStack(spacing: 12) {
                            if let image = item.iconPath.flatMap(SKYOSImportedIcon.image(from:)) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 42, height: 42)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            } else {
                                Image(systemName: "app.dashed")
                                    .frame(width: 42, height: 42)
                            }
                            VStack(alignment: .leading) {
                                Text(item.displayName)
                                Text(item.report.bundleIdentifier ?? "Bundle ID unavailable")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(item.report.libraryStatus)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(item.report.skyosRuntimeMode)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(item.report.canLaunchInSKYOSWrapper ? .green : .orange)
                            }
                        }
                    }
                    Button("Add App Tile") {
                        status = runtime.addIPATileToHomeScreen(for: item.id)
                    }
                    Button(item.report.canLaunchInSKYOSWrapper ? "Launch SKYOS Wrapper" : "Check Runtime Support") {
                        status = item.report.canLaunchInSKYOSWrapper
                            ? "Launching SKYOS web wrapper for \(item.displayName)."
                            : "\(item.displayName) is loaded, but this build does not expose a compatible native IPA runtime. Use supported external install/container handoff if available."
                    }
                    Button("Install / Open With Supported Installer") {
                        status = "No supported installer detected. Export IPA to your trusted signing or installer tool; SKYOS never asks for Apple ID credentials."
                    }
                }
                if runtime.state.ipaLibrary.isEmpty {
                    Text("No IPA files loaded. Tap Load IPA File to add one to the contained library.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .fileImporter(isPresented: $importingIPA, allowedContentTypes: [.zip, .archive, UTType(filenameExtension: "ipa") ?? .data]) { result in
            switch result {
            case .success(let url):
                status = runtime.inspectIPA(at: url)
            case .failure(let error):
                status = error.localizedDescription
            }
        }
    }
}

struct IPACompatibilityViewer: View {
    let report: IPAInspectionReport

    var body: some View {
        List {
            Section("App") {
                Label(report.displayName ?? report.fileName, systemImage: "app.dashed")
                Text(report.bundleIdentifier ?? "Bundle ID unavailable")
                Text("Status: \(report.libraryStatus)")
                Text("Runtime Mode: \(report.skyosRuntimeMode)")
                Text("Version: \(report.version ?? "Unknown")")
                Text("Build: \(report.buildVersion ?? "Unknown")")
                Text("Minimum iOS: \(report.minimumOSVersion ?? "Unknown")")
                Text("Signing: \(report.signingStatus ?? "Unknown")")
                if report.deviceFamilies.isEmpty == false {
                    Text("Device Families: \(report.deviceFamilies.map(String.init).joined(separator: ", "))")
                }
            }
            Section("Compatibility Report") {
                ForEach(report.cannotRunReasons, id: \.self) { Text($0) }
                Text("If signing or installation is required, use your trusted external tool. SKYOS does not request, collect, or store Apple ID credentials, passwords, or 2FA codes.")
            }
            Section("Generated Wrapper") {
                Text(report.containsWebAssets ? "Web assets detected. A WKWebView compatibility wrapper can present supported HTML/CSS/JS assets." : "No web assets detected. Generated wrapper opens this research report.")
            }
            Section("Extracted Asset References") {
                ForEach(report.iconNames, id: \.self) { Text($0) }
                if report.iconNames.isEmpty {
                    Text("No icon references found.")
                }
            }
            Section("Capabilities") {
                ForEach(report.requiredCapabilities, id: \.self) { Text($0) }
            }
            Section("Entitlement Viewer") {
                ForEach(report.entitlements, id: \.self) { Text($0) }
                if report.entitlements.isEmpty {
                    Text("No entitlement metadata found.")
                }
            }
            Section("Privacy Permission Viewer") {
                ForEach(report.privacyUsageDescriptions, id: \.self) { Text($0) }
                if report.privacyUsageDescriptions.isEmpty {
                    Text("No privacy usage strings found.")
                }
            }
            Section("Mach-O Metadata Viewer") {
                ForEach(report.machOArchitectures, id: \.self) { Text($0) }
                if report.machOArchitectures.isEmpty {
                    Text("No executable architecture metadata found.")
                }
            }
            Section("Embedded Frameworks") {
                ForEach(report.frameworks, id: \.self) { Text($0) }
                if report.frameworks.isEmpty {
                    Text("No embedded frameworks found.")
                }
            }
            Section("URL Scheme Inspector") {
                ForEach(report.urlSchemes, id: \.self) { Text($0) }
                if report.urlSchemes.isEmpty {
                    Text("No URL schemes declared.")
                }
            }
        }
        .navigationTitle("IPA Research")
    }
}

struct HookConsoleView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var target = "Notes"
    @State private var selector = "viewDidAppear:"
    @State private var replacement = "Log demo event"

    var body: some View {
        List {
            Section("Extension Hook Console") {
                Text("Research hooks are disabled in the daily-driver shell unless explicitly opened from diagnostics or a research build.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Hooks target SKYOS apps and SpringBoard inside this environment.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("API: onBoot, onRespring, onLockScreenRender, onSpringBoardRender, onStatusBarRender, onControlCenterRender, onNotificationPosted, onAppLaunch, onAppClose, onFilesystemChange, onPermissionRequest.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                TextField("Target", text: $target)
                TextField("Selector", text: $selector)
                TextField("Replacement", text: $replacement)
                Button("Add Mock Hook") {
                    runtime.addMockHook(targetApp: target, selector: selector, replacementSummary: replacement)
                }
            }
            Section("Extension Hooks") {
                ForEach(runtime.state.hookConsoleEntries) { entry in
                    VStack(alignment: .leading) {
                        Text("\(entry.targetApp) \(entry.selector)")
                        Text(entry.replacementSummary).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Runtime Hook Events") {
                ForEach(runtime.state.hookInvocations) { invocation in
                    VStack(alignment: .leading) {
                        Text("\(invocation.hook.rawValue) -> \(invocation.target)")
                        Text("\(invocation.tweakID): \(invocation.result)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
