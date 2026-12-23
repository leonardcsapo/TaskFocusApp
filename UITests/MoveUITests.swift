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

    /// The list must not be built again while a finger still holds a task.
    @MainActor
    func testHoldingStillDuringAMove() {
        FirstMoves.make()
        move("Milk,Rent,Call:180", from: 0, to: 2, true, seconds: 5, expecting: ["Rent", "Call", "Milk"], name: "still-handles")
        move("Milk,Rent,Call:180", from: 0, to: 2, false, seconds: 5, expecting: ["Rent", "Call", "Milk"], name: "still-holding")
    }

    /// The order of set times wins, and the list must show that right away.
    @MainActor
    func testTimedTasksGoBackToTimeOrder() {
        FirstMoves.make()
        for usingHandles in [true, false] {
            let name = usingHandles ? "handles" : "holding"
            move("Rent:60,Call:180,Milk", from: 1, to: 2, usingHandles, expecting: ["Milk", "Rent", "Call"], name: "\(name)-timed")
            let message = XCUIApplication().staticTexts["Tasks with a set time stay in time order"]
            XCTAssertTrue(message.exists, "The tasks weren't moved, so this shows nothing")
        }
    }

    @MainActor
    private func check(usingHandles: Bool) {
        FirstMoves.make()
        let name = usingHandles ? "handles" : "holding"
        // One task goes below the timed one, then the other one too.
        move("Milk,Rent,Call:180", from: 1, to: 2, usingHandles, expecting: ["Milk", "Call", "Rent"], name: "\(name)-second")
        move("Milk,Rent,Call:180", from: 0, to: 2, usingHandles, expecting: ["Rent", "Call", "Milk"], name: "\(name)-first")
        // The timed task has another one below it, and Milk doesn't fit before it.
        move("Milk,Call:20,Rent", from: 0, to: 1, usingHandles, expecting: ["Call", "Milk", "Rent"], name: "\(name)-middle")
    }

    /// The finger has to end on a row: a SwiftUI list puts a task back when it is let go
    /// past the first or last row.
    @MainActor
    private func move(
        _ list: String, from source: Int, to target: Int, _ usingHandles: Bool,
        seconds: Double = 1.5, expecting titles: [String], name: String, line: UInt = #line
    ) {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestTasks", list, "-undoSeconds", "30"]
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 30))
        if usingHandles { app.buttons["Reorder"].tap() }
        Thread.sleep(forTimeInterval: 2)

        let rows = app.buttons.matching(identifier: "task")
        let x = usingHandles ? app.frame.width - 42 : 200
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: source).frame.midY))
        let end = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: target).frame.midY + 20))
        start.press(forDuration: 1.5, thenDragTo: end, withVelocity: 80, thenHoldForDuration: seconds)
        Thread.sleep(forTimeInterval: 3)

        let found = rows.allElementsBoundByIndex.map { row in
            let label = row.label
            return ["Milk", "Rent", "Call"].first { label.contains($0) } ?? label
        }
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertEqual(found, titles, line: line)
    }
}
