import XCTest
@testable import TaskFocus

@MainActor
final class SubtaskTests: XCTestCase {
    private var fileURL: URL!
    private var store: TaskStore!

    override func setUp() async throws {
        fileURL = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/tasks.json")
        store = TaskStore(fileURL: fileURL)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    private func oven(repeats: RepeatRule? = nil) -> TaskItem {
        var task = TaskItem(title: "Oven", islandLabel: "Oven!")
        if let repeats { task.schedule(on: CalendarDay(.now)); task.repeats = repeats }
        task.steps = ["Racks", "Scrub", "Rinse"].map { Subtask(title: $0) }
        store.save(task)
        return task
    }

    private func current(_ task: TaskItem) throws -> TaskItem {
        try XCTUnwrap(store.tasks.first { $0.id == task.id })
    }

    func testObjectiveGoesThroughTheSubtasksAndEndsWithTheTask() throws {
        let task = oven()
        var seen: [String] = []
        for step in task.steps {
            let objective = Objective(try current(task))
            XCTAssertEqual(objective.subtaskID, step.id)
            seen.append("\(objective.title) | \(objective.detail ?? "") | \(objective.followingTitle ?? "")")
            store.setSubtask(step.id, of: task.id, done: true)
        }
        XCTAssertEqual(seen, ["Racks | Oven, 1 of 3 | Scrub", "Scrub | Oven, 2 of 3 | Rinse", "Rinse | Oven, 3 of 3 | Oven"])
        let last = Objective(try current(task))
        XCTAssertEqual(last.title, "Oven")
        XCTAssertNil(last.subtaskID)
        XCTAssertEqual(last.detail, "All 3 subtasks done")
        XCTAssertTrue(try current(task).isOpen)
    }

    func testTaskWithoutSubtasksIsItsOwnObjective() {
        let objective = Objective(TaskItem(title: "Milk"))
        XCTAssertEqual(objective.title, "Milk")
        XCTAssertNil(objective.detail)
        XCTAssertNil(objective.followingTitle)
    }

    func testSecondTapOnTheSameSubtaskDoesNothing() throws {
        let task = oven()
        let first = Date(timeIntervalSince1970: 1000)
        store.setSubtask(task.steps[0].id, of: task.id, done: true, now: first)
        store.setSubtask(task.steps[0].id, of: task.id, done: true)
        XCTAssertEqual(try current(task).steps.map(\.completedAt), [first, nil, nil])
        store.setSubtask(task.steps[0].id, of: task.id, done: false)
        XCTAssertTrue(try current(task).steps.allSatisfy(\.isOpen))
    }

    func testRepeatingTaskComesBackWithOpenSubtasksAndUndoTicksThemAgain() throws {
        let task = oven(repeats: RepeatRule(unit: .day))
        store.setSubtask(task.steps[0].id, of: task.id, done: true)
        let next = try XCTUnwrap(store.complete(task.id))
        XCTAssertEqual(next.steps.map(\.title), ["Racks", "Scrub", "Rinse"])
        XCTAssertTrue(next.steps.allSatisfy(\.isOpen))
        store.reopen(task.id)
        XCTAssertEqual(try current(task).steps.map(\.isOpen), [false, true, true])
        XCTAssertEqual(store.tasks.count, 1)
    }

    func testLabelsAreFoundAgainByName() {
        let errand = store.label(named: "Errand", colorName: "blue")
        XCTAssertEqual(store.label(named: "errand", colorName: "red"), errand)
        XCTAssertEqual(store.labels.map(\.name), ["Errand"])
    }

    func testDeletingALabelKeepsTheTasksAndCanBeUndone() throws {
        let errand = store.label(named: "Errand", colorName: "blue")
        let quick = store.label(named: "Quick", colorName: "red")
        store.add("Milk", labelIDs: [errand, quick])
        store.add("Rent")
        XCTAssertEqual(store.openTasks(with: errand).map(\.title), ["Milk"])
        let removed = try XCTUnwrap(store.deleteLabel(errand))
        XCTAssertEqual(store.openTasks.map(\.title), ["Milk", "Rent"])
        XCTAssertEqual(store.labels(of: store.openTasks[0]).map(\.name), ["Quick"])
        store.restore(removed)
        XCTAssertEqual(store.labels(of: store.openTasks[0]).map(\.name), ["Errand", "Quick"])
    }

    func testSubtasksAndLabelsSurviveARestart() {
        let task = oven()
        store.setSubtask(task.steps[0].id, of: task.id, done: true)
        store.add("Milk", labelIDs: [store.label(named: "Errand", colorName: "blue")])
        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertNil(reloaded.storageError)
        XCTAssertEqual(reloaded.tasks, store.tasks)
        XCTAssertEqual(reloaded.labels, store.labels)
    }

    /// A list as version 0.5 saves it.
    func testListFromBeforeSubtasksKeepsEverything() throws {
        let saved = #"""
        {"projects":[{"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A01","name":"Home","colorName":"green",
        "sections":[{"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A02","name":"Kitchen","isCollapsed":true}]}],
        "tasks":[{"id":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A11","title":"Oven","priorityLevel":1,
        "projectID":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A01","sectionID":"6F2C1B0E-6B0B-4B53-9D2B-0B8C1F1E7A02"}]}
        """#
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(saved.utf8).write(to: fileURL)
        let loaded = TaskStore(fileURL: fileURL)
        XCTAssertNil(loaded.storageError)
        let task = try XCTUnwrap(loaded.tasks.first)
        XCTAssertEqual(task.priority, .first)
        XCTAssertEqual(task.steps, [])
        XCTAssertEqual(loaded.place(of: task).sectionID, loaded.projects.first?.sections.first?.id)
        loaded.add("Milk")
        let again = TaskStore(fileURL: fileURL)
        XCTAssertEqual(again.tasks, loaded.tasks)
        XCTAssertEqual(again.projects, loaded.projects)
    }
}
