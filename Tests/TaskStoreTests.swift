import XCTest
@testable import TaskFocus

@MainActor
final class TaskStoreTests: XCTestCase {
    private var fileURL: URL!
    private var store: TaskStore!

    override func setUp() async throws {
        fileURL = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/tasks.json")
        store = TaskStore(fileURL: fileURL)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    private var openTitles: [String] { store.openTasks.map(\.title) }

    private func add(_ titles: String...) {
        for title in titles { store.add(title) }
    }

    private func id(_ title: String) throws -> UUID {
        try XCTUnwrap(store.tasks.first { $0.title == title }?.id)
    }

    func testAddingPutsTasksLastUnlessTheyAreNext() {
        add("A", "B", "   ")
        store.add(" C ", doNext: true)
        XCTAssertEqual(openTitles, ["C", "A", "B"])
    }

    func testCompletingMovesOnToTheFollowingTask() throws {
        add("A", "B")
        let first = try id("A")
        store.complete(first)
        store.complete(first)
        XCTAssertEqual(store.nextTask?.title, "B")
        XCTAssertEqual(store.doneToday.map(\.title), ["A"])
    }

    func testReopeningReturnsTaskToItsPlace() throws {
        add("A", "B", "C")
        try store.complete(id("B"))
        try store.reopen(id("B"))
        XCTAssertEqual(openTitles, ["A", "B", "C"])
    }

    func testMovingSkipsOverFinishedTasks() throws {
        add("A", "B", "C", "D")
        try store.complete(id("B"))
        store.moveOpenTasks(from: [2], to: 0)
        XCTAssertEqual(openTitles, ["D", "A", "C"])
        store.moveOpenTasks(from: [0], to: 3)
        XCTAssertEqual(openTitles, ["A", "C", "D"])
        store.moveOpenTasks(from: [0], to: 2)
        XCTAssertEqual(openTitles, ["C", "A", "D"])
        XCTAssertEqual(store.doneToday.map(\.title), ["B"])
    }

    func testDeletingCanBeUndone() throws {
        add("A", "B", "C")
        let task = try XCTUnwrap(store.tasks.first { $0.title == "B" })
        let index = try XCTUnwrap(store.delete(task.id))
        XCTAssertEqual(openTitles, ["A", "C"])
        store.restore(task, at: index)
        XCTAssertEqual(openTitles, ["A", "B", "C"])
    }

    func testListSurvivesARestart() throws {
        add("A", "B")
        try store.complete(id("A"))
        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertEqual(reloaded.tasks, store.tasks)
        XCTAssertNil(reloaded.storageError)
    }

    func testUnreadableListIsKept() throws {
        add("A")
        try Data("broken".utf8).write(to: fileURL)
        let reloaded = TaskStore(fileURL: fileURL)
        XCTAssertNotNil(reloaded.storageError)
        let files = try FileManager.default.contentsOfDirectory(atPath: fileURL.deletingLastPathComponent().path)
        XCTAssertEqual(files.filter { $0.contains("unreadable") }.count, 1)
    }
}
