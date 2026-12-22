import XCTest

final class DragLab: XCTestCase {
    @MainActor
    func testVariants() {
        let app = XCUIApplication()
        // T is the timed task. It comes last in one list and in the middle of the other.
        let lists = [
            (name: "last", seed: "AAA,BBB,TTT:180", order: ["AAA", "BBB", "TTT"], from: 1, to: 2, expected: ["AAA", "TTT", "BBB"]),
            (name: "middle", seed: "AAA,TTT:45,CCC", order: ["AAA", "TTT", "CCC"], from: 0, to: 1, expected: ["TTT", "AAA", "CCC"]),
        ]
        for round in 1...3 {
            for variant in ["0", "1"] {
                for list in lists {
                    for reorder in [true, false] {
                        app.terminate()
                        app.launchArguments = ["-lab", variant, "-seed", list.seed]
                        app.launch()
                        XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 30))
                        if reorder { app.buttons["Reorder"].tap() }
                        Thread.sleep(forTimeInterval: 2)
                        let before = order(app)
                        let rows = app.buttons.matching(identifier: "task")
                        let x = reorder ? app.frame.width - 42 : 200
                        let from = rows.element(boundBy: list.from).frame.midY
                        let to = rows.element(boundBy: list.to).frame.midY + 25
                        let origin = app.coordinate(withNormalizedOffset: .zero)
                        origin.withOffset(CGVector(dx: x, dy: from)).press(
                            forDuration: 1.5,
                            thenDragTo: origin.withOffset(CGVector(dx: x, dy: to)),
                            withVelocity: 80,
                            thenHoldForDuration: 1.5
                        )
                        Thread.sleep(forTimeInterval: 3)
                        let after = order(app)
                        NSLog("LAB \(round) variant=\(variant) list=\(list.name) reorder=\(reorder) ok=\(after == list.expected) \(before) -> \(after)")
                    }
                }
            }
        }
        XCTFail("Keeps the recording")
    }

    @MainActor
    private func order(_ app: XCUIApplication) -> [String] {
        app.buttons.matching(identifier: "task").allElementsBoundByIndex.map { element in
            let label = element.label
            return ["AAA", "BBB", "CCC", "TTT"].first { label.contains($0) } ?? label
        }
    }
}
