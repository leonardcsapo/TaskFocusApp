import XCTest

final class TaskFlowUITests: XCTestCase {
    @MainActor
    func testNextTaskFollowsTheListIntoTheIsland() {
        let app = XCUIApplication()
        app.launchEnvironment["TZ"] = Self.timeZoneInMidMorning
        app.launchArguments += ["-undoSeconds", "30"]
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

        // Drag the last task to the top by its handle.
        move(app, from: 3, to: 0, offset: -45, expecting: ["Water the plants", "Pay rent", "Buy milk", "Call the dentist"])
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
        app.typeText("Team call")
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
        move(app, from: 1, to: 3, offset: 45, expecting: ["Pay rent", "Call the dentist", "Team call", "Buy milk"])
        capture("15-moved-below-timed")

        app.tabBars.buttons["Day"].tap()
        let milk = blocks.matching(NSPredicate(format: "label CONTAINS 'Buy milk'")).firstMatch
        XCTAssertTrue(milk.waitForExistence(timeout: 15))
        XCTAssertGreaterThan(milk.frame.minY, call.frame.minY)
        capture("16-day-after-move")
    }

    /// The app sees a time between 10:00 and 11:00, so the tasks always fit in the day.
    private static var timeZoneInMidMorning: String {
        let hour = Int(Date.now.timeIntervalSince1970 / 3600) % 24
        let offset = hour > 22 ? 34 - hour : 10 - hour
        // In these names, the sign is the opposite of the usual one.
        return offset > 0 ? "Etc/GMT-\(offset)" : "Etc/GMT+\(-offset)"
    }

    @MainActor
    private func tasks(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "task")
    }

    /// Moves a task by its handle. GitHub's slow simulator loses about one move in five,
    /// also in a plain list, so a lost move gets a fresh start of the app and another try.
    @MainActor
    private func move(
        _ app: XCUIApplication, from source: Int, to target: Int, offset: CGFloat,
        expecting titles: [String], line: UInt = #line
    ) {
        for attempt in 1...3 {
            app.buttons["Reorder"].tap()
            Thread.sleep(forTimeInterval: 2)
            waitForEndOfMinute()
            handle(app, at: source).press(
                forDuration: 1,
                thenDragTo: handle(app, at: target).withOffset(CGVector(dx: 0, dy: offset)),
                withVelocity: 100,
                thenHoldForDuration: 1
            )
            Thread.sleep(forTimeInterval: 2)
            if attempt == 3 || hasOrder(app, titles) { break }
            NSLog("Move attempt \(attempt) was lost")
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 20))
        }
        assertOrder(app, titles, line: line)
        app.buttons["Done"].tap()
    }

    /// The planned times are updated every minute, which must not disturb a move.
    @MainActor
    private func waitForEndOfMinute() {
        let second = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        Thread.sleep(forTimeInterval: second <= 56 ? 56 - second : 116 - second)
    }

    /// The drag handle at the right edge of a task's row.
    @MainActor
    private func handle(_ app: XCUIApplication, at index: Int) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: app.frame.width - 42,
            dy: tasks(app).element(boundBy: index).frame.midY
        ))
    }

    private func matches(_ labels: [String], _ titles: [String]) -> Bool {
        labels.count == titles.count && zip(labels, titles).allSatisfy { $0.contains($1) }
    }

    @MainActor
    private func hasOrder(_ app: XCUIApplication, _ titles: [String]) -> Bool {
        matches(tasks(app).allElementsBoundByIndex.map(\.label), titles)
    }

    @MainActor
    private func assertOrder(_ app: XCUIApplication, _ titles: [String], line: UInt = #line) {
        let deadline = Date.now + 15
        var labels: [String] = []
        repeat {
            labels = tasks(app).allElementsBoundByIndex.map(\.label)
            if matches(labels, titles) { return }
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
