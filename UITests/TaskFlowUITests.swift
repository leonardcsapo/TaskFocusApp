import XCTest

final class TaskFlowUITests: XCTestCase {
    @MainActor
    func testNextTaskFollowsTheListIntoTheIsland() {
        FirstMoves.make()
        let app = XCUIApplication()
        launchWithEmptyList(app)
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

        // Drag the last task to the top by its handle.
        move(app, from: 3, to: 0, offset: -15, expecting: ["Water the plants", "Pay rent", "Buy milk", "Call the dentist"])
        capture("5-reordered")

        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        Thread.sleep(forTimeInterval: 4)
        capture("6-island-compact")

        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        let done = springboard.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        capture("7-island-expanded")
        done.tap()
        // The app is still in the background here, so this shows that Done works without opening it.
        XCTAssertTrue(springboard.staticTexts["Next of 3 tasks"].waitForExistence(timeout: 60))
        capture("8-island-after-done")

        app.activate()
        assertOrder(app, ["Pay rent", "Buy milk", "Call the dentist"])
        capture("9-app-after-done")

        checkDayView(app)
    }

    @MainActor
    private func checkDayView(_ app: XCUIApplication) {
        app.tabBars.buttons["Day"].tap()
        let blocks = app.buttons.matching(identifier: "block")
        XCTAssertTrue(blocks.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(blocks.count, 3)
        capture("10-day")

        // Tap free time well after the last task.
        let lastBlock = blocks.allElementsBoundByIndex.map(\.frame.maxY).max() ?? 0
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: app.frame.midX, dy: lastBlock + 160))
            .tap()
        XCTAssertTrue(app.navigationBars["New task"].waitForExistence(timeout: 15))
        let title = app.textFields["Task"]
        title.tap()
        title.typeText("Team call")
        capture("11-new-timed-task")
        app.buttons["Save"].tap()
        let call = blocks.matching(NSPredicate(format: "label CONTAINS 'Team call'")).firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        capture("12-timed-task")

        // Hold the block, then drag it one hour up.
        let top = call.frame.minY
        let middle = call.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(
            forDuration: 1,
            thenDragTo: middle.withOffset(CGVector(dx: 0, dy: -88)),
            withVelocity: 100,
            thenHoldForDuration: 1
        )
        let toast = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Team call” set to'")).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        capture("13-dragged")
        XCTAssertEqual(call.frame.minY, top - 88, accuracy: 12)

        app.tabBars.buttons["Tasks"].tap()
        assertOrder(app, ["Pay rent", "Buy milk", "Call the dentist", "Team call"])
        capture("14-list-with-times")

        // Move a task without a set time below the timed one.
        move(app, from: 1, to: 3, offset: 20, expecting: ["Pay rent", "Call the dentist", "Team call", "Buy milk"])
        capture("15-moved-below-timed")

        app.tabBars.buttons["Day"].tap()
        let milk = blocks.matching(NSPredicate(format: "label CONTAINS 'Buy milk'")).firstMatch
        XCTAssertTrue(milk.waitForExistence(timeout: 15))
        // The blocks slide to their new places when the tab opens.
        let deadline = Date.now + 15
        while milk.frame.minY <= call.frame.minY, Date.now < deadline {
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertGreaterThan(milk.frame.minY, call.frame.minY)
        capture("16-day-after-move")
    }
}
