import XCTest

final class DragLab: XCTestCase {
    @MainActor func testFooter() { run("footer") }
    @MainActor func testNone() { run("none") }
    @MainActor func testRow() { run("row") }

    @MainActor
    private func run(_ variant: String) {
        let app = XCUIApplication()
        for round in 1...2 {
            for handles in [true, false] {
                for (name, from, to, offset) in [("inside", 1, 2, 20.0), ("past45", 1, 2, 45.0), ("past80", 1, 2, 80.0), ("above45", 1, 0, -45.0)] {
                    app.terminate()
                    app.launchArguments = ["-lab", variant, "-uiTestTasks", "Milk,Rent,Call:180,Old:done"]
                    app.launch()
                    XCTAssertTrue(app.buttons["Reorder"].waitForExistence(timeout: 30))
                    if handles { app.buttons["Reorder"].tap() }
                    Thread.sleep(forTimeInterval: 2)
                    let rows = app.buttons.matching(identifier: "task")
                    let x = handles ? app.frame.width - 42 : 200
                    let origin = app.coordinate(withNormalizedOffset: .zero)
                    let start = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: from).frame.midY))
                    let end = origin.withOffset(CGVector(dx: x, dy: rows.element(boundBy: to).frame.midY + offset))
                    start.press(forDuration: 1.5, thenDragTo: end, withVelocity: 80, thenHoldForDuration: 1.5)
                    Thread.sleep(forTimeInterval: 3)
                    let found = rows.allElementsBoundByIndex.map { row in
                        let label = row.label
                        return ["Milk", "Rent", "Call"].first { label.contains($0) } ?? label
                    }
                    let ok = found == (to == 0 ? ["Rent", "Milk", "Call"] : ["Milk", "Call", "Rent"])
                    NSLog("LAB \(variant) \(round) handles=\(handles) \(name) ok=\(ok) \(found)")
                }
            }
        }
        XCTFail("Keeps the recording")
    }
}
