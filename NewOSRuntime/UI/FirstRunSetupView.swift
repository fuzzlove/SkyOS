import SwiftUI
import UniformTypeIdentifiers

struct FirstRunSetupView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var wallpaper = "Classic Glass"
    @State private var mirrorMyIPhone = false
    @State private var setupStep = 0
    @State private var mirrorScreenshots: [String] = []
    @State private var isImportingScreenshot = false
    @State private var selectedPermissions: Set<SKYOSPermission> = []
    @State private var selectedMirrors: Set<SKYOSAppID> = []
    @State private var setupStatus = "Default SKYOS starts with a contained daily-driver workspace. Mirror mode is optional and disabled by default."

    private let wallpapers = ["Classic Glass", "Rootless Indigo", "Graphite", "Aqua"]

    var body: some View {
        GeometryReader { proxy in
            let safeWidth = min(max(proxy.size.width - 32, 288), 620)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 18) {
                        Text(setupStep == 0 ? "SKYOS Setup Assistant" : "SKYOS Daily Driver Readiness")
                            .font(.system(size: min(max(proxy.size.width * 0.078, 26), 36), weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .padding(.top, 34)
                        Text(setupStep == 0 ? "Set up a contained daily-driver workspace." : "Review bridge status before entering SKYOS.")
                            .font(.callout)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.86))

                        setupCard
                            .frame(width: safeWidth)
                            .padding(.bottom, 12)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                }
                actionBar
                    .frame(width: safeWidth)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, max(proxy.safeAreaInsets.bottom, 12))
                    .background(.ultraThinMaterial)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .fileImporter(isPresented: $isImportingScreenshot, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                mirrorScreenshots.append(url.lastPathComponent)
            }
        }
    }

    private var setupCard: some View {
        VStack(spacing: 16) {
            if setupStep == 0 {
                setupIntro
            } else {
                readinessChecklist
            }

            Toggle("Mirror My iPhone Style", isOn: $mirrorMyIPhone)
                .font(.headline)

            if mirrorMyIPhone {
                mirrorReferencePanel
            }

            Picker("Wallpaper", selection: $wallpaper) {
                ForEach(wallpapers, id: \.self) { Text($0).tag($0) }
            }

            DisclosureGroup("Real-World Bridges", isExpanded: .constant(setupStep == 1)) {
                VStack(alignment: .leading) {
                    ForEach(setupPermissions, id: \.self) { permission in
                        Toggle(permission.displayName, isOn: Binding(
                            get: { selectedPermissions.contains(permission) },
                            set: { enabled in
                                if enabled { selectedPermissions.insert(permission) } else { selectedPermissions.remove(permission) }
                            }
                        ))
                    }
                }
            }

            if mirrorMyIPhone {
                DisclosureGroup("App Mirrors") {
                    VStack(alignment: .leading) {
                        ForEach(setupMirrors, id: \.self) { app in
                            Toggle(app.displayName, isOn: Binding(
                                get: { selectedMirrors.contains(app) },
                                set: { enabled in
                                    if enabled { selectedMirrors.insert(app) } else { selectedMirrors.remove(app) }
                                }
                            ))
                        }
                    }
                }
            }

            Text(setupStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 0.8)
        )
    }

    private var mirrorReferencePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Upload screenshots of your real home screen pages. SKYOS uses them only as visual references while you recreate your layout.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                isImportingScreenshot = true
            } label: {
                Label("Add Home Screen Screenshot", systemImage: "photo.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SKYOSGlassButtonStyle(prominent: false))
            if mirrorScreenshots.isEmpty {
                Text("No reference screenshots added.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(mirrorScreenshots, id: \.self) { reference in
                    Label(reference, systemImage: "photo")
                        .font(.caption)
                        .lineLimit(1)
                }
            }
        }
    }

    private var actionBar: some View {
        VStack(spacing: 10) {
            Button {
                Task {
                    if setupStep == 0 {
                        setupStep = 1
                        if selectedPermissions.isEmpty {
                            setupStatus = "No bridges selected. You can enable permissions later in Settings."
                        } else {
                            await runPermissionSetup()
                        }
                    } else {
                        await completeSetup()
                    }
                }
            } label: {
                Text(setupStep == 0 ? "Continue" : "Enter SKYOS")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SKYOSGlassButtonStyle(prominent: true))
            Button {
                runtime.skipFirstRunSetup()
            } label: {
                Text("Skip Setup and Enter SKYOS")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SKYOSGlassButtonStyle(prominent: false))
        }
    }

    private var setupPermissions: [SKYOSPermission] {
        [.camera, .microphone, .photos, .contacts, .calendars, .reminders, .location, .bluetooth, .localNetwork, .notifications, .filesystem, .clipboard]
    }

    private var setupIntro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Camera, Photos, Files, Contacts, Calendar, Safari/Web, Notifications, and Location bridges can be enabled for use inside SKYOS.", systemImage: "checkmark.seal")
            Label("Some bridges prompt immediately. Others, including Files, Clipboard, Bluetooth, and Local Network, are completed when their feature is first used.", systemImage: "arrow.triangle.branch")
            Label("SKYOS cannot access SMS databases, iMessage databases, call history, voicemail, SpringBoard layout, other app containers, system files, or private APIs.", systemImage: "lock.shield")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var readinessChecklist: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SKYOS Daily Driver Readiness")
                .font(.headline)
            ForEach(setupPermissions, id: \.self) { permission in
                HStack {
                    Image(systemName: readinessIcon(for: permission))
                        .foregroundStyle(readinessColor(for: permission))
                    Text(permission.displayName)
                    Spacer()
                    Text(runtime.state.permissionLabels[permission]?.rawValue ?? PermissionStatusLabel.notDetermined.rawValue)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var setupMirrors: [SKYOSAppID] {
        [.phone, .messages, .mail, .safari, .photos, .camera, .files, .settings, .terminal, .services, .logViewer, .network, .openSSH, .about]
    }

    @MainActor
    private func runPermissionSetup() async {
        setupStatus = "Requesting selected bridges..."
        for permission in setupPermissions where selectedPermissions.contains(permission) {
            setupStatus = "Requesting \(permission.displayName)..."
            _ = await runtime.requestPermission(permission, for: .settings, purpose: "Enable \(permission.displayName) bridge for SKYOS Daily Driver Mode.")
        }
        runtime.completeDailyDriverSetup(enabledPermissions: Array(selectedPermissions))
        setupStatus = "Setup checklist updated. Denied permissions can be reviewed in Settings > Privacy."
    }

    @MainActor
    private func completeSetup() async {
        runtime.configureMirrorMode(
            enabled: mirrorMyIPhone,
            permissions: Array(selectedPermissions),
            mirroredApps: Array(selectedMirrors),
            referenceScreenshots: mirrorScreenshots
        )
        runtime.completeDailyDriverSetup(enabledPermissions: Array(selectedPermissions))
        runtime.completeFirstRun(profile: .iOS15Mode, wallpaperName: wallpaper, packageManager: "None", appearanceStyle: .currentDevice)
        runtime.unlock()
    }

    private func readinessIcon(for permission: SKYOSPermission) -> String {
        switch runtime.state.permissionLabels[permission] ?? .notDetermined {
        case .granted, .limited: "checkmark.circle.fill"
        case .denied, .restricted: "xmark.circle.fill"
        case .unavailable: "minus.circle.fill"
        case .notDetermined, .demo: "circle"
        }
    }

    private func readinessColor(for permission: SKYOSPermission) -> Color {
        switch runtime.state.permissionLabels[permission] ?? .notDetermined {
        case .granted, .limited: .green
        case .denied, .restricted: .red
        case .unavailable: .secondary
        case .notDetermined, .demo: .orange
        }
    }
}

struct SKYOSGlassButtonStyle: ButtonStyle {
    var prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
            .background(
                ZStack {
                    Capsule(style: .continuous)
                        .fill(prominent ? Color.blue.opacity(0.72) : Color.white.opacity(0.14))
                    Capsule(style: .continuous)
                        .fill(.ultraThinMaterial)
                        .opacity(prominent ? 0.36 : 0.82)
                }
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(.white.opacity(prominent ? 0.34 : 0.2), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(prominent ? 0.22 : 0.12), radius: 14, y: 6)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.82), value: configuration.isPressed)
    }
}
