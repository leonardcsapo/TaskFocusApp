import XCTest

/// On a freshly started simulator, iOS stalls during the first moves and can lose them.
/// In comparisons on GitHub's Macs, the failures were all among the first four moves,
/// whatever the app did and however long the simulator had been running. So the tests
/// make five moves before those that have to land in the right place. These first ones
/// show that the list isn't left broken when a move is lost.
@MainActor
enum FirstMoves {
    private static var areMade = false

    static func make() {
        guard !areMade else { return }
        areMade = true
        for number in 1...5 {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTestTasks", "Milk,Rent,Call,Plants"]
            app.terminate()
            app.launch()
            XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 60))
            app.buttons["Reorder"].tap()
            Thread.sleep(forTimeInterval: 2)

            let rows = app.buttons.matching(identifier: "task")
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let x = app.frame.width - 42
            let start = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: 3).frame.midY))
            let end = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: 0).frame.midY - 15))
            start.press(forDuration: 1, thenDragTo: end, withVelocity: 100, thenHoldForDuration: 1)
            Thread.sleep(forTimeInterval: 6)

            let found = rows.allElementsBoundByIndex
                .map { (label: $0.label, middle: $0.frame.midY) }
                .sorted { $0.middle < $1.middle }
            print("MOVE first \(number): \(found)")
            XCTAssertEqual(found.count, 4)
            for (row, next) in zip(found, found.dropFirst()) {
                XCTAssertEqual(next.middle - row.middle, 75, accuracy: 15, "The list was left broken by move \(number)")
            }
            XCTAssertTrue(found.first?.label.hasPrefix("Next") == true, "The next task isn't at the top after move \(number)")
        }

        // The next test starts with an empty list.
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestTasks", ""]
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["No tasks yet"].waitForExistence(timeout: 30))
    }
}
