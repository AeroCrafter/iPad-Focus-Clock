import XCTest

@MainActor
final class FocusClockUITests: XCTestCase {
    func testStartAndConfirmEndFocus() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let startButton = app.buttons["start-focus"]
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        startButton.tap()

        let exitButton = app.buttons["end-focus"]
        XCTAssertTrue(exitButton.waitForExistence(timeout: 5))
        exitButton.tap()

        let endSessionButton = app.buttons["end-session"]
        XCTAssertTrue(endSessionButton.waitForExistence(timeout: 5))
        endSessionButton.tap()

        XCTAssertTrue(app.buttons["start-focus"].waitForExistence(timeout: 5))
    }

    func testDashboardPagesAreReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test-reset"]
        app.launch()

        let pages = [
            ("page-history", "History"),
            ("page-analysis", "Analysis"),
            ("page-settings", "Settings")
        ]

        for (identifier, title) in pages {
            let pageButton = app.buttons[identifier]
            XCTAssertTrue(pageButton.waitForExistence(timeout: 5))
            pageButton.tap()
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        }
    }
}
