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
            for (variant, undo, wait) in [("0", false, 0.0), ("0", true, 0), ("0", true, 10), ("3", true, 0), ("5", true, 0), ("12", true, 0)] {
                app.launchArguments = ["-lab", variant, "-undoSeconds", "30"]
                app.launch()
                XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 20))
                if undo {
                    app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Complete '")).firstMatch.tap()
                    app.buttons["Undo"].tap()
                    Thread.sleep(forTimeInterval: 1 + wait)
                }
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
                let live = order(app)
                Thread.sleep(forTimeInterval: 3)
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = "lab-\(round)-\(variant)-\(undo)-\(Int(wait))"
                shot.lifetime = .keepAlways
                add(shot)
                app.terminate()
                app.launch()
                XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 20))
                let after = order(app)
                let expected = [before[3], before[0], before[1], before[2]]
                NSLog("LAB round=\(round) variant=\(variant) undo=\(undo) wait=\(wait) live=\(live) ok=\(after == expected) \(before) -> \(after)")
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
