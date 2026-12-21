import XCTest

final class TaskFlowUITests: XCTestCase {
    @MainActor
    func testNextTaskFollowsTheListIntoTheIsland() {
        let app = XCUIApplication()
        app.launch()
        capture("1-empty")

        let field = app.textFields["Add a task"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        for title in ["Buy milk", "Call the dentist", "Water the plants"] {
            field.typeText(title)
            app.buttons["Add"].tap()
        }
        field.typeText("Pay rent")
        app.buttons["Do next"].tap()
        assertOrder(app, ["Pay rent", "Buy milk", "Call the dentist", "Water the plants"])
        field.typeText("\n") // Closes the keyboard.
        capture("2-list")

        app.buttons["Complete Pay rent"].tap()
        assertOrder(app, ["Buy milk", "Call the dentist", "Water the plants"])
        capture("3-undo")
        app.buttons["Undo"].tap()
        assertOrder(app, ["Pay rent", "Buy milk", "Call the dentist", "Water the plants"])

        // Drag the last task to the top.
        let first = tasks(app).element(boundBy: 0)
        let last = tasks(app).element(boundBy: 3)
        last.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 3,
            thenDragTo: first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)),
            withVelocity: 60,
            thenHoldForDuration: 3
        )
        assertOrder(app, ["Water the plants", "Pay rent", "Buy milk", "Call the dentist"])
        capture("4-reordered")

        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        Thread.sleep(forTimeInterval: 4)
        capture("5-island-compact")

        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        let done = springboard.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        capture("6-island-expanded")
        done.tap()
        // The app is still in the background here, so this shows that Done works without opening it.
        XCTAssertTrue(springboard.staticTexts["Next of 3 tasks"].waitForExistence(timeout: 60))
        capture("7-island-after-done")

        app.activate()
        assertOrder(app, ["Pay rent", "Buy milk", "Call the dentist"])
        capture("8-app-after-done")
    }

    @MainActor
    private func tasks(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "task")
    }

    @MainActor
    private func assertOrder(_ app: XCUIApplication, _ titles: [String], line: UInt = #line) {
        let deadline = Date.now + 15
        var labels: [String] = []
        repeat {
            labels = tasks(app).allElementsBoundByIndex.map(\.label)
            if labels.count == titles.count, zip(labels, titles).allSatisfy({ $0.contains($1) }) { return }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date.now < deadline
        XCTFail("Expected \(titles), found \(labels)", line: line)
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
