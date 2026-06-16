import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RootOSView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var isBooting = true
    @State private var isRecovery = false
    @State private var isDiagnostics = false
    @State private var isSessionExited = false

    var body: some View {
        ZStack {
            if isBooting {
                SKYOSBootView(
                    restoreSession: { bootLastSession() },
                    bootSKYOS: { bootProfile(.iOS15Mode) },
                    bootSafeMode: {
                        runtime.enterSafeMode()
                        bootLastSession()
                    },
                    bootRecovery: {
                        withAnimation {
                            isBooting = false
                            isRecovery = true
                            isDiagnostics = false
                        }
                    },
                    bootDiagnostics: {
                        withAnimation {
                            isBooting = false
                            isRecovery = false
                            isDiagnostics = true
                        }
                    },
                    resetEnvironment: {
                        _ = try? runtime.emergencyReset(preserveBackup: true)
                        bootLastSession()
                    }
                )
            } else if isRecovery {
                RecoveryModeView(exitRecovery: {
                    withAnimation {
                        isRecovery = false
                        isBooting = true
                    }
                })
            } else if isDiagnostics {
                BootDiagnosticsView(exitDiagnostics: {
                    withAnimation {
                        isDiagnostics = false
                        isBooting = true
                    }
                })
            } else if isSessionExited || runtime.exitSessionRequested {
                SKYOSExitedSessionView(
                    bootMenu: {
                        runtime.resumeSessionFromExit()
                        withAnimation {
                            isSessionExited = false
                            isBooting = true
                        }
                    },
                    resumeLockScreen: {
                        runtime.resumeSessionFromExit()
                        withAnimation {
                            isSessionExited = false
                        }
                    }
                )
            } else if let failure = runtime.startupFailure {
                SKYOSStartupErrorView(failure: failure, debugLog: runtime.startupDebugLog)
            } else {
                WallpaperView()
                if !runtime.state.settings.onboardingAccepted {
                    FirstRunSetupView()
                } else if runtime.state.isLocked {
                    LockScreenView()
                } else {
                    HomeScreenView()
                    if let window = runtime.activeWindow {
                        AppWindowView(window: window)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    if runtime.isShowingSwitcher {
                        AppSwitcherView()
                    }
                    if runtime.isShowingControlCenter {
                        ControlCenterView()
                    }
                    if runtime.state.safeModeEnabled {
                        SafeModeBannerView()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if runtime.isRespringing {
                        RespringOverlayView()
                            .transition(.opacity)
                    }
                    if runtime.state.settings.immersiveModeEnabled {
                        SKYOSSessionGestureLayer()
                    }
                    if let report = runtime.activeIPAReport {
                        VStack(spacing: 0) {
                            HStack {
                                Button {
                                    runtime.activeIPAReport = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                }
                                Spacer()
                                Text("IPA Compatibility Viewer").font(.headline)
                                Spacer()
                            }
                            .padding()
                            .background(.thinMaterial)
                            IPACompatibilityViewer(report: report)
                        }
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .padding(.top, 48)
                        .ignoresSafeArea(edges: .bottom)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .preferredColorScheme(runtime.state.settings.isDarkMode ? .dark : .light)
        .onChange(of: runtime.exitSessionRequested) { _, newValue in
            if newValue {
                withAnimation {
                    isSessionExited = true
                    isBooting = false
                    isRecovery = false
                    isDiagnostics = false
                }
            }
        }
    }

    private func bootLastSession() {
        Task {
            await runtime.boot()
            finishBoot()
        }
    }

    private func bootProfile(_ profile: JailbreakProfile) {
        Task {
            await runtime.boot(profile: profile)
            finishBoot()
        }
    }

    private func finishBoot() {
        withAnimation(.easeInOut(duration: 0.45)) {
            isBooting = false
            isRecovery = false
            isDiagnostics = false
            isSessionExited = false
        }
    }
}

struct SKYOSStartupErrorView: View {
    let failure: SKYOSStartupFailure
    let debugLog: String
    @State private var copied = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Label("SKYOS Startup Failed", systemImage: "exclamationmark.triangle.fill")
                        .font(.title2.weight(.semibold))
                    Text(failure.phase.rawValue)
                        .font(.headline)
                    Text(failure.message)
                        .font(.body)
                    Text(debugLog.isEmpty ? failure.log : debugLog)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    Button {
                        UIPasteboard.general.string = debugLog.isEmpty ? failure.log : debugLog
                        copied = true
                    } label: {
                        Label(copied ? "Copied" : "Copy Debug Log", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .foregroundStyle(.white)
                .padding(24)
                .frame(maxWidth: 680, alignment: .leading)
            }
        }
    }
}

struct RespringOverlayView: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView()
                    .tint(.white)
                Text("Respring")
                    .font(.headline)
                Text("Reloading SKYOS SpringBoard")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(.white)
        }
    }
}

struct SafeModeBannerView: View {
    var body: some View {
        VStack {
            HStack {
                Image(systemName: "shield.lefthalf.filled")
                Text("Safe Mode: Runtime Extensions disabled")
                    .font(.caption.weight(.semibold))
                Spacer()
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.yellow.opacity(0.9))
            .foregroundStyle(.black)
            Spacer()
        }
        .ignoresSafeArea(edges: .top)
    }
}

struct SKYOSBootView: View {
    let restoreSession: () -> Void
    let bootSKYOS: () -> Void
    let bootSafeMode: () -> Void
    let bootRecovery: () -> Void
    let bootDiagnostics: () -> Void
    let resetEnvironment: () -> Void
    @State private var showVerbose = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(.white.opacity(0.8), lineWidth: 3)
                        .frame(width: 82, height: 82)
                    Text("S")
                        .font(.system(size: 46, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Text("SKYOS")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Text("Select a SKYOS Image or boot utility.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
                if showVerbose {
                    SKYOSVerboseBootLog()
                }

                VStack(spacing: 10) {
                    BootMenuButton(title: "Restore Last Session", subtitle: "Boot the saved SKYOS Image", systemImage: "play.fill", action: restoreSession)
                    BootMenuButton(title: "Boot SKYOS", subtitle: "Start the modern SKYOS environment", systemImage: "iphone.gen3", action: bootSKYOS)
                    BootMenuButton(title: "Safe Mode", subtitle: "Boot with Runtime Extensions disabled", systemImage: "shield.lefthalf.filled", action: bootSafeMode)
                    BootMenuButton(title: "Recovery", subtitle: "Rollback, reset, or repair the image", systemImage: "cross.case.fill", action: bootRecovery)
                    BootMenuButton(title: "Diagnostics", subtitle: "Inspect boot logs and runtime state", systemImage: "stethoscope", action: bootDiagnostics)
                }
                .padding(.horizontal, 24)

                HStack(spacing: 12) {
                    Button {
                        showVerbose.toggle()
                    } label: {
                        Label(showVerbose ? "Hide Verbose" : "Verbose Boot", systemImage: "terminal")
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)

                    Button(role: .destructive, action: resetEnvironment) {
                        Label("Reset Environment", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
                .font(.caption)

                Spacer()
            }
        }
    }
}

struct BootMenuButton: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.58))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.45))
            }
            .foregroundStyle(.white)
            .padding(14)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct SKYOSVerboseBootLog: View {
    private let lines = [
        "skyosd: loading image manifest",
        "rootfs: mounting SKYOS Filesystem",
        "services: preparing package index",
        "extensions: scanning installed modules",
        "springboard: rebuilding icon cache",
        "session: attaching contained userland"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines, id: \.self) { line in
                Text("[ok] \(line)")
            }
        }
        .font(.system(.caption, design: .monospaced))
        .foregroundStyle(.green)
        .frame(maxWidth: 330, alignment: .leading)
        .padding(12)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct RecoveryModeView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let exitRecovery: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("SKYOS Recovery")
                .font(.largeTitle.weight(.semibold))
            Text("Inspect, rollback, or reset your SKYOS Environment.")
                .foregroundStyle(.secondary)
            Button("Boot SKYOS", action: exitRecovery)
                .buttonStyle(.borderedProminent)
            Button("Emergency Reset SKYOS", role: .destructive) {
                _ = try? runtime.emergencyReset(preserveBackup: true)
                exitRecovery()
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

struct BootDiagnosticsView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let exitDiagnostics: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading) {
                    Text("SKYOS Diagnostics")
                        .font(.largeTitle.weight(.semibold))
                    Text("Boot utilities and runtime state")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Boot Menu", action: exitDiagnostics)
                    .buttonStyle(.bordered)
            }
            List {
                Section("Image") {
                    LabeledContent("Mode", value: "Contained")
                    LabeledContent("Filesystem", value: "App Container")
                    LabeledContent("Services", value: "\(runtime.state.services.count)")
                    LabeledContent("Snapshots", value: "\(runtime.state.saveSlots.count)")
                }
                Section("Recent Events") {
                    ForEach(runtime.state.diagnostics.prefix(8)) { event in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(event.title).font(.headline)
                            Text(event.component).font(.caption).foregroundStyle(.secondary)
                            Text(event.detail).font(.caption)
                        }
                    }
                }
                Section("Recovery") {
                    Button("Boot with Extensions Disabled") {
                        runtime.enterSafeMode()
                        exitDiagnostics()
                    }
                    Button("Repair Package Database") {
                        _ = runtime.repairPackageDatabase()
                    }
                    Button("Rebuild Icon Cache") {
                        _ = runtime.rebuildIconCache()
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

struct SKYOSExitedSessionView: View {
    let bootMenu: () -> Void
    let resumeLockScreen: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "power.circle")
                    .font(.system(size: 62, weight: .light))
                    .foregroundStyle(.white)
                Text("SKYOS Session Ended")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.white)
                Text("The SKYOS image remains saved. Boot it again or return to the lock screen.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                Button("Boot Menu", action: bootMenu)
                    .buttonStyle(.borderedProminent)
                Button("Return to Lock Screen", action: resumeLockScreen)
                    .buttonStyle(.bordered)
                    .tint(.white)
            }
            .padding()
        }
    }
}

