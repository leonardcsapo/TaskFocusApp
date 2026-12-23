import XCTest

/// Temporary: opens Upcoming many times to catch a freeze.
final class HangLab: XCTestCase {
    @MainActor
    func testOpeningUpcoming() {
        continueAfterFailure = true
        for round in 1...30 {
            for old in [true, false] {
                let app = XCUIApplication()
                app.launchArguments = ["-uiTestTasks", "Pay,Gym:1500,Read", "-undoSeconds", "30", "-oldUpcoming", old ? "YES" : "NO"]
                app.terminate()
                app.launch()
                guard app.tabBars.buttons["Today"].waitForExistence(timeout: 30) else { print("LAB no tabs"); continue }
                if round % 2 == 0 {
                    app.tabBars.buttons["Today"].tap()
                } else {
                    app.buttons["Complete Pay"].tap()
                }
                print("LAB open round=\(round) old=\(old)")
                app.tabBars.buttons["Upcoming"].tap()
                let ok = app.navigationBars["Upcoming"].waitForExistence(timeout: 20)
                print("LAB result round=\(round) old=\(old) ok=\(ok) running=\(app.state == .runningForeground)")
            }
        }
    }
}
