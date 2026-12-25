import XCTest

final class ProjectsUITests: XCTestCase {
    @MainActor
    func testTasksCanBeOrganizedInAProject() {
        FirstMoves.make()
        let app = XCUIApplication()
        launchWithEmptyList(app)

        let field = app.textFields["Add a task"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        field.typeText("Call mum")
        app.buttons["Add"].tap()
        field.typeText("\n") // Closes the keyboard.

        // A project with two sections.
        app.tabBars.buttons["Projects"].tap()
        XCTAssertTrue(app.buttons["Add project"].waitForExistence(timeout: 15))
        app.buttons["Add project"].tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 15))
        name.tap()
        name.typeText("Home")
        app.buttons["Green"].tap()
        capture("30-new-project")
        app.buttons["Save"].tap()
        let home = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Home'")).firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 15))
        home.tap()
        addSection(app, "Kitchen")
        addSection(app, "Garden")

        let homeField = app.textFields["Add a task to Home"]
        XCTAssertTrue(homeField.waitForExistence(timeout: 15))
        homeField.tap()
        for title in ["Clean the oven", "Water the plants"] {
            homeField.typeText(title)
            app.buttons["Add"].tap()
        }
        homeField.typeText("\n")
        assertRows(app, ["Clean the oven", "Water the plants", "Kitchen", "Garden"])

        // Drag one task into each section.
        moveRow(app, from: 0, to: 2, expecting: ["Water the plants", "Kitchen", "Clean the oven", "Garden"])
        moveRow(app, from: 0, to: 3, expecting: ["Kitchen", "Clean the oven", "Garden", "Water the plants"])

