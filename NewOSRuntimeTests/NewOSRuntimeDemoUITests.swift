import XCTest

@MainActor
final class SKYOSRuntimeDemoUITests: XCTestCase {
    func testManualDemoFlowScript() throws {
        guard ProcessInfo.processInfo.environment["RUN_SKYOS_UI_DEMOS"] == "1" else {
            throw XCTSkip("Set RUN_SKYOS_UI_DEMOS=1 in a real UI test run with CoreSimulator available.")
        }

        let app = XCUIApplication()
        app.launch()

        let lowerScreen = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
        lowerScreen.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
        app.staticTexts["Settings"].tap()
        app.buttons["chevron.down"].tap()

        app.staticTexts["Services"].tap()
        XCTAssertTrue(app.staticTexts["OpenSSH Server"].exists)
        app.buttons["chevron.down"].tap()

        app.staticTexts["Workspaces"].tap()
        XCTAssertTrue(app.staticTexts["Current Workspace"].exists)
        app.buttons["chevron.down"].tap()

        app.staticTexts["Research"].tap()
        XCTAssertTrue(app.staticTexts["Add Timeline Entry"].exists)
        app.buttons["chevron.down"].tap()

        app.staticTexts["Connections"].tap()
        XCTAssertTrue(app.staticTexts["New Connection"].exists)
        app.buttons["chevron.down"].tap()

        app.staticTexts["Phone"].tap()
        XCTAssertTrue(app.staticTexts["Dialer"].exists)
    }
}