struct WallpaperView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime

    var body: some View {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }

    private var colors: [Color] {
        [
            Color(red: 0.03, green: 0.08, blue: 0.16),
            Color(red: 0.12, green: 0.34, blue: 0.72),
            Color(red: 0.42, green: 0.82, blue: 0.96)
        ]
    }
}

struct FakeStatusBar: View {
    @EnvironmentObject private var runtime: SKYOSRuntime

    var body: some View {
        HStack {
            Text(Date().formatted(date: .omitted, time: .shortened))
                .font(.footnote.weight(.semibold))
            if runtime.state.installedTweaks.contains(where: { $0.id.contains("fakecarrier") || $0.id.contains("status") }) {
                Text("SKYOS")
                    .font(.footnote.weight(.semibold))
            }
            Spacer()
            Image(systemName: "wifi")
            Image(systemName: "battery.100")
        }
        .foregroundStyle(.white)
        .shadow(radius: 2)
        .padding(.horizontal)
        .padding(.top, 8)
        .onAppear {
            runtime.invokeHook(.onStatusBarRender, target: "statusbar")
        }
    }
}

enum SKYOSLockScreenInteraction {
    static let instructionText = "Swipe up to Open"
    static let unlockThreshold: CGFloat = 110

    static func shouldUnlock(startY: CGFloat, viewportHeight: CGFloat, translationHeight: CGFloat, predictedEndTranslationHeight: CGFloat) -> Bool {
        guard startY > viewportHeight * 0.48 else { return false }
        return translationHeight <= -unlockThreshold || predictedEndTranslationHeight <= -unlockThreshold * 1.3
    }
}

struct LockScreenView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            VStack {
                FakeStatusBar()
                Spacer()
                Text(Date().formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 68, weight: .thin))
                    .foregroundStyle(.white)
                Text(Date().formatted(date: .complete, time: .omitted))
                    .foregroundStyle(.white.opacity(0.9))
                VStack(spacing: 8) {
                    NotificationSummaryCard(title: "Summary", message: "\(runtime.state.notifications.count) SKYOS notifications")
                    FocusCard(enabled: runtime.state.safeModeEnabled)
                }
                .padding(.top, 18)
                if runtime.state.installedTweaks.contains(where: { $0.id.contains("lockglyph") }) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(.white)
                        .padding(.top, 18)
                }
                Spacer()
                VStack(spacing: 8) {
                    Text(SKYOSLockScreenInteraction.instructionText)
                        .font(.callout.weight(.semibold))
                    Capsule()
                        .fill(.white.opacity(0.75))
                        .frame(width: 132, height: 5)
                }
                .foregroundStyle(.white)
                .padding(.bottom, 36)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .offset(y: dragOffset)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: dragOffset)
            .gesture(unlockGesture(viewport: proxy.size))
        }
        .onAppear {
            runtime.invokeHook(.onLockScreenRender, target: "lockscreen")
        }
    }

    private func unlockGesture(viewport: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard value.startLocation.y > viewport.height * 0.48 else { return }
                dragOffset = min(0, value.translation.height)
            }
            .onEnded { value in
                guard value.startLocation.y > viewport.height * 0.48 else {
                    dragOffset = 0
                    return
                }
                if SKYOSLockScreenInteraction.shouldUnlock(
                    startY: value.startLocation.y,
                    viewportHeight: viewport.height,
                    translationHeight: value.translation.height,
                    predictedEndTranslationHeight: value.predictedEndTranslation.height
                ) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        dragOffset = -viewport.height
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                        runtime.unlock()
                    }
                } else {
                    dragOffset = 0
                }
            }
    }
}

