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

    /// Moves a task by its handle. The finger has to end on a row, or the task goes back.
    /// GitHub's slow simulators can lose a move at any time: the row follows the finger, but
    /// the list makes no room for it. A move that changed nothing is made again, up to
    /// three times. One that the app gets wrong every time still fails.
    @MainActor
    func move(
        _ app: XCUIApplication, from source: Int, to target: Int, offset: CGFloat,
        expecting titles: [String], line: UInt = #line
    ) {
        app.buttons["Reorder"].tap()
        Thread.sleep(forTimeInterval: 2)
        let before = order(app, of: titles)
        for attempt in 1...3 {
            waitForEndOfMinute()
            handle(app, at: source).press(
                forDuration: 1,
                thenDragTo: handle(app, at: target).withOffset(CGVector(dx: 0, dy: offset)),
                withVelocity: 100,
                thenHoldForDuration: 1
            )
            Thread.sleep(forTimeInterval: 4)
            guard order(app, of: titles) == before, !setTimeMessage(app).exists else { break }
            print("MOVE lost, attempt \(attempt)")
        }
        assertOrder(app, titles, line: line)
        app.buttons["Done"].tap()
    }

    /// The titles in the order on screen.
    @MainActor
    func order(_ app: XCUIApplication, of titles: [String]) -> [String] {
        tasks(app).allElementsBoundByIndex.map { row in
            let label = row.label
            return titles.first { label.contains($0) } ?? label
        }
    }

    /// Types a name and waits until all of it has arrived. On a busy simulator, the letters can
    /// come after the next tap, or not at all, and then the app saves only a part of the name.
    @MainActor
    func enter(_ text: String, in field: XCUIElement, line: UInt = #line) {
        // Some fields can only be found by their placeholder, which is gone once they have text.
        let app = XCUIApplication()
        let filled = app.textFields.matching(NSPredicate(format: "value == %@", text)).firstMatch
        field.typeText(text)
        for attempt in 1...3 {
            if filled.waitForExistence(timeout: 20) { return }
            print("LETTERS lost, attempt \(attempt)")
            // Typing in the app goes to the field with the cursor.
            app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: text.count) + text)
        }
        if filled.waitForExistence(timeout: 20) { return }
        XCTFail("The field never showed \(text)", line: line)
    }

    /// Shows when the app puts tasks back in time order after a move.
    @MainActor
    func setTimeMessage(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["Tasks with a set time stay in time order"]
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

    /// Taps Done in the open island. On a busy Mac, the simulator can lose the tap: the island
    /// and the app's list stay as they were. Then it is tapped again, up to three times. A
    /// second tap for the same task does nothing in the app, so this can't finish two.
    @MainActor
    func tapDone(_ springboard: XCUIApplication, expecting text: String, line: UInt = #line) {
        let result = springboard.staticTexts[text]
        for attempt in 1...3 {
            let done = springboard.buttons["Done"]
            guard done.waitForExistence(timeout: 10) else { break }
            done.tap()
            if result.waitForExistence(timeout: 40) { return }
            print("TAP lost, attempt \(attempt)")
        }
        XCTAssertTrue(result.exists, "The island doesn't show “\(text)” after Done", line: line)
    }

    @MainActor
    func assertOrder(_ app: XCUIApplication, _ titles: [String], line: UInt = #line) {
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
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
