import XCTest

/// Temporary: finds out when a move to the top leaves the row hanging.
final class DragLab: XCTestCase {
    @MainActor
    func testMovingToTheTop() {
        let variants = ["base", "nowatch", "noclock", "rebuild"]
        let offset = Int(ProcessInfo.processInfo.environment["LAB_START"] ?? "0") ?? 0
        let end = Date.now + 24 * 60
        var run = offset
        while Date.now < end {
            let name = variants[run % variants.count]
            run += 1
            let app = XCUIApplication()
            app.launchArguments = ["-uiTestTasks", "Pay,Buy,Call,Water", "-undoSeconds", "30", "-lab", name]
            app.terminate()
            app.launch()
            guard app.buttons["Reorder"].waitForExistence(timeout: 30) else { print("LAB \(name) no list"); continue }
            app.buttons["Complete Pay"].tap()
            app.buttons["Undo"].tap()
            app.buttons["Reorder"].tap()
            Thread.sleep(forTimeInterval: 2)
            // Like TaskFlowUITests.
            let second = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
            Thread.sleep(forTimeInterval: second <= 56 ? 56 - second : 116 - second)
            let rows = app.buttons.matching(identifier: "task")
            let x = app.frame.width - 42
            let first = rows.element(boundBy: 0).frame, last = rows.element(boundBy: 3).frame
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: x, dy: last.midY)).press(
                forDuration: 1, thenDragTo: origin.withOffset(CGVector(dx: x, dy: first.midY - 15)),
                withVelocity: 100, thenHoldForDuration: 1
            )
            Thread.sleep(forTimeInterval: 4)
            let found = rows.allElementsBoundByIndex.map { row in
                "\(["Pay", "Buy", "Call", "Water"].first { row.label.contains($0) } ?? "?")@\(Int(row.frame.midY))"
            }
            let log = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'LOG'")).firstMatch
            print("LAB \(name) ok=\(found == ["Water@209", "Pay@288", "Buy@362", "Call@436"]) \(found) \(log.exists ? log.label : "no log")")
        }
    }
}