struct WidgetPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2.weight(.semibold))
            Text(value).font(.caption)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 132, alignment: .leading)
        .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct NotificationSummaryCard: View {
    let title: String
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "bell.badge.fill")
            VStack(alignment: .leading) {
                Text(title).font(.caption.weight(.semibold))
                Text(message).font(.caption2)
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 280)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct FocusCard: View {
    let enabled: Bool

    var body: some View {
        HStack {
            Image(systemName: enabled ? "moon.fill" : "circle")
            Text(enabled ? "Safe Mode Focus" : "Personal Focus")
                .font(.caption.weight(.semibold))
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 280)
        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct SKYOSHomeIconMenuState: Identifiable, Equatable {
    let id: SKYOSAppID
    let icon: SKYOSHomeScreenIcon
    let frame: CGRect
}

enum SKYOSHomeScreenMenuLayout {
    static let menuSize = CGSize(width: 226, height: 292)

    static func origin(for iconFrame: CGRect, viewport: CGSize) -> CGPoint {
        let width = menuSize.width
        let height = menuSize.height
        let x = min(max(iconFrame.midX - width / 2, 12), max(12, viewport.width - width - 12))
        let below = iconFrame.maxY + 10
        let y = below + height > viewport.height - 118
            ? max(48, iconFrame.minY - height - 10)
            : max(48, below)
        return CGPoint(x: x, y: y)
    }
}

struct HomeScreenView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var homeScreenLayout = SKYOSHomeScreenLayout.default()
    @State private var isEditingIcons = false
    @State private var draggedIconID: SKYOSAppID?
    @State private var activeIconMenu: SKYOSHomeIconMenuState?
    @State private var iconFrames: [SKYOSAppID: CGRect] = [:]
    @State private var renameIcon: SKYOSHomeScreenIcon?
    @State private var renameIPATile: SKYOSHomeScreenIPATile?
    @State private var openedFolder: SKYOSHomeScreenFolder?
    @State private var selectedIPAItem: SKYOSIPALibraryItem?
    @State private var renameText = ""
    @State private var folderNameText = ""
    @State private var currentPage = 0
    @State private var viewportSize: CGSize = CGSize(width: 390, height: 780)

    var body: some View {
        GeometryReader { proxy in
            let viewport = proxy.size
            let viewportLayout = SKYOSHomeScreenLayoutEngine.layout(for: viewport, itemCount: totalVisibleItems)
            VStack(spacing: 0) {
                FakeStatusBar()
                    .frame(height: viewportLayout.statusBarHeight)
                if isEditingIcons {
                    editBar
                }
                LazyVGrid(columns: columns(for: viewportLayout), spacing: viewportLayout.verticalGap) {
                    homeGridContent
                }
                .frame(maxHeight: viewportLayout.usableGridHeight, alignment: .top)
                .padding(.horizontal, viewportLayout.horizontalPadding)
                .padding(.top, min(metrics.topPadding, 16))
                .clipped()
                .gesture(pageSwipeGesture)
                Spacer(minLength: 4)
                pageDots
                    .padding(.bottom, 8)
                dockView
                    .frame(maxWidth: max(1, viewport.width - 24))
                    .padding(.bottom, min(metrics.dockBottomPadding, 14))
            }
            .frame(width: viewport.width, height: viewport.height)
            .coordinateSpace(name: "homeScreen")
            .clipped()
            .overlay(alignment: .topLeading) {
                if let menu = activeIconMenu {
                    homeIconContextMenu(menu, viewport: viewport)
                        .transition(.scale(scale: 0.94, anchor: .top).combined(with: .opacity))
                        .zIndex(20)
                }
            }
            .onTapGesture {
                activeIconMenu = nil
            }
            .onLongPressGesture(minimumDuration: 0.55) {
                guard activeIconMenu == nil else { return }
                enterEditMode()
            }
            .onAppear {
                viewportSize = viewport
                applyViewportLayout(viewport)
            }
            .onChange(of: viewport) { _, newValue in
                viewportSize = newValue
                applyViewportLayout(newValue)
            }
        }
        .onAppear {
            homeScreenLayout = runtime.loadHomeScreenLayout()
            applyViewportLayout(viewportSize)
            currentPage = min(currentPage, max(pageCount - 1, 0))
            runtime.invokeHook(.onSpringBoardRender, target: "springboard")
            runtime.logUIEvent("Home screen rendered with viewport \(Int(viewportSize.width))x\(Int(viewportSize.height)).")
        }
        .sheet(item: $renameIcon) { icon in
            NavigationStack {
                Form {
                    TextField("App Name", text: $renameText)
                    Text("Custom labels are stored in SKYOS only.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .navigationTitle("Rename \(icon.displayName)")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { renameIcon = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            rename(icon, to: renameText)
                            renameIcon = nil
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .sheet(item: $renameIPATile) { tile in
            NavigationStack {
                Form {
                    TextField("Tile Name", text: $renameText)
                    Text("Custom labels are stored in SKYOS only. This does not rename or install the imported IPA.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .navigationTitle("Rename \(tile.displayName)")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { renameIPATile = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            rename(tile, to: renameText)
                            renameIPATile = nil
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .sheet(item: $selectedIPAItem) { item in
            NavigationStack {
                IPACompatibilityViewer(report: item.report)
                    .navigationTitle(item.displayName)
            }
        }
        .sheet(item: $openedFolder) { folder in
            NavigationStack {
                List {
                    Section("Folder Name") {
                        TextField("Folder Name", text: $folderNameText)
                        Button("Save Name") {
                            homeScreenLayout = SKYOSHomeScreenLayoutEngine.renameFolder(folder.id, to: folderNameText, in: homeScreenLayout)
                            persistHomeScreenLayout()
                        }
                    }
                    Section("Apps") {
                        ForEach(icons(in: folder)) { icon in
                            HStack {
                                Image(systemName: icon.appID.symbolName)
                                Text(icon.effectiveName)
                                Spacer()
                                Button("Move Out") {
                                    moveIconOutOfFolder(icon, folder: folder)
                                }
                            }
                        }
                    }
                }
                .navigationTitle(folder.name)
                .toolbar {
                    Button("Done") { openedFolder = nil }
                }
            }
            .onAppear { folderNameText = folder.name }
            .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder
    private var homeGridContent: some View {
        if runtime.state.settings.desktopMirror.enabled {
            ForEach(activeMirrorItems) { item in
                MirrorDesktopItemView(item: item)
            }
        } else {
            ForEach(visibleHomeIcons) { icon in
                EditableAppIconView(
                    icon: icon,
                    isEditing: isEditingIcons,
                    badgeCount: badgeCount(for: icon.appID),
                    rename: {
                        renameIcon = icon
                        renameText = icon.effectiveName
                    },
                    removeOrHide: { removeOrHide(icon) },
                    createFolder: { createFolder(startingWith: icon) },
                    launch: {
                        if isEditingIcons == false {
                            activeIconMenu = nil
                            runtime.launch(icon.appID)
                        }
                    }
                )
                .background(
                    GeometryReader { iconProxy in
                        Color.clear
                            .onAppear {
                                iconFrames[icon.appID] = iconProxy.frame(in: .named("homeScreen"))
                            }
                            .onChange(of: iconProxy.frame(in: .named("homeScreen"))) { _, newValue in
                                iconFrames[icon.appID] = newValue
                            }
                    }
                )
                .onLongPressGesture(minimumDuration: 0.45) {
                    guard isEditingIcons == false else { return }
                    let frame = iconFrames[icon.appID] ?? .zero
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.88)) {
                        activeIconMenu = SKYOSHomeIconMenuState(id: icon.appID, icon: icon, frame: frame)
                    }
                }
                .onDrag {
                    activeIconMenu = nil
                    if isEditingIcons == false {
                        enterEditMode()
                    }
                    draggedIconID = icon.appID
                    return NSItemProvider(object: icon.appID.rawValue as NSString)
                }
                .onDrop(
                    of: [UTType.text],
                    delegate: HomeIconDropDelegate(
                        target: icon,
                        layout: $homeScreenLayout,
                        draggedIconID: $draggedIconID,
                        isEditing: isEditingIcons,
                        viewport: viewportSize,
                        persist: persistHomeScreenLayout
                    )
                )
            }
            ForEach(visibleIPATiles) { tile in
                ImportedIPAHomeTileView(
                    tile: tile,
                    item: ipaLibraryItem(for: tile),
                    isEditing: isEditingIcons,
                    rename: {
                        renameIPATile = tile
                        renameText = tile.effectiveName
                    },
                    remove: { removeIPATile(tile) },
                    open: {
                        guard isEditingIcons == false else { return }
                        selectedIPAItem = ipaLibraryItem(for: tile)
                    }
                )
                .onLongPressGesture {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                        isEditingIcons = true
                    }
                }
            }
            ForEach(visibleFolders) { folder in
                FolderHomeIconView(folder: folder, icons: icons(in: folder)) {
                    folderNameText = folder.name
                    openedFolder = folder
                }
            }
            ForEach(visibleWidgets) { widget in
                HomeScreenWidgetView(widget: widget, workspaceName: runtime.state.currentWorkspaceName, connectionCount: runtime.activeWorkspaceConnections.count)
            }
        }
    }

    private var editBar: some View {
        HStack {
            Button("Done") {
                exitEditMode()
            }
            .buttonStyle(.borderedProminent)
            Spacer()
            Button("Reset Layout") {
                runtime.resetHomeScreenLayout()
                homeScreenLayout = runtime.loadHomeScreenLayout()
                applyViewportLayout(viewportSize)
            }
            .buttonStyle(.bordered)
            Button("Widgets") {
                showDefaultWidgets()
            }
            .buttonStyle(.bordered)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func homeIconContextMenu(_ menu: SKYOSHomeIconMenuState, viewport: CGSize) -> some View {
        let width = SKYOSHomeScreenMenuLayout.menuSize.width
        let estimatedHeight = SKYOSHomeScreenMenuLayout.menuSize.height
        let origin = SKYOSHomeScreenMenuLayout.origin(for: menu.frame, viewport: viewport)
        return VStack(alignment: .leading, spacing: 2) {
            homeMenuButton("Open", systemImage: "arrow.up.forward.app") {
                activeIconMenu = nil
                runtime.launch(menu.icon.appID)
            }
            homeMenuButton("Rename", systemImage: "pencil") {
                activeIconMenu = nil
                renameIcon = menu.icon
                renameText = menu.icon.effectiveName
            }
            homeMenuButton("Edit Home Screen", systemImage: "apps.iphone") {
                activeIconMenu = nil
                enterEditMode()
            }
            if runtime.state.dockLayout.contains(menu.icon.appID) == false {
                homeMenuButton("Add to Dock", systemImage: "dock.rectangle") {
                    activeIconMenu = nil
                    runtime.moveHomeIconToDock(menu.icon.appID)
                    homeScreenLayout = runtime.loadHomeScreenLayout()
                    applyViewportLayout(viewportSize)
                }
            }
            homeMenuButton(menu.icon.removable ? "Remove App" : "Hide App", systemImage: menu.icon.removable ? "minus.circle" : "eye.slash") {
                activeIconMenu = nil
                removeOrHide(menu.icon)
            }
            homeMenuButton("App Info", systemImage: "info.circle") {
                activeIconMenu = nil
                runtime.pushNotification(title: menu.icon.effectiveName, message: "\(menu.icon.appID.rawValue) is stored inside SKYOS.")
            }
        }
        .font(.callout)
        .padding(.vertical, 8)
        .frame(width: width, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.26), radius: 24, y: 12)
        .position(x: origin.x + width / 2, y: origin.y + estimatedHeight / 2)
    }

    private func homeMenuButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .frame(width: 22)
                Text(title)
                    .lineLimit(1)
                Spacer()
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 14)
            .frame(height: 52)
        }
        .buttonStyle(.plain)
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(pageCount, 1), id: \.self) { page in
                Circle()
                    .fill(page == currentPage ? .white : .white.opacity(0.38))
                    .frame(width: 7, height: 7)
            }
        }
    }

    private var dockView: some View {
        HStack(spacing: min(metrics.dockSpacing, 18)) {
            if runtime.state.settings.desktopMirror.enabled {
                ForEach(activeMirrorDock) { app in
                    MirrorAppIconView(app: app) {
                        runtime.openDesktopMirrorApp(app)
                    }
                    .labelsHidden()
                }
            } else {
                ForEach(runtime.state.dockLayout) { appID in
                    AppIconView(appID: appID) {
                        runtime.launch(appID)
                    }
                    .labelsHidden()
                    .contextMenu {
                        Button("Open") { runtime.launch(appID) }
                        Button("Move to Home Screen") {
                            runtime.moveDockAppToHome(appID)
                            homeScreenLayout = runtime.loadHomeScreenLayout()
                            applyViewportLayout(viewportSize)
                        }
                    }
                    .onDrag {
                        draggedIconID = appID
                        enterEditMode()
                        return NSItemProvider(object: appID.rawValue as NSString)
                    }
                }
            }
        }
        .padding(min(metrics.dockPadding, 12))
        .background(dockMaterial, in: RoundedRectangle(cornerRadius: dockCornerRadius))
        .shadow(color: .black.opacity(metrics.dockShadowOpacity), radius: 18, y: 8)
        .onDrop(of: [UTType.text], isTargeted: nil) { providers in
            guard let appID = draggedIconID else { return false }
            runtime.moveHomeIconToDock(appID)
            homeScreenLayout = runtime.loadHomeScreenLayout()
            applyViewportLayout(viewportSize)
            draggedIconID = nil
            return true
        }
    }

    private var pageSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 36)
            .onEnded { value in
                if value.translation.width < -36 {
                    currentPage = min(currentPage + 1, max(pageCount - 1, 0))
                } else if value.translation.width > 36 {
                    currentPage = max(currentPage - 1, 0)
                }
            }
    }

    private func columns(for layout: SKYOSViewportLayout) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: metrics.columnSpacing), count: layout.columns)
    }

    private var metrics: SKYOSAppearanceMetrics {
        SKYOSAppearanceMetrics(style: runtime.state.settings.appearanceStyle)
    }

    private var activeMirrorItems: [SKYOSMirrorItem] {
        runtime.state.settings.desktopMirror.pages.first?.items ?? []
    }

    private var activeMirrorDock: [SKYOSMirrorApp] {
        runtime.state.settings.desktopMirror.dock.isEmpty
            ? SKYOSState.defaultDockLayout.map { SKYOSMirrorApp(title: $0.displayName, systemApp: $0) }
            : runtime.state.settings.desktopMirror.dock
    }

    private var visibleHomeIcons: [SKYOSHomeScreenIcon] {
        homeScreenLayout.icons
            .filter { $0.hidden == false && $0.folderID == nil && $0.page == currentPage }
            .sorted { lhs, rhs in
                if lhs.page != rhs.page { return lhs.page < rhs.page }
                if lhs.row != rhs.row { return lhs.row < rhs.row }
                return lhs.column < rhs.column
            }
    }

    private var visibleIPATiles: [SKYOSHomeScreenIPATile] {
        homeScreenLayout.ipaTiles
            .filter { $0.hidden == false && $0.page == currentPage }
            .sorted { lhs, rhs in
                if lhs.page != rhs.page { return lhs.page < rhs.page }
                if lhs.row != rhs.row { return lhs.row < rhs.row }
                return lhs.column < rhs.column
            }
    }

    private var visibleFolders: [SKYOSHomeScreenFolder] {
        homeScreenLayout.folders
            .filter { $0.page == currentPage }
            .sorted { lhs, rhs in
                if lhs.row != rhs.row { return lhs.row < rhs.row }
                return lhs.column < rhs.column
            }
    }

    private var visibleWidgets: [SKYOSHomeScreenWidget] {
        homeScreenLayout.widgets
            .filter { $0.hidden == false && $0.page == currentPage }
            .sorted { lhs, rhs in
                if lhs.row != rhs.row { return lhs.row < rhs.row }
                return lhs.column < rhs.column
            }
    }

    private var pageCount: Int {
        let iconPages = homeScreenLayout.icons.filter { !$0.hidden }.map(\.page)
        let tilePages = homeScreenLayout.ipaTiles.filter { !$0.hidden }.map(\.page)
        let widgetPages = homeScreenLayout.widgets.filter { !$0.hidden }.map(\.page)
        return ((iconPages + tilePages + widgetPages).max() ?? 0) + 1
    }

    private var totalVisibleItems: Int {
        homeScreenLayout.icons.filter { !$0.hidden && $0.folderID == nil }.count
            + homeScreenLayout.ipaTiles.filter { !$0.hidden }.count
            + homeScreenLayout.widgets.filter { !$0.hidden }.count
    }

    private func applyViewportLayout(_ viewport: CGSize) {
        let updated = SKYOSHomeScreenLayoutEngine.paginate(homeScreenLayout, viewport: viewport)
        if updated != homeScreenLayout {
            homeScreenLayout = updated
        }
        currentPage = min(currentPage, max(pageCount - 1, 0))
    }

    private func persistHomeScreenLayout() {
        homeScreenLayout = SKYOSHomeScreenLayoutEngine.paginate(homeScreenLayout, viewport: viewportSize)
        runtime.saveHomeScreenLayout(homeScreenLayout)
    }

    private func exitEditMode() {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
            isEditingIcons = false
        }
        persistHomeScreenLayout()
    }

    private func enterEditMode() {
        activeIconMenu = nil
        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
            isEditingIcons = true
        }
        runtime.logUIEvent("Entered home screen edit mode.")
    }

    private func rename(_ icon: SKYOSHomeScreenIcon, to name: String) {
        guard let index = homeScreenLayout.icons.firstIndex(where: { $0.appID == icon.appID }) else { return }
        homeScreenLayout.icons[index].customName = name
        persistHomeScreenLayout()
    }

    private func rename(_ tile: SKYOSHomeScreenIPATile, to name: String) {
        guard let index = homeScreenLayout.ipaTiles.firstIndex(where: { $0.id == tile.id }) else { return }
        homeScreenLayout.ipaTiles[index].customName = name
        persistHomeScreenLayout()
    }

    private func removeOrHide(_ icon: SKYOSHomeScreenIcon) {
        if icon.removable {
            homeScreenLayout.icons.removeAll { $0.appID == icon.appID }
        } else if let index = homeScreenLayout.icons.firstIndex(where: { $0.appID == icon.appID }) {
            homeScreenLayout.icons[index].hidden = true
        }
        persistHomeScreenLayout()
    }

    private func removeIPATile(_ tile: SKYOSHomeScreenIPATile) {
        homeScreenLayout.ipaTiles.removeAll { $0.id == tile.id }
        persistHomeScreenLayout()
    }

    private func ipaLibraryItem(for tile: SKYOSHomeScreenIPATile) -> SKYOSIPALibraryItem? {
        runtime.state.ipaLibrary.first { $0.id == tile.libraryItemID }
    }

    private func createFolder(startingWith icon: SKYOSHomeScreenIcon) {
        guard let second = visibleHomeIcons.first(where: { $0.appID != icon.appID }) else { return }
        homeScreenLayout = SKYOSHomeScreenLayoutEngine.createFolder(with: icon.appID, and: second.appID, named: "Folder", in: homeScreenLayout, viewport: viewportSize)
        persistHomeScreenLayout()
    }

    private func icons(in folder: SKYOSHomeScreenFolder) -> [SKYOSHomeScreenIcon] {
        homeScreenLayout.icons.filter { $0.folderID == folder.id }
    }

    private func moveIconOutOfFolder(_ icon: SKYOSHomeScreenIcon, folder: SKYOSHomeScreenFolder) {
        guard let index = homeScreenLayout.icons.firstIndex(where: { $0.appID == icon.appID }) else { return }
        homeScreenLayout.icons[index].folderID = nil
        if let folderIndex = homeScreenLayout.folders.firstIndex(where: { $0.id == folder.id }) {
            homeScreenLayout.folders[folderIndex].iconIDs.removeAll { $0 == icon.appID }
        }
        homeScreenLayout = SKYOSHomeScreenLayoutEngine.cleanedFolders(in: homeScreenLayout, viewport: viewportSize)
        persistHomeScreenLayout()
    }

    private func showDefaultWidgets() {
        for index in homeScreenLayout.widgets.indices {
            homeScreenLayout.widgets[index].hidden = false
        }
        persistHomeScreenLayout()
    }

    private func badgeCount(for appID: SKYOSAppID) -> Int {
        switch appID {
        case .services, .openSSH:
            runtime.state.openSSHConfiguration.status == .failed ? 1 : 0
        case .settings:
            runtime.state.safeModeEnabled ? 1 : 0
        default:
            0
        }
    }

    private var dockMaterial: some ShapeStyle {
        if runtime.state.installedTweaks.contains(where: { $0.id.contains("classicdock14") }) {
            return AnyShapeStyle(Color.black.opacity(0.35))
        }
        return runtime.state.settings.appearanceStyle == .currentDevice
            ? AnyShapeStyle(.regularMaterial)
            : AnyShapeStyle(.ultraThinMaterial)
    }

    private var dockCornerRadius: CGFloat {
        runtime.state.installedTweaks.contains { $0.id.contains("classicdock14") } ? 14 : metrics.dockCornerRadius
    }
}

