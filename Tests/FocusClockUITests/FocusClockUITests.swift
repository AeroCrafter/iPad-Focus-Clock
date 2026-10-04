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
}
