import XCTest

final class DatesUITests: XCTestCase {
    @MainActor
    func testRepeatingTaskMovesFromTodayToUpcoming() {
        let app = XCUIApplication()
        launchWithEmptyList(app)

        let field = app.textFields["Add a task"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        enter("Read a book", in: field)
        app.buttons["Add"].tap()
        enter("Take vitamins", in: field)
        app.buttons["Add with a date"].tap()

        XCTAssertTrue(app.navigationBars["New task"].waitForExistence(timeout: 15))
        // The form makes its lower rows only when they come into view.
        let repeatButton = button(app, startingWith: "Repeat")
        if !repeatButton.exists { app.swipeUp() }
        repeatButton.tap()
        let everyDay = app.buttons["Every day"]
        XCTAssertTrue(everyDay.waitForExistence(timeout: 15))
        everyDay.tap()
        Thread.sleep(forTimeInterval: 2)
        capture("20-editor-repeat")
        app.buttons["Save"].tap()
        // A task for today goes above those without a date.
        assertOrder(app, ["Take vitamins", "Read a book"])
        capture("21-list-with-dates")

        app.tabBars.buttons["Today"].tap()
        assertOrder(app, ["Take vitamins"])
        let todayField = app.textFields["Add a task for today"]
        todayField.tap()
        enter("Pay rent", in: todayField)
        app.buttons["Add"].tap()
        todayField.typeText("\n") // Closes the keyboard.
        assertOrder(app, ["Take vitamins", "Pay rent"])
        capture("22-today")

        // A repeating task shows on its later days before it is ticked off.
        app.tabBars.buttons["Upcoming"].tap()
        let coming = app.buttons.matching(identifier: "repeat").firstMatch
        XCTAssertTrue(coming.waitForExistence(timeout: 20))
        XCTAssertTrue(coming.label.contains("Take vitamins"))
        capture("22b-upcoming-repeats")
        app.tabBars.buttons["Day"].tap()
        var date = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        date.timeZone = TimeZone(identifier: Self.timeZoneInMidMorning) ?? .current
        let tomorrow = app.buttons[Date.now.addingTimeInterval(24 * 60 * 60).formatted(date)]
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 15))
        tomorrow.tap()
        let block = app.buttons.matching(identifier: "repeat-block").firstMatch
        XCTAssertTrue(block.waitForExistence(timeout: 15))
        XCTAssertTrue(block.label.contains("Take vitamins"))
        capture("22c-day-repeats")
        app.tabBars.buttons["Today"].tap()

        app.buttons["Complete Take vitamins"].tap()
        assertOrder(app, ["Pay rent"])
        let toast = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'back tomorrow'")).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 10))
        capture("23-today-after-done")

        app.tabBars.buttons["Upcoming"].tap()
        assertOrder(app, ["Take vitamins"])
        capture("24-upcoming")

        tasks(app).firstMatch.swipeLeft()
        let dateButton = app.buttons["Date"]
        XCTAssertTrue(dateButton.waitForExistence(timeout: 10))
        dateButton.tap()
        let today = app.collectionViews.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today'")).firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 15))
        capture("25-pick-a-date")
        today.tap()
        assertOrder(app, [])

        // The list is saved with its dates.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 20))
        app.tabBars.buttons["Today"].tap()
        assertOrder(app, ["Take vitamins", "Pay rent"])
        capture("26-today-after-restart")
    }

    @MainActor
    private func button(_ app: XCUIApplication, startingWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }
}