struct MirrorDesktopItemView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let item: SKYOSMirrorItem

    var body: some View {
        switch item.kind {
        case .app:
            if let app = item.app {
                MirrorAppIconView(app: app) {
                    runtime.openDesktopMirrorApp(app)
                }
            }
        case .folder:
            MirrorFolderIconView(item: item) {
                runtime.pushNotification(title: item.title, message: "Folder contains \(item.children.count) app mirrors.")
            }
        case .widget:
            MirrorWidgetView(item: item)
        }
    }
}

struct EditableAppIconView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let icon: SKYOSHomeScreenIcon
    let isEditing: Bool
    let badgeCount: Int
    let rename: () -> Void
    let removeOrHide: () -> Void
    let createFolder: () -> Void
    let launch: () -> Void

    var body: some View {
        Button(action: launch) {
            VStack(spacing: 6) {
                ZStack(alignment: .topLeading) {
                    ZStack(alignment: .topTrailing) {
                        SKYOSAppIconRenderer(asset: AppIconAsset.asset(for: icon.appID))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(.white.opacity(0.18), lineWidth: 0.6)
                            )
                        if badgeCount > 0 {
                            Text("\(badgeCount)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(.red, in: Capsule())
                                .offset(x: 8, y: -8)
                        }
                    }
                    if isEditing {
                        Button(action: removeOrHide) {
                            Image(systemName: icon.removable ? "minus.circle.fill" : "eye.slash.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .black.opacity(0.72))
                        }
                        .buttonStyle(.plain)
                        .offset(x: -8, y: -8)
                    }
                }
                .frame(width: metrics.iconSize, height: metrics.iconSize)
                .rotationEffect(isEditing ? .degrees(icon.id.hashValue.isMultiple(of: 2) ? -2 : 2) : .zero)
                .animation(isEditing ? .easeInOut(duration: 0.12).repeatForever(autoreverses: true) : .default, value: isEditing)
                Text(icon.effectiveName)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(radius: 2)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Rename", action: rename)
            Button("Create Folder", action: createFolder)
            Button(icon.removable ? "Remove from SKYOS" : "Hide from Home Screen", role: icon.removable ? .destructive : nil, action: removeOrHide)
            Button("Open", action: launch)
        }
        .accessibilityLabel(icon.effectiveName)
    }

    private var metrics: SKYOSAppearanceMetrics {
        SKYOSAppearanceMetrics(style: runtime.state.settings.appearanceStyle)
    }
}

struct ImportedIPAHomeTileView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let tile: SKYOSHomeScreenIPATile
    let item: SKYOSIPALibraryItem?
    let isEditing: Bool
    let rename: () -> Void
    let remove: () -> Void
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(spacing: 6) {
                ZStack(alignment: .topLeading) {
                    ZStack(alignment: .topTrailing) {
                        iconBody
                        Text("LIB")
                            .font(.system(size: 8, weight: .black))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(.blue, in: Capsule())
                            .offset(x: 8, y: -8)
                    }
                    if isEditing {
                        Button(action: remove) {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .black.opacity(0.72))
                        }
                        .buttonStyle(.plain)
                        .offset(x: -8, y: -8)
                    }
                }
                .frame(width: metrics.iconSize, height: metrics.iconSize)
                .rotationEffect(isEditing ? .degrees(tile.id.uuidString.hashValue.isMultiple(of: 2) ? -2 : 2) : .zero)
                .animation(isEditing ? .easeInOut(duration: 0.12).repeatForever(autoreverses: true) : .default, value: isEditing)
                Text(tile.effectiveName)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(radius: 2)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open Details", action: open)
            Button("Rename", action: rename)
            Button("Remove from SKYOS", role: .destructive, action: remove)
            Button("Install / Open With Supported Installer") {
                runtime.pushNotification(
                    title: "No Supported Installer",
                    message: "SKYOS loaded this IPA into its contained library, but this device does not expose a supported method to install or run it from inside SKYOS."
                )
            }
        }
        .accessibilityLabel("\(tile.effectiveName), Imported to Library")
    }

    @ViewBuilder
    private var iconBody: some View {
        if let image = item?.iconPath.flatMap(SKYOSImportedIcon.image(from:)) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: metrics.iconSize, height: metrics.iconSize)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            SKYOSAppIconRenderer(asset: AppIconAsset.neutral(title: tile.effectiveName))
        }
    }

    private var metrics: SKYOSAppearanceMetrics {
        SKYOSAppearanceMetrics(style: runtime.state.settings.appearanceStyle)
    }
}

