import XCTest

final class IslandUITests: XCTestCase {
    @MainActor
    func testTaskAppearsInIsland() {
        let app = XCUIApplication()
        app.launch()
        capture("1-app")

        app.buttons["Show in the island"].tap()
        XCTAssertTrue(app.buttons["Remove from the island"].waitForExistence(timeout: 10))
        capture("2-app-showing")

        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        Thread.sleep(forTimeInterval: 4)
        capture("3-island-compact")

        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        Thread.sleep(forTimeInterval: 2)
        capture("4-island-expanded")
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
