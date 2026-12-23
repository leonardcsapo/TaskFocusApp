import XCTest

/// Temporary: repeats the steps of the dates test up to Upcoming, to catch a freeze.
final class HangLab: XCTestCase {
    @MainActor
    func testOpeningUpcoming() {
        continueAfterFailure = true
        let end = Date.now + 24 * 60
        var round = 0
        while Date.now < end {
            round += 1
            let old = round % 3 != 0
            let app = XCUIApplication()
            app.launchEnvironment["TZ"] = Self.timeZoneInMidMorning
            app.launchArguments = [
                "-undoSeconds", "30", "-listName", "test-\(UUID().uuidString)", "-oldUpcoming", old ? "YES" : "NO",
            ]
            app.terminate()
            app.launch()
            let field = app.textFields["Add a task"]
            guard field.waitForExistence(timeout: 30) else { print("LAB no field"); continue }
            field.tap()
            field.typeText("Read a book")
            app.buttons["Add"].tap()
            field.typeText("Take vitamins")
            app.buttons["Add with a date"].tap()
            guard app.navigationBars["New task"].waitForExistence(timeout: 15) else { print("LAB no editor"); continue }
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Repeat'")).firstMatch.tap()
            let everyDay = app.buttons["Every day"]
            guard everyDay.waitForExistence(timeout: 15) else { print("LAB no menu"); continue }
            everyDay.tap()
            Thread.sleep(forTimeInterval: 2)
            app.buttons["Save"].tap()
            app.tabBars.buttons["Today"].tap()
            let todayField = app.textFields["Add a task for today"]
            guard todayField.waitForExistence(timeout: 15) else { print("LAB no today"); continue }
            todayField.tap()
            todayField.typeText("Pay rent")
            app.buttons["Add"].tap()
            todayField.typeText("\n")
            app.buttons["Complete Take vitamins"].tap()
            assertOrder(app, ["Pay rent"])
            print("LAB open round=\(round) old=\(old)")
            app.tabBars.buttons["Upcoming"].tap()
            let ok = app.navigationBars["Upcoming"].waitForExistence(timeout: 20)
            print("LAB result round=\(round) old=\(old) ok=\(ok) running=\(app.state == .runningForeground)")
        }
    }
}