struct FolderHomeIconView: View {
    let folder: SKYOSHomeScreenFolder
    let icons: [SKYOSHomeScreenIcon]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 5)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(18), spacing: 4), count: 2), spacing: 4) {
                        ForEach(icons.prefix(4)) { icon in
                            SKYOSAppIconRenderer(asset: AppIconAsset.asset(for: icon.appID))
                                .frame(width: 18, height: 18)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                    }
                }
                .frame(width: 64, height: 64)
                Text(folder.name)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .shadow(radius: 2)
            }
        }
        .buttonStyle(.plain)
    }
}

struct HomeScreenWidgetView: View {
    let widget: SKYOSHomeScreenWidget
    let workspaceName: String
    let connectionCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: symbolName)
                Text(widget.kind.title)
                    .font(.caption.weight(.semibold))
                Spacer()
            }
            Text(value)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.86))
                .lineLimit(2)
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(width: 138, height: 78, alignment: .topLeading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 0.6)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
    }

    private var symbolName: String {
        switch widget.kind {
        case .clock: "clock"
        case .calendar: "calendar"
        case .workspace: "rectangle.3.group"
        case .connectionStatus: "network"
        }
    }

    private var value: String {
        switch widget.kind {
        case .clock:
            Date().formatted(date: .omitted, time: .shortened)
        case .calendar:
            Date().formatted(date: .abbreviated, time: .omitted)
        case .workspace:
            workspaceName
        case .connectionStatus:
            "\(connectionCount) profiles"
        }
    }
}

struct HomeIconDropDelegate: DropDelegate {
    let target: SKYOSHomeScreenIcon
    @Binding var layout: SKYOSHomeScreenLayout
    @Binding var draggedIconID: SKYOSAppID?
    let isEditing: Bool
    let viewport: CGSize
    let persist: () -> Void

    func dropEntered(info: DropInfo) {
        guard isEditing,
              let draggedIconID,
              draggedIconID != target.appID,
              layout.icons.contains(where: { $0.appID == draggedIconID }),
              layout.icons.contains(where: { $0.appID == target.appID }) else { return }
        withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
            layout = SKYOSHomeScreenLayoutEngine.reorderIcon(draggedIconID, before: target.appID, in: layout, viewport: viewport)
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        guard isEditing else { return false }
        draggedIconID = nil
        persist()
        return true
    }
}

struct MirrorAppIconView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let app: SKYOSMirrorApp
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    if let importedImage = app.iconReference.flatMap(SKYOSImportedIcon.image(from:)) {
                        Image(uiImage: importedImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: metrics.iconSize, height: metrics.iconSize)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        SKYOSAppIconRenderer(
                            asset: app.systemApp.map { AppIconAsset.asset(for: $0) } ?? AppIconAsset.neutral(title: app.title)
                        )
                    }
                    if app.badgeCount > 0 {
                        Text("\(app.badgeCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(.red, in: Capsule())
                            .offset(x: 24, y: -24)
                    }
                }
                .frame(width: metrics.iconSize, height: metrics.iconSize)
                Text(app.title)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(.plain)
    }

    private var metrics: SKYOSAppearanceMetrics {
        SKYOSAppearanceMetrics(style: runtime.state.settings.appearanceStyle)
    }
}

struct MirrorFolderIconView: View {
    let item: SKYOSMirrorItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(14), spacing: 4), count: 2), spacing: 4) {
                        ForEach(item.children.prefix(4)) { app in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(app.systemApp == nil ? .blue : .white.opacity(0.76))
                                .frame(width: 14, height: 14)
                        }
                    }
                }
                .frame(width: 64, height: 64)
                Text(item.title)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(.plain)
    }
}

struct MirrorWidgetView: View {
    let item: SKYOSMirrorItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title)
                .font(.caption.weight(.semibold))
            Text(item.widgetKind ?? "Widget")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(width: 142, height: 72)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct SKYOSAppearanceMetrics {
    let style: SKYOSAppearanceStyle

    var columnSpacing: CGFloat { style == .currentDevice ? 20 : 18 }
    var gridSpacing: CGFloat { 26 }
    var horizontalPadding: CGFloat { 20 }
    var topPadding: CGFloat { 34 }
    var dockSpacing: CGFloat { 24 }
    var dockPadding: CGFloat { 16 }
    var dockBottomPadding: CGFloat { 20 }
    var dockCornerRadius: CGFloat { 34 }
    var dockShadowOpacity: Double { 0.22 }
    var iconSize: CGFloat { 64 }
}

struct AppIconView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let appID: SKYOSAppID
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    SKYOSAppIconRenderer(asset: AppIconAsset.asset(for: appID))
                    if badgeCount > 0 {
                        Text("\(badgeCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(.red, in: Capsule())
                            .offset(x: 24, y: -24)
                    }
                }
                .frame(width: metrics.iconSize, height: metrics.iconSize)
                .rotationEffect(runtime.state.installedTweaks.contains { $0.id.contains("cylinder") } ? .degrees(-3) : .zero)
                Text(appID.displayName)
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(.plain)
    }

    private var metrics: SKYOSAppearanceMetrics {
        SKYOSAppearanceMetrics(style: runtime.state.settings.appearanceStyle)
    }

    private var badgeCount: Int {
        switch appID {
        case .services, .openSSH:
            runtime.state.openSSHConfiguration.status == .failed ? 1 : 0
        case .settings:
            runtime.state.safeModeEnabled ? 1 : 0
        default:
            0
        }
    }
}

struct AppIconAsset: Equatable {
    enum IconStyle: String {
        case communication
        case browser
        case camera
        case photos
        case files
        case settings
        case notes
        case calendar
        case maps
        case music
        case terminal
        case packageManager
        case ipaLoader
        case zebra
        case neutral
    }

    var displayName: String
    var bundleLikeID: String
    var iconAssetName: String
    var iconStyle: IconStyle
    var backgroundGradient: [Color]
    var foregroundArtwork: String
    var userImportedIcon: String?
    var fallbackIcon: String
    var sourceSize: CGSize = CGSize(width: 1024, height: 1024)

