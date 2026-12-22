import XCTest

/// Moves tasks without a set time around "Call", which has one.
final class MoveUITests: XCTestCase {
    @MainActor
    func testMovingBelowATimedTaskWithReorder() {
        check(usingHandles: true)
    }

    @MainActor
    func testMovingBelowATimedTaskByHolding() {
        check(usingHandles: false)
    }

    @MainActor
    private func check(usingHandles: Bool) {
        let name = usingHandles ? "handles" : "holding"
        // One task goes below the timed one, then the other one too.
        move("Milk,Rent,Call:180", from: 1, to: 2, usingHandles, expecting: ["Milk", "Call", "Rent"], name: "\(name)-second")
        move("Milk,Rent,Call:180", from: 0, to: 2, usingHandles, expecting: ["Rent", "Call", "Milk"], name: "\(name)-first")
        // The timed task has another one below it, and Milk doesn't fit before it.
        move("Milk,Call:20,Rent", from: 0, to: 1, usingHandles, expecting: ["Call", "Milk", "Rent"], name: "\(name)-middle")
    }

    /// GitHub's slow simulator loses about one move in seven, also in a plain list, so
    /// a lost move gets a fresh start of the app and another try.
    @MainActor
    private func move(
        _ list: String, from source: Int, to target: Int, _ usingHandles: Bool,
        expecting titles: [String], name: String, line: UInt = #line
    ) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestTasks", list]
        var found: [String] = []
        for attempt in 1...3 {
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 30))
            if usingHandles { app.buttons["Reorder"].tap() }
            Thread.sleep(forTimeInterval: 2)

            let rows = app.buttons.matching(identifier: "task")
            let x = usingHandles ? app.frame.width - 42 : 200
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: source).frame.midY))
            let end = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: target).frame.midY + 25))
            start.press(forDuration: 1.5, thenDragTo: end, withVelocity: 80, thenHoldForDuration: 1.5)
            Thread.sleep(forTimeInterval: 3)

            found = rows.allElementsBoundByIndex.map { row in
                let label = row.label
                return ["Milk", "Rent", "Call"].first { label.contains($0) } ?? label
            }
            NSLog("MOVE \(name) attempt \(attempt): \(found)")
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "\(name)-\(attempt)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            if found == titles { return }
        }
        XCTFail("Expected \(titles), found \(found)", line: line)
    }
}
