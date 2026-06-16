import XCTest
import CoreGraphics
@testable import NewOSRuntime

@MainActor
final class SKYOSRuntimeTests: XCTestCase {
    func testDefaultShellUsesDailyDriverLayout() {
        let state = SKYOSState.fresh()

        XCTAssertEqual(state.dockLayout, [.terminal, .files, .settings, .connectionHub])
        XCTAssertTrue(state.homeLayout.contains(.workspaceManager))
        XCTAssertTrue(state.homeLayout.contains(.researchNotebook))
        XCTAssertTrue(state.homeLayout.contains(.evidenceLocker))
        XCTAssertTrue(state.homeLayout.contains(.connectionHub))
        XCTAssertTrue(state.homeLayout.contains(.settings))
        XCTAssertTrue(state.homeLayout.contains(.files))
        XCTAssertTrue(state.homeLayout.contains(.terminal))
        XCTAssertTrue(state.homeLayout.contains(.services))
        XCTAssertTrue(state.homeLayout.contains(.logViewer))
        XCTAssertTrue(state.homeLayout.contains(.phone))
        XCTAssertTrue(state.homeLayout.contains(.network))
        XCTAssertTrue(state.homeLayout.contains(.openSSH))
        XCTAssertTrue(state.homeLayout.contains(.about))
        XCTAssertFalse(state.homeLayout.contains(.packageManager))
        XCTAssertFalse(state.homeLayout.contains(.trollStore))
        XCTAssertFalse(state.homeLayout.contains(.zebra))
        XCTAssertFalse(state.packageManagersEnabled)
    }

    func testVirtualFilesystemNeverWritesHostFilesystem() throws {
        var fs = SimulatedFileSystem()
        fs.createDirectory("/var/mobile")
        fs.writeFile("/var/mobile/a.txt", contents: "hello")

        XCTAssertEqual(try fs.readFile("/var/mobile/a.txt"), "hello")
        XCTAssertFalse(FileManager.default.fileExists(atPath: "/var/mobile/a.txt"))
    }