    static func asset(for appID: SKYOSAppID) -> AppIconAsset {
        switch appID {
        case .phone:
            AppIconAsset(displayName: "Phone", bundleLikeID: "com.liquidsky.skyos.phone", iconAssetName: "skyos-phone-v2", iconStyle: .communication, backgroundGradient: [.green, .mint, .teal], foregroundArtwork: "phone-wave", fallbackIcon: "premium-initial")
        case .messages:
            AppIconAsset(displayName: "Messages", bundleLikeID: "com.liquidsky.skyos.messages", iconAssetName: "skyos-messages-v2", iconStyle: .communication, backgroundGradient: [.green, .mint, .cyan], foregroundArtwork: "chat-bubbles", fallbackIcon: "premium-initial")
        case .mail:
            AppIconAsset(displayName: "Mail", bundleLikeID: "com.liquidsky.skyos.mail", iconAssetName: "skyos-mail-v2", iconStyle: .communication, backgroundGradient: [.blue, .cyan, .white], foregroundArtwork: "envelope-fold", fallbackIcon: "premium-initial")
        case .safari:
            AppIconAsset(displayName: "Safari", bundleLikeID: "com.liquidsky.skyos.safari", iconAssetName: "skyos-safari-v2", iconStyle: .browser, backgroundGradient: [.cyan, .blue, .indigo], foregroundArtwork: "compass", fallbackIcon: "premium-initial")
        case .camera:
            AppIconAsset(displayName: "Camera", bundleLikeID: "com.liquidsky.skyos.camera", iconAssetName: "skyos-camera-v2", iconStyle: .camera, backgroundGradient: [.white, .gray, .black], foregroundArtwork: "lens", fallbackIcon: "premium-initial")
        case .photos:
            AppIconAsset(displayName: "Photos", bundleLikeID: "com.liquidsky.skyos.photos", iconAssetName: "skyos-photos-v2", iconStyle: .photos, backgroundGradient: [.white, .pink.opacity(0.8), .orange.opacity(0.8)], foregroundArtwork: "flower", fallbackIcon: "premium-initial")
        case .files:
            AppIconAsset(displayName: "Files", bundleLikeID: "com.liquidsky.skyos.files", iconAssetName: "skyos-files-v2", iconStyle: .files, backgroundGradient: [.white, .cyan, .blue], foregroundArtwork: "folder-depth", fallbackIcon: "premium-initial")
        case .settings:
            AppIconAsset(displayName: "Settings", bundleLikeID: "com.liquidsky.skyos.settings", iconAssetName: "skyos-settings-v2", iconStyle: .settings, backgroundGradient: [.gray, .white, .black], foregroundArtwork: "precision-gears", fallbackIcon: "premium-initial")
        case .notes:
            AppIconAsset(displayName: "Notes", bundleLikeID: "com.liquidsky.skyos.notes", iconAssetName: "skyos-notes-v2", iconStyle: .notes, backgroundGradient: [.yellow, .white, .orange], foregroundArtwork: "paper-lines", fallbackIcon: "premium-initial")
        case .calendar:
            AppIconAsset(displayName: "Calendar", bundleLikeID: "com.liquidsky.skyos.calendar", iconAssetName: "skyos-calendar-v2", iconStyle: .calendar, backgroundGradient: [.white, .red, .pink], foregroundArtwork: "date-card", fallbackIcon: "premium-initial")
        case .maps:
            AppIconAsset(displayName: "Maps", bundleLikeID: "com.liquidsky.skyos.maps", iconAssetName: "skyos-maps-v2", iconStyle: .maps, backgroundGradient: [.green, .blue, .yellow], foregroundArtwork: "map-routes", fallbackIcon: "premium-initial")
        case .terminal:
            AppIconAsset(displayName: "Terminal", bundleLikeID: "com.liquidsky.skyos.terminal", iconAssetName: "skyos-terminal-v2", iconStyle: .terminal, backgroundGradient: [.black, .gray, .mint], foregroundArtwork: "terminal-glass", fallbackIcon: "premium-initial")
        case .services:
            AppIconAsset(displayName: "Services", bundleLikeID: "com.liquidsky.skyos.services", iconAssetName: "skyos-services-v2", iconStyle: .neutral, backgroundGradient: [.indigo, .blue, .cyan], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .logViewer:
            AppIconAsset(displayName: "Logs", bundleLikeID: "com.liquidsky.skyos.logs", iconAssetName: "skyos-logs-v2", iconStyle: .neutral, backgroundGradient: [.black, .gray, .blue], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .workspaceManager:
            AppIconAsset(displayName: "Workspaces", bundleLikeID: "com.liquidsky.skyos.workspaces", iconAssetName: "skyos-workspaces-v1", iconStyle: .neutral, backgroundGradient: [.blue, .indigo, .cyan], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .researchNotebook:
            AppIconAsset(displayName: "Research", bundleLikeID: "com.liquidsky.skyos.notebook", iconAssetName: "skyos-notebook-v1", iconStyle: .notes, backgroundGradient: [.indigo, .blue, .white], foregroundArtwork: "paper-lines", fallbackIcon: "premium-initial")
        case .evidenceLocker:
            AppIconAsset(displayName: "Evidence", bundleLikeID: "com.liquidsky.skyos.evidence", iconAssetName: "skyos-evidence-v1", iconStyle: .files, backgroundGradient: [.black, .blue, .cyan], foregroundArtwork: "folder-depth", fallbackIcon: "premium-initial")
        case .connectionHub:
            AppIconAsset(displayName: "Connections", bundleLikeID: "com.liquidsky.skyos.connections", iconAssetName: "skyos-connections-v1", iconStyle: .neutral, backgroundGradient: [.cyan, .blue, .mint], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .network:
            AppIconAsset(displayName: "Network", bundleLikeID: "com.liquidsky.skyos.network", iconAssetName: "skyos-network-v2", iconStyle: .neutral, backgroundGradient: [.teal, .cyan, .blue], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .openSSH:
            AppIconAsset(displayName: "OpenSSH", bundleLikeID: "com.liquidsky.skyos.openssh", iconAssetName: "skyos-openssh-v2", iconStyle: .neutral, backgroundGradient: [.green, .black, .gray], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .about:
            AppIconAsset(displayName: "About", bundleLikeID: "com.liquidsky.skyos.about", iconAssetName: "skyos-about-v2", iconStyle: .neutral, backgroundGradient: [.blue, .white, .gray], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
        case .packageManager:
            AppIconAsset(displayName: "Sileo", bundleLikeID: "org.coolstar.sileo.reflected.skyos", iconAssetName: "skyos-sileo-v2", iconStyle: .packageManager, backgroundGradient: [.blue, .indigo, .cyan], foregroundArtwork: "stacked-packages", fallbackIcon: "premium-initial")
        case .ipaLoader:
            AppIconAsset(displayName: "IPA Loader", bundleLikeID: "com.liquidsky.skyos.ipaloader", iconAssetName: "skyos-ipa-loader-v2", iconStyle: .ipaLoader, backgroundGradient: [.mint, .blue, .indigo], foregroundArtwork: "contained-ipa-loader", fallbackIcon: "premium-initial")
        case .zebra:
            AppIconAsset(displayName: "Zebra", bundleLikeID: "xyz.willy.zebra.reflected.skyos", iconAssetName: "skyos-zebra-v2", iconStyle: .zebra, backgroundGradient: [.black, .white, .gray], foregroundArtwork: "zebra-ribbons", fallbackIcon: "premium-initial")
        case .trollStore:
            AppIconAsset(displayName: "Store", bundleLikeID: "com.liquidsky.skyos.store", iconAssetName: "skyos-store-v2", iconStyle: .packageManager, backgroundGradient: [.purple, .blue, .cyan], foregroundArtwork: "store-rings", fallbackIcon: "premium-initial")
        default:
            neutral(title: appID.displayName)
        }
    }

    static func neutral(title: String) -> AppIconAsset {
        AppIconAsset(displayName: title, bundleLikeID: "com.liquidsky.skyos.mirror.\(title.lowercased())", iconAssetName: "skyos-neutral-v2", iconStyle: .neutral, backgroundGradient: [.teal, .blue, .indigo], foregroundArtwork: "initials", fallbackIcon: "premium-initial")
    }
}

struct SKYOSAppIconRenderer: View {
    let asset: AppIconAsset

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: asset.backgroundGradient, startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.white.opacity(0.18))
                .mask(alignment: .top) {
                    LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 30)
                }
            artwork
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
        .frame(width: 64, height: 64)
        .shadow(color: .black.opacity(0.20), radius: 8, x: 0, y: 4)
        .drawingGroup()
    }

    @ViewBuilder
    private var artwork: some View {
        switch asset.iconStyle {
        case .communication:
            communicationArtwork
        case .browser:
            compassArtwork
        case .camera:
            cameraArtwork
        case .photos:
            photosArtwork
        case .files:
            filesArtwork
        case .settings:
            settingsArtwork
        case .notes:
            notesArtwork
        case .calendar:
            calendarArtwork
        case .maps:
            mapsArtwork
        case .music:
            musicArtwork
        case .terminal:
            terminalArtwork
        case .packageManager:
            packageArtwork
        case .ipaLoader:
            ipaLoaderArtwork
        case .zebra:
            zebraArtwork
        case .neutral:
            neutralArtwork
        }
    }

    private var communicationArtwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.white.opacity(0.95))
                .frame(width: 38, height: 28)
                .offset(y: asset.displayName == "Messages" ? 0 : 3)
            if asset.displayName == "Phone" {
                Capsule()
                    .fill(.green)
                    .frame(width: 30, height: 10)
                    .rotationEffect(.degrees(-35))
            } else {
                Circle().fill(.green).frame(width: 7, height: 7).offset(x: -8)
                Circle().fill(.green).frame(width: 7, height: 7)
                Circle().fill(.green).frame(width: 7, height: 7).offset(x: 8)
            }
        }
    }

    private var compassArtwork: some View {
        ZStack {
            Circle().fill(.white).frame(width: 45, height: 45)
            Circle().stroke(.blue.opacity(0.28), lineWidth: 5).frame(width: 36, height: 36)
            Triangle().fill(.red).frame(width: 11, height: 24).offset(y: -5).rotationEffect(.degrees(28))
            Triangle().fill(.blue).frame(width: 11, height: 24).offset(y: 5).rotationEffect(.degrees(208))
        }
    }

    private var cameraArtwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13).fill(.white.opacity(0.88)).frame(width: 44, height: 32)
            Circle().fill(.black.opacity(0.78)).frame(width: 24, height: 24)
            Circle().fill(LinearGradient(colors: [.cyan, .indigo, .black], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 17, height: 17)
            Circle().fill(.white.opacity(0.75)).frame(width: 5, height: 5).offset(x: 6, y: -6)
        }
    }

    private var photosArtwork: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                Capsule()
                    .fill([Color.red, .orange, .yellow, .green, .mint, .cyan, .blue, .purple][index])
                    .frame(width: 12, height: 29)
                    .offset(y: -10)
                    .rotationEffect(.degrees(Double(index) * 45))
            }
            Circle().fill(.white.opacity(0.88)).frame(width: 12, height: 12)
        }
    }

    private var filesArtwork: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7).fill(.white.opacity(0.9)).frame(width: 43, height: 32).offset(y: 5)
            RoundedRectangle(cornerRadius: 5).fill(.blue.opacity(0.95)).frame(width: 22, height: 10).offset(x: 4, y: 1)
            RoundedRectangle(cornerRadius: 7).fill(.cyan.opacity(0.9)).frame(width: 43, height: 27).offset(y: 10)
        }
    }

    private var settingsArtwork: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { index in
                Capsule()
                    .fill(.white.opacity(0.9))
                    .frame(width: 7, height: 23)
                    .offset(y: -16)
                    .rotationEffect(.degrees(Double(index) * 36))
            }
            Circle().fill(.white.opacity(0.92)).frame(width: 31, height: 31)
            Circle().fill(.gray).frame(width: 16, height: 16)
        }
    }

    private var notesArtwork: some View {
        VStack(spacing: 4) {
            Rectangle().fill(.yellow).frame(width: 42, height: 10)
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2).fill(.gray.opacity(0.55)).frame(width: 35, height: 3)
            }
        }
        .padding(6)
        .background(.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 7))
    }

    private var calendarArtwork: some View {
        VStack(spacing: 2) {
            Text("JUN").font(.system(size: 8, weight: .bold)).foregroundStyle(.red)
            Text("11").font(.system(size: 24, weight: .semibold, design: .rounded)).foregroundStyle(.black)
        }
        .frame(width: 42, height: 42)
        .background(.white, in: RoundedRectangle(cornerRadius: 8))
    }

    private var mapsArtwork: some View {
        ZStack {
            Rectangle().fill(.green.opacity(0.8)).frame(width: 48, height: 48).rotationEffect(.degrees(12))
            Path { path in
                path.move(to: CGPoint(x: 10, y: 46))
                path.addCurve(to: CGPoint(x: 54, y: 13), control1: CGPoint(x: 26, y: 18), control2: CGPoint(x: 36, y: 50))
            }
            .stroke(.white, lineWidth: 5)
            Circle().fill(.blue).frame(width: 12, height: 12).offset(x: 11, y: -12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var musicArtwork: some View {
        Text("♪")
            .font(.system(size: 42, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
    }

    private var terminalArtwork: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Circle().fill(.red).frame(width: 5, height: 5)
                Circle().fill(.yellow).frame(width: 5, height: 5)
                Circle().fill(.green).frame(width: 5, height: 5)
            }
            Text("$_")
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(.mint)
        }
        .padding(8)
        .frame(width: 46, height: 38, alignment: .leading)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 8))
    }

    private var packageArtwork: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill([Color.white, .cyan.opacity(0.9), .blue.opacity(0.85)][index])
                    .frame(width: 36, height: 18)
                    .offset(y: CGFloat(index * 9 - 9))
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            }
            Circle().stroke(.white.opacity(0.85), lineWidth: 3).frame(width: 42, height: 42)
        }
    }

    private var ipaLoaderArtwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(.white.opacity(0.92))
                .frame(width: 43, height: 43)
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(.blue.opacity(0.8), lineWidth: 3)
                .frame(width: 28, height: 28)
            Image(systemName: "arrow.down")
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(.blue)
                .offset(y: -1)
            Capsule()
                .fill(.mint)
                .frame(width: 22, height: 4)
                .offset(y: 16)
        }
    }

    private var zebraArtwork: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(.white).frame(width: 44, height: 44)
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(.black)
                    .frame(width: CGFloat([45, 32, 42, 27, 39, 31][index]), height: 5)
                    .rotationEffect(.degrees(-13))
                    .offset(y: CGFloat(index * 7 - 18))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var neutralArtwork: some View {
        Text(String(asset.displayName.prefix(2)).uppercased())
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(10)
            .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

enum SKYOSImportedIcon {
    static func dataURL(from data: Data) -> String {
        "data:image/png;base64,\(data.base64EncodedString())"
    }

    static func image(from reference: String) -> UIImage? {
        if reference.hasPrefix("data:image"),
           let marker = reference.range(of: "base64,") {
            let payload = String(reference[marker.upperBound...])
            guard let data = Data(base64Encoded: payload) else { return nil }
            return UIImage(data: data)
        }
        return UIImage(contentsOfFile: reference)
    }
}

enum SkyOSIconPalette {
    static func colors(for appID: SKYOSAppID, profile: JailbreakProfile, style: SKYOSAppearanceStyle) -> [Color] {
        if style == .currentDevice {
            switch appID {
            case .settings: return [.gray, .white, .black]
            case .files: return [.cyan, .blue, .indigo]
            case .photos: return [.pink, .orange, .yellow, .mint]
            case .camera: return [.black, .gray, .white]
            case .notes: return [.yellow, .white, .orange]
            case .safari: return [.cyan, .blue, .purple]
            case .terminal: return [.black, .mint]
            case .packageManager: return [.blue, .indigo, .cyan]
            case .zebra: return [.black, .white, .gray]
            case .cydia: return [.orange, .brown]
            default: return [.indigo, .blue, .mint]
            }
        }
        let softer = profile == .iOS15Mode
        switch appID {
        case .settings: return softer ? [.gray, .white] : [.gray, .black]
        case .files: return softer ? [.cyan, .blue] : [.blue, .cyan]
        case .photos: return [.pink, .orange, .yellow]
        case .camera: return [.gray, .black]
        case .notes: return [.yellow, .white]
        case .safari: return [.blue, .cyan]
        case .terminal: return [.black, .green]
        case .packageManager: return [.blue, .indigo]
        case .zebra: return [.black, .white, .gray]
        case .cydia: return [.brown, .orange]
        default: return [.indigo, .purple]
        }
    }
}

struct SkyOSIconGlyph: View {
    let appID: SKYOSAppID

    var body: some View {
        ZStack {
            switch appID {
            case .settings:
                Image(systemName: "gearshape.fill").font(.system(size: 30, weight: .semibold))
            case .files:
                Image(systemName: "folder.fill").font(.system(size: 31, weight: .semibold))
            case .photos:
                Image(systemName: "camera.filters").font(.system(size: 31, weight: .semibold))
            case .camera:
                Image(systemName: "camera.aperture").font(.system(size: 31, weight: .semibold))
            case .notes:
                VStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { _ in Capsule().frame(width: 28, height: 3) }
                }
            case .safari:
                Image(systemName: "safari.fill").font(.system(size: 32, weight: .semibold))
            case .terminal:
                Text(">_").font(.system(size: 24, weight: .bold, design: .monospaced))
            case .packageManager:
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4).frame(width: 28, height: 10)
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3).frame(width: 12, height: 12)
                        RoundedRectangle(cornerRadius: 3).frame(width: 12, height: 12)
                    }
                }
            case .zebra:
                VStack(spacing: 3) {
                    ForEach([28, 18, 25, 14, 30], id: \.self) { width in
                        RoundedRectangle(cornerRadius: 2).frame(width: CGFloat(width), height: 4)
                    }
                }
            default:
                Image(systemName: appID.symbolName).font(.system(size: 28, weight: .semibold))
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.22), radius: 1, x: 0, y: 1)
    }
}

