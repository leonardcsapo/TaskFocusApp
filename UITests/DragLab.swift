import XCTest

/// Temporary: finds out when a move to the top leaves the row hanging.
final class DragLab: XCTestCase {
    @MainActor
    func testMovingToTheTop() {
        // Name, end relative to the first row's middle, speed, seconds held, list animation
        let variants: [(String, CGFloat, CGFloat, Double, Bool)] = [
            ("above", -15, 100, 1, true),
            ("middle", 0, 100, 1, true),
            ("below", 15, 100, 1, true),
            ("above-still", -15, 100, 1, false),
            ("above-slow", -15, 40, 3, true),
        ]
        for round in 1...4 {
            for (name, offset, speed, hold, animated) in variants {
                let app = XCUIApplication()
                app.launchArguments = ["-uiTestTasks", "Pay,Buy,Call,Water"] + (animated ? [] : ["-labStill", "YES"])
                app.terminate()
                app.launch()
                guard app.buttons["Reorder"].waitForExistence(timeout: 30) else { print("LAB \(name) \(round) no list"); continue }
                app.buttons["Reorder"].tap()
                Thread.sleep(forTimeInterval: 2)
                let rows = app.buttons.matching(identifier: "task")
                let x = app.frame.width - 42
                let first = rows.element(boundBy: 0).frame, last = rows.element(boundBy: 3).frame
                let origin = app.coordinate(withNormalizedOffset: .zero)
                let start = origin.withOffset(CGVector(dx: x, dy: last.midY))
                let end = origin.withOffset(CGVector(dx: x, dy: first.midY + offset))
                start.press(forDuration: 1, thenDragTo: end, withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: hold)
                Thread.sleep(forTimeInterval: 3)
                let found = rows.allElementsBoundByIndex
                    .sorted { $0.frame.minY < $1.frame.minY }
                    .map { "\($0.label.replacingOccurrences(of: "Next, ", with: "").prefix(5))@\(Int($0.frame.midY))" }
                print("LAB \(name) \(round) ok=\(found.first?.hasPrefix("Water") == true) first=\(Int(first.minY))-\(Int(first.maxY)) \(found)")
            }
        }
    }
}