    func testStartupCreatesRequiredLogs() async throws {
        let runtime = SKYOSRuntime(store: makeStore())

        await runtime.boot()

        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/startup.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/ui.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/services.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/sshd.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/workspaces.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/notebook.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/evidence.log"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/log/skyos/connections.log"))
    }

    func testDefaultCredentialsUseSkySSHAndRootLoginIsDisabled() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        XCTAssertEqual(runtime.state.userPasswords["mobile"], "skyssh")
        XCTAssertEqual(runtime.state.userPasswords["root"], "skyssh")
        XCTAssertFalse(runtime.state.rootLoginEnabled)
    }

    func testClosingActiveWindowReturnsHome() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        runtime.launch(.terminal)
        let terminalID = runtime.state.activeWindowID
        runtime.launch(.files)
        let filesID = runtime.state.activeWindowID

        XCTAssertNotNil(terminalID)
        XCTAssertNotNil(filesID)
        runtime.close(filesID!)

        XCTAssertNil(runtime.state.activeWindowID)
        XCTAssertFalse(runtime.state.openWindows.contains { $0.id == filesID })
        XCTAssertTrue(runtime.state.openWindows.contains { $0.id == terminalID })
    }

    func testOpenSSHFallsBackToUnsupportedExternalListener() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        runtime.configureOpenSSH(port: 2222, allowLANBind: false)
        runtime.enableOpenSSH()

        XCTAssertTrue(runtime.state.openSSHConfiguration.isEnabled)
        XCTAssertEqual(runtime.state.openSSHConfiguration.status, .unsupported)
        XCTAssertEqual(runtime.openSSHConnectionCommand(), "ssh mobile@127.0.0.1 -p 2222")
        XCTAssertTrue((try? runtime.state.filesystem.readFile("/var/log/skyos/sshd.log"))?.contains("Scope: SKYOS filesystem only") == true)
    }

    func testLockScreenSwipeTextMatchesGestureBehaviorAndUnlockLogs() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        XCTAssertEqual(SKYOSLockScreenInteraction.instructionText, "Swipe up to Open")
        XCTAssertTrue(SKYOSLockScreenInteraction.shouldUnlock(startY: 700, viewportHeight: 800, translationHeight: -120, predictedEndTranslationHeight: -130))
        XCTAssertFalse(SKYOSLockScreenInteraction.shouldUnlock(startY: 220, viewportHeight: 800, translationHeight: -180, predictedEndTranslationHeight: -220))
        XCTAssertFalse(SKYOSLockScreenInteraction.shouldUnlock(startY: 700, viewportHeight: 800, translationHeight: -40, predictedEndTranslationHeight: -60))

        runtime.unlock()

        XCTAssertFalse(runtime.state.isLocked)
        XCTAssertTrue(try runtime.state.filesystem.readFile("/var/log/skyos/ui.log").contains("Unlocked from lock screen."))
    }

    func testOpenSSHConfigValidationStatusTransitionsAndServiceCommands() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        XCTAssertEqual(runtime.state.openSSHConfiguration.port, 22)
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/etc/ssh/sshd_config"))
        XCTAssertTrue(runtime.validateOpenSSHPort(22).isValid)
        XCTAssertFalse(runtime.validateOpenSSHPort(70000).isValid)

        runtime.configureOpenSSH(port: 70000, allowLANBind: false)
        XCTAssertEqual(runtime.state.openSSHConfiguration.status, .failed)
        XCTAssertTrue(try runtime.state.filesystem.readFile("/var/log/skyos/sshd.log").contains("Config rejected"))

        runtime.configureOpenSSH(port: 22, allowLANBind: false)
        XCTAssertEqual(runtime.openSSHConnectionCommand(), "ssh mobile@127.0.0.1 -p 22")

        runtime.startOpenSSH()
        XCTAssertEqual(runtime.state.openSSHConfiguration.status, .unsupported)
        XCTAssertEqual(runtime.state.services.first { $0.id.contains("openssh") }?.status, runtime.state.openSSHConfiguration.status)

        runtime.startOpenSSH()
        XCTAssertTrue(try runtime.state.filesystem.readFile("/var/log/skyos/sshd.log").contains("Duplicate start ignored"))

        let status = runtime.runTerminal(command: "service ssh status")
        XCTAssertTrue(status.contains("OpenSSH Server: \(runtime.state.openSSHConfiguration.status.rawValue)"))
        XCTAssertTrue(runtime.runTerminal(command: "service ssh config").contains("Root login: disabled"))

        runtime.runTerminal(command: "service ssh stop")
        XCTAssertEqual(runtime.state.openSSHConfiguration.status, .stopped)
        XCTAssertTrue(runtime.runTerminal(command: "service ssh restart").contains("External SSH listener unavailable"))
        XCTAssertEqual(runtime.state.openSSHConfiguration.status, .unsupported)
    }

    func testHomeScreenLayoutPersistsAndMenuClampsInsideViewport() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        let viewport = CGSize(width: 320, height: 568)
        let layout = SKYOSHomeScreenLayoutEngine.paginate(runtime.loadHomeScreenLayout(), viewport: viewport)
        let grid = SKYOSHomeScreenLayoutEngine.layout(for: viewport, itemCount: layout.icons.filter { !$0.hidden && $0.folderID == nil }.count)

        XCTAssertLessThanOrEqual(grid.columns * grid.rows, grid.iconsPerPage)
        XCTAssertTrue(layout.icons.allSatisfy { $0.column >= 0 && $0.column < grid.columns })
        XCTAssertTrue(layout.icons.allSatisfy { $0.row >= 0 && $0.row < grid.rows || $0.page > 0 })

        let topLeftMenu = SKYOSHomeScreenMenuLayout.origin(for: CGRect(x: 0, y: 42, width: 68, height: 96), viewport: viewport)
        XCTAssertGreaterThanOrEqual(topLeftMenu.x, 12)
        XCTAssertGreaterThanOrEqual(topLeftMenu.y, 48)
        XCTAssertLessThanOrEqual(topLeftMenu.x + SKYOSHomeScreenMenuLayout.menuSize.width, viewport.width - 12)
        XCTAssertLessThanOrEqual(topLeftMenu.y + SKYOSHomeScreenMenuLayout.menuSize.height, viewport.height)

        var moved = layout
        let first = moved.icons.removeFirst()
        moved.icons.insert(first, at: min(3, moved.icons.count))
        runtime.saveHomeScreenLayout(moved)

        let reloaded = runtime.loadHomeScreenLayout()
        XCTAssertEqual(reloaded.icons.map(\.appID), moved.icons.map(\.appID))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/mobile/Library/SKYOS/HomeScreen/layout.json"))
    }

    func testHomeScreenFolderDockWidgetAndReorderModel() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        let viewport = CGSize(width: 390, height: 780)
        var layout = runtime.loadHomeScreenLayout()
        layout = SKYOSHomeScreenLayoutEngine.reorderIcon(.files, before: .terminal, in: layout, viewport: viewport)
        XCTAssertLessThan(
            try XCTUnwrap(layout.icons.firstIndex { $0.appID == .files }),
            try XCTUnwrap(layout.icons.firstIndex { $0.appID == .terminal })
        )

        layout = SKYOSHomeScreenLayoutEngine.createFolder(with: .terminal, and: .files, named: "Ops", in: layout, viewport: viewport)
        let folder = try XCTUnwrap(layout.folders.first)
        XCTAssertEqual(folder.name, "Ops")
        XCTAssertEqual(layout.icons.filter { $0.folderID == folder.id }.count, 2)

        layout = SKYOSHomeScreenLayoutEngine.renameFolder(folder.id, to: "Research Ops", in: layout)
        XCTAssertEqual(layout.folders.first?.name, "Research Ops")

        runtime.saveHomeScreenLayout(layout)
        runtime.moveHomeIconToDock(.workspaceManager)
        XCTAssertTrue(runtime.state.dockLayout.contains(.workspaceManager))
        XCTAssertTrue(runtime.loadHomeScreenLayout().icons.first { $0.appID == .workspaceManager }?.hidden == true)

        runtime.moveDockAppToHome(.workspaceManager)
        XCTAssertFalse(runtime.state.dockLayout.contains(.workspaceManager))
        XCTAssertTrue(runtime.loadHomeScreenLayout().icons.first { $0.appID == .workspaceManager }?.hidden == false)

        var widgetLayout = runtime.loadHomeScreenLayout()
        for index in widgetLayout.widgets.indices {
            widgetLayout.widgets[index].hidden = false
        }
        widgetLayout = SKYOSHomeScreenLayoutEngine.paginate(widgetLayout, viewport: viewport)
        XCTAssertFalse(widgetLayout.widgets.isEmpty)
        XCTAssertTrue(widgetLayout.widgets.allSatisfy { $0.column >= 0 && $0.row >= 0 })
    }

    func testNotificationCenterStatePersistsAndClears() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        runtime.pushNotification(title: "SSH", message: "Started")
        XCTAssertTrue(runtime.state.notifications.contains { $0.title == "SSH" })

        runtime.clearNotifications()
        XCTAssertTrue(runtime.state.notifications.isEmpty)
    }

    func testAppSwitcherRecentResumeAndCloseState() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        runtime.launch(.terminal)
        let terminal = try XCTUnwrap(runtime.activeWindow?.id)
        runtime.launch(.files)
        let files = try XCTUnwrap(runtime.activeWindow?.id)

        XCTAssertEqual(runtime.state.openWindows.count, 2)
        runtime.activate(terminal)
        XCTAssertEqual(runtime.activeWindow?.appID, .terminal)
        runtime.close(files)
        XCTAssertFalse(runtime.state.openWindows.contains { $0.appID == .files })
    }

    func testTerminalAcceptedCommandSetAndRecursiveRmConfirmation() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        XCTAssertEqual(runtime.runTerminal(command: "whoami"), "mobile")
        XCTAssertEqual(runtime.runTerminal(command: "mkdir /tmpdir"), "")
        XCTAssertEqual(runtime.runTerminal(command: "touch /tmpdir/a.txt"), "")
        XCTAssertTrue(runtime.runTerminal(command: "rm -r /tmpdir").contains("--confirm"))
        XCTAssertEqual(runtime.runTerminal(command: "rm -r --confirm /tmpdir"), "")
        XCTAssertTrue(runtime.runTerminal(command: "apt update").contains("command not found"))
    }

    func testShellProvidesBashStyleAndNetworkToolCommands() async {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        XCTAssertEqual(runtime.terminalPrompt, "mobile@skyos:~$")
        XCTAssertTrue(runtime.runTerminal(command: "printf hello").contains("hello"))
        XCTAssertTrue(runtime.runTerminal(command: "ifconfig").contains("sky0"))
        XCTAssertTrue(runtime.runTerminal(command: "ping example.com").contains("2 packets transmitted"))
        XCTAssertTrue(runtime.runTerminal(command: "curl https://example.com").contains("SKYOS virtual HTTP response"))
        XCTAssertTrue(runtime.runTerminal(command: "ssh mobile@127.0.0.1").contains("SKYOS SSH client wrapper"))
    }

    func testPhoneCallHistoryIsLocalOnly() {
        let runtime = SKYOSRuntime(store: makeStore())

        runtime.recordPhoneCall(number: "+15551234567", status: "Handoff requested")

        XCTAssertEqual(runtime.state.callHistory.first?.number, "+15551234567")
        XCTAssertEqual(runtime.state.callHistory.first?.status, "Handoff requested")
    }

    func testWorkspaceCreateSwitchSnapshotRestoreDuplicateAndExport() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        runtime.createWorkspace(named: "Client Lab")
        XCTAssertEqual(runtime.state.currentWorkspaceName, "Client Lab")

        runtime.saveHomeScreenLayout(
            SKYOSHomeScreenLayout(
                icons: SKYOSHomeScreenIcon.defaultLayout(from: [.terminal, .files, .settings, .connectionHub]),
                ipaTiles: [],
                folders: [],
                updatedAt: Date()
            )
        )
        let profile = SKYOSConnectionProfile(kind: .ssh, name: "Lab SSH", host: "10.0.0.2", port: 2222, username: "mobile", authType: .password, workspaceName: "Client Lab", url: nil, tags: ["lab"], notes: "", lastConnectedAt: nil)
        let saved = runtime.addConnectionProfile(profile)
        let researchCase = runtime.createResearchCase(title: "Case A")
        _ = runtime.addTimelineEntry(caseID: researchCase.id, type: .note, title: "Note", body: "body")
        let snapshot = try XCTUnwrap(runtime.snapshotCurrentWorkspace(notes: "baseline"))

        runtime.switchWorkspace(named: "Research")
        XCTAssertNotEqual(runtime.state.currentWorkspaceName, "Client Lab")

        runtime.restoreWorkspaceSnapshot(snapshot.id)
        XCTAssertEqual(runtime.state.currentWorkspaceName, "Client Lab")
        XCTAssertEqual(runtime.state.homeLayout, [.terminal, .files, .settings, .connectionHub])
        XCTAssertTrue(runtime.state.connectionProfiles.contains { $0.id == saved.id })

        runtime.duplicateWorkspace(try XCTUnwrap(runtime.activeWorkspace?.id))
        XCTAssertTrue(runtime.state.workspaces.contains { $0.name.contains("Copy") })

        let exportPath = runtime.exportWorkspace("Client Lab")
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportPath))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile("/var/mobile/Library/SKYOS/Workspaces/Client Lab/workspace.json"))
    }

    func testResearchNotebookEvidenceAndCaseBundle() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        let researchCase = runtime.createResearchCase(title: "Incident")
        _ = runtime.addTimelineEntry(caseID: researchCase.id, type: .note, title: "Observation", body: "Initial finding", tags: ["triage"])
        runtime.saveTerminalOutputToNotebook(caseID: researchCase.id, command: "ifconfig", output: "sky0 inet 10.0.2.15")
        let evidence = runtime.attachEvidence(caseID: researchCase.id, fileName: "artifact.log", contents: "secret-free artifact", comments: "Imported from lab")

        XCTAssertEqual(evidence.sha256, SkyOSDataManager.hash("secret-free artifact"))
        XCTAssertNoThrow(try runtime.state.filesystem.readFile(evidence.storagePath))
        XCTAssertTrue(try runtime.state.filesystem.readFile("/var/mobile/Library/SKYOS/Workspaces/Research/evidence/evidence_index.json").contains("artifact.log"))

        let bundle = try XCTUnwrap(runtime.exportCaseBundle(caseID: researchCase.id))
        XCTAssertTrue(FileManager.default.fileExists(atPath: bundle))
        let data = try Data(contentsOf: URL(fileURLWithPath: bundle))
        XCTAssertEqual(data.prefix(2), Data([0x50, 0x4b]))
        let archiveText = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(archiveText.contains("notes.md"))
        XCTAssertTrue(archiveText.contains("evidence_index.json"))
        XCTAssertTrue(archiveText.contains("hashes.txt"))
        XCTAssertTrue(archiveText.contains("timeline.json"))
        XCTAssertTrue(archiveText.contains("evidence/artifact.log"))
    }

    func testConnectionHubProfilesAreWorkspaceSpecificAndLogsRedactSecrets() async throws {
        let runtime = SKYOSRuntime(store: makeStore())
        await runtime.boot()

        let ssh = runtime.addConnectionProfile(
            SKYOSConnectionProfile(kind: .ssh, name: "Prod SSH", host: "prod.example", port: 22, username: "mobile", authType: .password, workspaceName: "Research", url: nil, tags: ["prod"], notes: "password=do-not-log", lastConnectedAt: nil)
        )
        let web = runtime.addConnectionProfile(
            SKYOSConnectionProfile(kind: .web, name: "Docs", host: "https://example.com", port: nil, username: "", authType: .password, workspaceName: "Research", url: "https://example.com", tags: ["docs"], notes: "", lastConnectedAt: nil)
        )

        XCTAssertTrue(runtime.testConnection(ssh.id).contains("SSH profile ready"))
        XCTAssertEqual(runtime.connectionURLString(for: ssh), "ssh://mobile@prod.example:22")
        XCTAssertTrue(runtime.openConnection(web.id).contains("Open Web profile"))
        XCTAssertEqual(runtime.connectionURLString(for: web), "https://example.com")

        let vnc = runtime.addConnectionProfile(
            SKYOSConnectionProfile(kind: .vnc, name: "Lab VNC", host: "192.0.2.10", port: 5900, username: "user", authType: .password, workspaceName: "Research", url: nil, tags: ["lab"], notes: "", lastConnectedAt: nil)
        )
        let rdp = runtime.addConnectionProfile(
            SKYOSConnectionProfile(kind: .rdp, name: "Lab RDP", host: "192.0.2.20", port: 3389, username: "user", authType: .password, workspaceName: "Research", url: nil, tags: ["lab"], notes: "", lastConnectedAt: nil)
        )
        XCTAssertEqual(runtime.connectionURLString(for: vnc), "vnc://192.0.2.10:5900")
        XCTAssertEqual(runtime.connectionURLString(for: rdp), "rdp://full%20address=s:192.0.2.20:3389")
        let researchCase = runtime.createResearchCase(title: "Connection Notes")
        runtime.saveConnectionLogToNotebook(connectionID: ssh.id, caseID: researchCase.id)
        let log = try runtime.state.filesystem.readFile("/var/log/skyos/connections.log")
        XCTAssertFalse(log.contains("do-not-log"))

        runtime.createWorkspace(named: "Travel Ops")
        XCTAssertTrue(runtime.activeWorkspaceConnections.isEmpty)
        runtime.switchWorkspace(named: "Research")
        XCTAssertEqual(runtime.activeWorkspaceConnections.count, 4)
    }

    private func makeStore() -> SKYOSPersistenceStore {
        SKYOSPersistenceStore(
            url: FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathComponent("state.json")
        )
    }
}