        // A task added in a section, with a priority.
        app.buttons["Add a task to Kitchen"].tap()
        let title = app.textFields["Task"]
        XCTAssertTrue(title.waitForExistence(timeout: 15))
        title.tap()
        title.typeText("Fix the tap")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Priority'")).firstMatch.tap()
        let first = app.buttons["Priority 1"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        first.tap()
        Thread.sleep(forTimeInterval: 2)
        capture("31-editor")
        app.buttons["Save"].tap()
        assertRows(app, ["Kitchen", "Clean the oven", "Fix the tap", "Garden", "Water the plants"])
        capture("32-project")

        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Sort by priority"].waitForExistence(timeout: 15))
        app.buttons["Sort by priority"].tap()
        assertRows(app, ["Kitchen", "Fix the tap", "Clean the oven", "Garden", "Water the plants"])

        // Folding a section hides its tasks.
        app.buttons.matching(identifier: "section").element(boundBy: 0).tap()
        assertRows(app, ["Kitchen", "Garden", "Water the plants"])
        app.buttons.matching(identifier: "section").element(boundBy: 0).tap()
        assertRows(app, ["Kitchen", "Fix the tap", "Clean the oven", "Garden", "Water the plants"])
        capture("33-project-sorted")

        // File the older task from the full list.
        app.tabBars.buttons["Tasks"].tap()
        let call = tasks(app).matching(NSPredicate(format: "label CONTAINS 'Call mum'")).firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 15))
        capture("34-all-tasks")
        call.swipeRight()
        let project = app.buttons["Project"]
        XCTAssertTrue(project.waitForExistence(timeout: 10))
        project.tap()
        let garden = app.collectionViews.buttons["Garden"]
        XCTAssertTrue(garden.waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        capture("35-pick-a-project")
        garden.tap()

        // Everything is still in its place after a restart.
        Thread.sleep(forTimeInterval: 2)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Projects"].waitForExistence(timeout: 30))
        app.tabBars.buttons["Projects"].tap()
        XCTAssertTrue(home.waitForExistence(timeout: 15))
        capture("36-projects")
        home.tap()
        assertRows(app, ["Kitchen", "Fix the tap", "Clean the oven", "Garden", "Call mum", "Water the plants"])

        // Deleting the project can keep its tasks, and can be undone.
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Delete project"].waitForExistence(timeout: 15))
        app.buttons["Delete project"].tap()
        let keep = app.buttons["Delete and keep tasks"]
        XCTAssertTrue(keep.waitForExistence(timeout: 15))
        capture("37-delete-project")
        keep.tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(home.exists)
        XCTAssertFalse(keep.exists, "The question is still on screen")
        app.buttons["Undo"].tap()
        XCTAssertTrue(home.waitForExistence(timeout: 15))
        home.tap()
        assertRows(app, ["Kitchen", "Fix the tap", "Clean the oven", "Garden", "Call mum", "Water the plants"])
        capture("38-project-back")
    }

    @MainActor
    func testSubtasksShowInTheIslandAndLabelsGroupTasks() {
        FirstMoves.make()
        let app = XCUIApplication()
        launchWithEmptyList(app)

        let field = app.textFields["Add a task"]
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        for title in ["Clean the oven", "Call mum"] {
            field.typeText(title)
            app.buttons["Add"].tap()
        }
        field.typeText("\n") // Closes the keyboard.
        assertOrder(app, ["Clean the oven", "Call mum"])

        tasks(app).element(boundBy: 0).tap()
        let newStep = app.textFields["Add subtask"]
        XCTAssertTrue(newStep.waitForExistence(timeout: 15))
        newStep.tap()
        newStep.typeText("Take out the racks\n")
        newStep.typeText("Scrub it\n")
        // The last one is saved without return.
        newStep.typeText("Rinse")
        let labels = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Labels'")).firstMatch
        if !labels.exists { app.swipeUp() }
        labels.tap()
        let newLabel = app.textFields["New label"]
        XCTAssertTrue(newLabel.waitForExistence(timeout: 15))
        newLabel.tap()
        newLabel.typeText("Weekend\n")
        XCTAssertTrue(app.buttons["Weekend"].waitForExistence(timeout: 15))
        capture("40-label-picker")
        app.navigationBars["Labels"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        capture("41-editor-subtasks")
        app.buttons["Save"].tap()

        // The subtasks of the next task show by themselves.
        let racks = app.buttons["Complete subtask Take out the racks"]
        XCTAssertTrue(racks.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Complete subtask Rinse"].exists)
        racks.tap()
        XCTAssertTrue(app.buttons["1 of 3 subtasks done"].waitForExistence(timeout: 15))
        capture("42-list-subtasks")
        app.buttons["1 of 3 subtasks done"].tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(app.buttons["Complete subtask Rinse"].exists)
        assertOrder(app, ["Clean the oven", "Call mum"])

        // Done in the island ticks off the subtask, and not the task.
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        Thread.sleep(forTimeInterval: 4)
        capture("43-island-compact")
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        let done = springboard.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        XCTAssertTrue(springboard.staticTexts["Scrub it"].exists)
        capture("44-island-subtask")
        done.tap()
        XCTAssertTrue(springboard.staticTexts["Clean the oven, 3 of 3"].waitForExistence(timeout: 60))
        capture("45-island-next-subtask")

        app.activate()
        XCTAssertTrue(app.buttons["2 of 3 subtasks done"].waitForExistence(timeout: 20))
        assertOrder(app, ["Clean the oven", "Call mum"])

        app.tabBars.buttons["Projects"].tap()
        let weekend = app.buttons.matching(identifier: "label").firstMatch
        XCTAssertTrue(weekend.waitForExistence(timeout: 15))
        capture("46-projects-and-labels")
        weekend.tap()
        XCTAssertTrue(app.navigationBars["Weekend"].waitForExistence(timeout: 15))
        assertOrder(app, ["Clean the oven"])
        capture("47-label")
    }

    @MainActor
    private func addSection(_ app: XCUIApplication, _ name: String) {
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Add section"].waitForExistence(timeout: 15))
        app.buttons["Add section"].tap()
        let alert = app.alerts["New section"]
        XCTAssertTrue(alert.waitForExistence(timeout: 15))
        alert.textFields.firstMatch.typeText(name)
        alert.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Add a task to \(name)"].waitForExistence(timeout: 15))
    }

    /// Tasks and section headers from top to bottom.
    @MainActor
    private func rows(_ app: XCUIApplication) -> [(label: String, middle: CGFloat)] {
        app.buttons.matching(NSPredicate(format: "identifier IN {'task', 'section'}")).allElementsBoundByIndex
            .map { ($0.label, $0.frame.midY) }
            .sorted { $0.1 < $1.1 }
    }

    @MainActor
    private func shows(_ app: XCUIApplication, _ expected: [String]) -> Bool {
        let labels = rows(app).map(\.label)
        return labels.count == expected.count && zip(labels, expected).allSatisfy { $0.contains($1) }
    }

    @MainActor
    private func assertRows(_ app: XCUIApplication, _ expected: [String], line: UInt = #line) {
        let deadline = Date.now + 15
        while !shows(app, expected) {
            guard Date.now < deadline else {
                XCTFail("Expected \(expected), found \(rows(app).map(\.label))", line: line)
                return
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    /// Moves by holding, to just below the middle of the row at `target`. As in the other
    /// tests, a move that the simulator loses is made again.
    @MainActor
    private func moveRow(
        _ app: XCUIApplication, from source: Int, to target: Int, expecting expected: [String], line: UInt = #line
    ) {
        for attempt in 1...3 {
            waitForEndOfMinute()
            let before = rows(app)
            guard before.indices.contains(target) else { break }
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: 200, dy: before[source].middle))
            let end = origin.withOffset(CGVector(dx: 200, dy: before[target].middle + 12))
            start.press(forDuration: 1.5, thenDragTo: end, withVelocity: 80, thenHoldForDuration: 1.5)
            Thread.sleep(forTimeInterval: 4)
            guard rows(app).map(\.label) == before.map(\.label) else { break }
            print("MOVE lost, attempt \(attempt)")
        }
        assertRows(app, expected, line: line)
    }
}