struct AppWindowView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let window: SKYOSWindow

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    runtime.suspendActiveWindow()
                } label: {
                    Image(systemName: "chevron.down")
                }
                Spacer()
                Text(window.appID.displayName).font(.headline)
                Spacer()
                Button {
                    runtime.close(window.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
            }
            .padding()
            .background(.thinMaterial)
            BuiltInAppRouter(appID: window.appID)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .padding(.top, 48)
        .ignoresSafeArea(edges: .bottom)
    }
}

struct SKYOSSessionGestureLayer: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var showNotificationCenter = false

    var body: some View {
        ZStack {
            VStack {
                HStack {
                    Button {
                        showNotificationCenter.toggle()
                    } label: {
                        Color.clear.frame(width: 86, height: 42)
                    }
                    .accessibilityLabel("Open SKYOS Notification Center")

                    Spacer()

                    Button {
                        runtime.isShowingControlCenter.toggle()
                    } label: {
                        Color.clear.frame(width: 86, height: 42)
                    }
                    .accessibilityLabel("Open SKYOS Control Center")
                }
                .padding(.top, 4)
                Spacer()
            }
            .allowsHitTesting(runtime.activeWindow == nil && showNotificationCenter == false && runtime.isShowingControlCenter == false && runtime.isShowingSwitcher == false)

            VStack {
                Spacer()
                Button {
                    runtime.suspendActiveWindow()
                    runtime.isShowingSwitcher = false
                    runtime.isShowingControlCenter = false
                } label: {
                    Capsule()
                        .fill(.white.opacity(0.82))
                        .frame(width: 134, height: 5)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                        runtime.isShowingSwitcher.toggle()
                    }
                )
                .accessibilityLabel("SKYOS Home gesture")
            }
            .allowsHitTesting(runtime.activeWindow == nil && showNotificationCenter == false && runtime.isShowingControlCenter == false && runtime.isShowingSwitcher == false)

            if showNotificationCenter {
                SKYOSNotificationCenterView(close: { showNotificationCenter = false })
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Color.clear
                        .frame(height: 84)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 28)
                                .onEnded { value in
                                    guard value.translation.height > 42 else { return }
                                    showNotificationCenter = true
                                }
                        )
                    Color.clear
                        .frame(height: 84)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 28)
                                .onEnded { value in
                                    guard value.translation.height > 42 else { return }
                                    runtime.isShowingControlCenter = true
                                }
                        )
                }
                Spacer()
                Color.clear
                    .frame(height: 84)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 30)
                            .onEnded { value in
                                guard value.translation.height < -60 else { return }
                                runtime.suspendActiveWindow()
                                if abs(value.predictedEndTranslation.height) > 160 {
                                    runtime.isShowingSwitcher = true
                                }
                            }
                    )
            }
            .allowsHitTesting(runtime.activeWindow == nil && showNotificationCenter == false && runtime.isShowingControlCenter == false && runtime.isShowingSwitcher == false)
        }
        .onLongPressGesture(minimumDuration: 2.5) {
            runtime.requestExitSKYOS()
        }
    }
}

