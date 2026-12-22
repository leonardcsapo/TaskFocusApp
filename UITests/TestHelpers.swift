import XCTest

extension XCTestCase {
    @MainActor
    func launchWithEmptyList(_ app: XCUIApplication) {
        app.launchEnvironment["TZ"] = Self.timeZoneInMidMorning
        app.launchArguments += ["-undoSeconds", "30", "-listName", "test-\(UUID().uuidString)"]
        app.launch()
    }

    /// The app sees a time between 10:00 and 11:00, so the tasks always fit in the day.
    static var timeZoneInMidMorning: String {
        let hour = Int(Date.now.timeIntervalSince1970 / 3600) % 24
        let offset = hour > 22 ? 34 - hour : 10 - hour
        // In these names, the sign is the opposite of the usual one.
        return offset > 0 ? "Etc/GMT-\(offset)" : "Etc/GMT+\(-offset)"
    }

    @MainActor
    func tasks(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "task")
    }

    /// Moves a task by its handle. GitHub's slow simulator loses about one move in five,
    /// also in a plain list, so a lost move gets a fresh start of the app and another try.
    @MainActor
    func move(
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
    func waitForEndOfMinute() {
        let second = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        Thread.sleep(forTimeInterval: second <= 56 ? 56 - second : 116 - second)
    }

    /// The drag handle at the right edge of a task's row.
    @MainActor
    func handle(_ app: XCUIApplication, at index: Int) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: app.frame.width - 42,
            dy: tasks(app).element(boundBy: index).frame.midY
        ))
    }

    func matches(_ labels: [String], _ titles: [String]) -> Bool {
        labels.count == titles.count && zip(labels, titles).allSatisfy { $0.contains($1) }
    }

    @MainActor
    func hasOrder(_ app: XCUIApplication, _ titles: [String]) -> Bool {
        matches(tasks(app).allElementsBoundByIndex.map(\.label), titles)
    }

    @MainActor
    func assertOrder(_ app: XCUIApplication, _ titles: [String], line: UInt = #line) {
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
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
