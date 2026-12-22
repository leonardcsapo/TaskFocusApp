import XCTest

final class DragLab: XCTestCase {
    @MainActor
    func testVariants() {
        let app = XCUIApplication()
        app.launch()
        let field = app.textFields["Add a task"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        for title in ["AAA", "BBB", "CCC", "DDD"] {
            field.typeText(title)
            app.buttons["Add"].tap()
        }
        app.terminate()

        for round in 1...3 {
            for variant in ["0", "1", "2", "3", "4", "123"] {
                app.launchArguments = ["-lab", variant]
                app.launch()
                XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 20))
                app.buttons["Reorder"].tap()
                Thread.sleep(forTimeInterval: 2)
                let before = order(app)
                let rows = app.buttons.matching(identifier: "task")
                let x = app.frame.width - 42
                let from = rows.element(boundBy: 3).frame.midY
                let to = rows.element(boundBy: 0).frame.midY - 45
                let origin = app.coordinate(withNormalizedOffset: .zero)
                origin.withOffset(CGVector(dx: x, dy: from)).press(
                    forDuration: 1,
                    thenDragTo: origin.withOffset(CGVector(dx: x, dy: to)),
                    withVelocity: 100,
                    thenHoldForDuration: 1
                )
                Thread.sleep(forTimeInterval: 3)
                app.terminate()
                app.launch()
                XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 20))
                let after = order(app)
                let expected = [before[3], before[0], before[1], before[2]]
                NSLog("LAB round=\(round) variant=\(variant) ok=\(after == expected) \(before) -> \(after)")
                app.terminate()
            }
        }
    }

    @MainActor
    private func order(_ app: XCUIApplication) -> [String] {
        app.buttons.matching(identifier: "task").allElementsBoundByIndex.map { element in
            let label = element.label
            return ["AAA", "BBB", "CCC", "DDD"].first { label.contains($0) } ?? label
        }
    }
}