struct SKYOSNotificationCenterView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    let close: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Notification Center")
                    .font(.headline)
                Spacer()
                Button("Clear") {
                    runtime.clearNotifications()
                }
                Button("Done", action: close)
            }
            ForEach(runtime.state.notifications.prefix(6)) { notification in
                NotificationSummaryCard(title: notification.title, message: notification.message)
            }
            if runtime.state.notifications.isEmpty {
                Text("No Recent Notifications")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
            }
            Spacer()
        }
        .padding(.top, 56)
        .padding(.horizontal)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.56))
    }
}

struct BuiltInAppRouter: View {
    let appID: SKYOSAppID

    var body: some View {
        switch appID {
        case .settings: SettingsAppView()
        case .notes: NotesAppView()
        case .files: FilesAppView()
        case .photos: PhotosAppView()
        case .safari: SafariLiteAppView()
        case .browser: SafariLiteAppView()
        case .terminal: TerminalAppView()
        case .console: TerminalAppView()
        case .camera: CameraAppView()
        case .contacts: ContactsAppView()
        case .maps: MapsAppView()
        case .phone: PhoneBridgeAppView()
        case .messages: MessagesBridgeAppView()
        case .mail: MailBridgeAppView()
        case .voiceMemos: VoiceMemosAppView()
        case .calendar: CalendarAppView()
        case .notifications: NotificationsAppView()
        case .trollStore, .packageManager, .apt, .dpkg, .repositories, .cydia, .zebra:
            AboutAppView()
        case .openSSH: SKYOSServiceManagerView()
        case .ipaLoader, .ipaAnalyzer: IPAAnalyzerView()
        case .debAnalyzer: DEBAnalyzerView()
        case .plistViewer: ResearchModeView(mode: .plist)
        case .entitlementsViewer: ResearchModeView(mode: .entitlements)
        case .machOMetadata: ResearchModeView(mode: .macho)
        case .urlSchemeInspector: ResearchModeView(mode: .urlSchemes)
        case .filesystemDiff: ResearchModeView(mode: .filesystemDiff)
        case .logViewer: LogViewerAppView()
        case .workspaceManager: WorkspaceManagerAppView()
        case .researchNotebook: ResearchNotebookAppView()
        case .evidenceLocker: EvidenceLockerAppView()
        case .connectionHub: ConnectionHubAppView()
        case .about: AboutAppView()
        case .services: SKYOSServiceManagerView()
        case .sshConsole: TerminalAppView()
        case .network, .vpn, .firewall, .scanner: DeveloperDiagnosticsView()
        case .textEditor: NotesAppView()
        case .downloads, .archiveManager: FilesAppView()
        case .processViewer: DeveloperDiagnosticsView()
        case .payloads: IPAAnalyzerView()
        case .cveWatch, .bugBounty, .reports, .lab: ResearchModeView(mode: .plist)
        case .snapshotManager: SKYOSSnapshotManagerView()
        case .hookConsole: HookConsoleView()
        case .codeRunner: CodeRunnerAppView()
        case .diagnostics: DeveloperDiagnosticsView()
        }
    }
}

struct SafetyBannerView: View {
    var body: some View {
        Text("SKYOS Runtime is contained and does not modify host iOS.")
            .font(.caption.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(Color.yellow.opacity(0.25))
            .foregroundStyle(.primary)
    }
}

struct AppSwitcherView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 18) {
                ForEach(runtime.state.openWindows.sorted { $0.lastActivatedAt > $1.lastActivatedAt }) { window in
                    Button {
                        runtime.activate(window.id)
                    } label: {
                        VStack {
                            Image(systemName: window.appID.symbolName).font(.largeTitle)
                            Text(window.appID.displayName)
                            Text(window.isSuspended ? "Suspended" : "Live")
                                .font(.caption)
                        }
                        .frame(width: 190, height: 260)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                    .gesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { value in
                                if value.translation.height < -50 {
                                    runtime.close(window.id)
                                } else {
                                    runtime.activate(window.id)
                                }
                            }
                    )
                }
            }
            .padding()
        }
        .background(.black.opacity(0.35))
    }
}

struct ControlCenterView: View {
    @EnvironmentObject private var runtime: SKYOSRuntime
    @State private var brightness = 0.72
    @State private var volume = 0.48

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Control Center")
                    .font(.headline)
                Spacer()
                Button("Done") { runtime.isShowingControlCenter = false }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                controlToggle("Wi-Fi", systemImage: "wifi", enabled: true)
                controlToggle("Bluetooth", systemImage: "bolt.horizontal", enabled: false)
                controlToggle("Airplane", systemImage: "airplane", enabled: false)
                Button {
                    var settings = runtime.state.settings
                    settings.isDarkMode.toggle()
                    runtime.updateSettings(settings)
                } label: {
                    controlCard(title: "Focus", value: runtime.state.settings.isDarkMode ? "Dark" : "Personal", systemImage: "moon.fill")
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading) {
                Label("Brightness", systemImage: "sun.max.fill")
                Slider(value: $brightness, in: 0...1)
                Label("Volume", systemImage: "speaker.wave.2.fill")
                Slider(value: $volume, in: 0...1)
            }
            openSSHCard
            Button {
                runtime.launch(.workspaceManager)
                runtime.isShowingControlCenter = false
            } label: {
                Label(runtime.state.currentWorkspaceName, systemImage: "rectangle.3.group")
            }
            .buttonStyle(.bordered)
            Button {
                runtime.launch(.connectionHub)
                runtime.isShowingControlCenter = false
            } label: {
                Label("Connection Hub", systemImage: "point.3.connected.trianglepath.dotted")
            }
            .buttonStyle(.borderedProminent)
            Button("Lock") { runtime.lock() }
        }
        .padding()
        .frame(maxWidth: 340)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .padding(.top, 56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .background(.black.opacity(0.18))
        .onAppear {
            runtime.invokeHook(.onControlCenterRender, target: "controlcenter")
        }
    }

    private func controlToggle(_ title: String, systemImage: String, enabled: Bool) -> some View {
        controlCard(title: title, value: enabled ? "On" : "Off", systemImage: systemImage)
    }

    private func controlCard(title: String, value: String, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.title3)
            Text(title)
                .font(.caption.weight(.semibold))
            Text(value)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var openSSHCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("OpenSSH", systemImage: "terminal")
                Spacer()
                Text(runtime.state.openSSHConfiguration.status.rawValue)
                    .font(.caption.weight(.semibold))
            }
            Text("\(runtime.state.openSSHConfiguration.bindAddress):\(runtime.state.openSSHConfiguration.port)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            HStack {
                Button(runtime.state.openSSHConfiguration.status == .running ? "Stop" : "Start") {
                    if runtime.state.openSSHConfiguration.status == .running,
                       let service = runtime.state.services.first(where: { $0.id.contains("openssh") }) {
                        runtime.stopService(id: service.id)
                    } else {
                        runtime.startOpenSSH()
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("Config") {
                    runtime.launch(.openSSH)
                    runtime.isShowingControlCenter = false
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
