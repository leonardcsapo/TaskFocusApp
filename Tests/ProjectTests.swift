import XCTest
@testable import TaskFocus

@MainActor
final class ProjectTests: XCTestCase {
    private var fileURL: URL!
    private var store: TaskStore!
    private let kitchen = ProjectSection(name: "Kitchen")
    private let garden = ProjectSection(name: "Garden")
    private var home: Project!

    override func setUp() async throws {
        fileURL = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/tasks.json")
        store = TaskStore(fileURL: fileURL)
        home = Project(name: "Home", colorName: "blue", sections: [kitchen, garden])
        store.save(home)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    private func add(_ title: String, _ section: ProjectSection? = nil) {
        store.add(title, in: TaskPlace(projectID: home.id, sectionID: section?.id))
    }

    private var all: [String] { store.openTasks.map(\.title) }

    private var rows: [String] {
        store.rows(in: home.id).map { $0.task?.title ?? "[\($0.section?.name ?? "")]" }
    }

    private func task(_ title: String) throws -> TaskItem {
        try XCTUnwrap(store.tasks.first { $0.title == title })
    }

    func testRowsFollowSectionsAndLeaveOutOtherTasks() {
        add("Weeds", garden)
        store.add("Inbox task")
        add("Oven", kitchen)
        add("Rent")
        XCTAssertEqual(rows, ["Rent", "[Kitchen]", "Oven", "[Garden]", "Weeds"])
        XCTAssertEqual(store.rows(in: nil).map { $0.task?.title }, ["Inbox task"])
    }

    func testMovingInAProjectOnlyMovesThatTask() {
        add("Weeds", garden)
        store.add("X")
        add("Oven", kitchen)
        store.add("Y")
        add("Sink", kitchen)
        store.moveRows(in: home.id, from: [2], to: 1)
        XCTAssertEqual(rows, ["[Kitchen]", "Sink", "Oven", "[Garden]", "Weeds"])
        XCTAssertEqual(all, ["Weeds", "X", "Sink", "Oven", "Y"])
        store.moveRows(in: home.id, from: [1], to: 3)
        XCTAssertEqual(rows, ["[Kitchen]", "Oven", "Sink", "[Garden]", "Weeds"])
        XCTAssertEqual(all, ["Weeds", "X", "Oven", "Sink", "Y"])
    }

    func testDroppingATaskInAnotherSection() throws {
        add("Rent")
        add("Oven", kitchen)
        store.moveRows(in: home.id, from: [0], to: 4)
        XCTAssertEqual(rows, ["[Kitchen]", "Oven", "[Garden]", "Rent"])
        XCTAssertEqual(all, ["Rent", "Oven"], "The order of the whole list has no reason to change")
        store.moveRows(in: home.id, from: [3], to: 0)
        XCTAssertEqual(rows, ["Rent", "[Kitchen]", "Oven", "[Garden]"])
        XCTAssertNil(try task("Rent").sectionID)
    }

    func testDroppingATaskInACollapsedSectionOpensIt() {
        add("Rent")
        add("Oven", kitchen)
        store.toggleCollapsed(kitchen, in: home.id)
        XCTAssertEqual(rows, ["Rent", "[Kitchen]", "[Garden]"])
        store.moveRows(in: home.id, from: [0], to: 2)
        XCTAssertEqual(rows, ["[Kitchen]", "Rent", "Oven", "[Garden]"])
    }

    func testMovingASectionTakesItsTasksAlong() {
        add("Oven", kitchen)
        add("Weeds", garden)
        store.moveRows(in: home.id, from: [2], to: 0)
        XCTAssertEqual(rows, ["[Garden]", "Weeds", "[Kitchen]", "Oven"])
        XCTAssertEqual(all, ["Oven", "Weeds"])
    }

    func testMovingEverywhereGivesTheOrderOnScreen() {
        add("A")
        add("B")
        store.add("X")
        add("C", kitchen)
        add("D", kitchen)
        for source in 0..<6 {
            for destination in 0...6 where destination != source && destination != source + 1 {
                let before = store.rows(in: home.id)
                guard before[source].task != nil else { continue }
                var expected = before.map(\.id)
                let id = expected.remove(at: source)
                expected.insert(id, at: destination > source ? destination - 1 : destination)
                store.moveRows(in: home.id, from: [source], to: destination)
                XCTAssertEqual(store.rows(in: home.id).map(\.id), expected, "\(source) to \(destination)")
            }
        }
        XCTAssertEqual(store.openTasks.count, 5)
    }

    func testMovedTaskIsNoLongerTiedToATimedOne() throws {
        add("A")
        add("B")
        var tied = try task("B")
        tied.afterTaskID = UUID()
        store.update(tied)
        store.moveRows(in: home.id, from: [1], to: 0)
        XCTAssertNil(try task("B").afterTaskID)
    }

    func testDeletingAProjectCanKeepItsTasks() throws {
        add("Oven", kitchen)
        store.add("X")
        let removed = try XCTUnwrap(store.deleteProject(home.id, keepingTasks: true))
        XCTAssertTrue(store.projects.isEmpty)
        XCTAssertEqual(store.openTasks(in: nil).map(\.title), ["Oven", "X"])
        store.restore(removed)
        XCTAssertEqual(rows, ["[Kitchen]", "Oven", "[Garden]"])
    }

    func testDeletingAProjectWithItsTasksCanBeUndone() throws {
        add("Oven", kitchen)
        store.add("X")
        add("Done")
        add("Weeds", garden)
        try store.complete(task("Done").id)
        let removed = try XCTUnwrap(store.deleteProject(home.id, keepingTasks: false))
        XCTAssertEqual(all, ["X"])
        XCTAssertEqual(store.doneToday.map(\.title), ["Done"])
        store.restore(removed)
        XCTAssertEqual(store.tasks.map(\.title), ["Oven", "X", "Done", "Weeds"])
        XCTAssertEqual(rows, ["[Kitchen]", "Oven", "[Garden]", "Weeds"])
        XCTAssertEqual(try task("Done").projectID, home.id)
    }

    func testDeletingASectionKeepsItsTasksInTheProject() throws {
        add("Oven", kitchen)
        let removed = try XCTUnwrap(store.deleteSection(kitchen.id, in: home.id))
        XCTAssertEqual(rows, ["Oven", "[Garden]"])
        store.restore(removed)
        XCTAssertEqual(rows, ["[Kitchen]", "Oven", "[Garden]"])
    }

    func testSortingByPriorityOnlyTradesPlacesWithinTheProject() throws {
        for title in ["A", "B", "C"] { add(title) }
        store.add("X", doNext: true)
        for (title, priority) in [("B", Priority.third), ("C", .first)] {
            var changed = try task(title)
            changed.priority = priority
            store.update(changed)
        }
        let old = try XCTUnwrap(store.sortByPriority(in: home.id))
        XCTAssertEqual(all, ["X", "C", "B", "A"])
        XCTAssertNil(store.sortByPriority(in: home.id))
        store.restoreOrder(old)
        XCTAssertEqual(all, ["X", "A", "B", "C"])
    }

    func testRepeatingTaskStaysInItsPlace() throws {
        var task = TaskItem(title: "Water", dueDay: CalendarDay(.now), repeats: RepeatRule(unit: .day))
        task.place = TaskPlace(projectID: home.id, sectionID: garden.id)
        task.priority = .second
        store.save(task)
        let next = try XCTUnwrap(store.complete(task.id))
        XCTAssertEqual(next.place, task.place)
        XCTAssertEqual(next.priority, .second)
    }

    func testProjectsSurviveARestart() {
        add("Oven", kitchen)
        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertNil(reloaded.storageError)
        XCTAssertEqual(reloaded.projects, store.projects)
        XCTAssertEqual(reloaded.tasks, store.tasks)
    }

    /// A list as version 0.4 saves it, with every property that it had.
    func testListFromBeforeProjectsKeepsAllItsTasks() throws {
        let saved = #"""
        {"tasks":[
        {"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A11","title":"Call","islandLabel":"Call","notes":"Ask","startsAt":788000000,"durationMinutes":45},
        {"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A12","title":"Vitamins","dueDay":"2026-12-24","repeats":{"unit":"week","interval":2,"weekdays":[2,5]},"afterTaskID":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A11"},
        {"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A13","title":"Rent","completedAt":787000000,"nextOccurrenceID":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A12"}
        ]}
        """#
        try Data(saved.utf8).write(to: fileURL)
        let loaded = TaskStore(fileURL: fileURL)
        XCTAssertNil(loaded.storageError)
        XCTAssertEqual(loaded.tasks.map(\.title), ["Call", "Vitamins", "Rent"])
        XCTAssertEqual(loaded.openTasks(in: nil).count, 2)

        // Still all there after the new version has saved the list.
        let old = loaded.tasks
        loaded.save(Project(name: "Home"))
        let again = TaskStore(fileURL: fileURL)
        XCTAssertEqual(again.tasks, old)
        XCTAssertEqual(again.projects.map(\.name), ["Home"])
    }
}
