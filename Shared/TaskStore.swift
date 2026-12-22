import Foundation
import Observation

/// The one ordered list of tasks. The order of `tasks` is the order on screen.
/// Finished tasks keep their place, so reopening one puts it back where it was.
@MainActor
@Observable
final class TaskStore {
    static let shared = TaskStore(
        fileURL: URL.applicationSupportDirectory.appending(path: "tasks.json")
    )

    private struct SavedList: Codable {
        var tasks: [TaskItem]
    }

    private(set) var tasks: [TaskItem] = []
    private(set) var storageError: String?
    private let fileURL: URL
    private var canSave = true

    init(fileURL: URL) {
        self.fileURL = fileURL
        load()
    }

    var openTasks: [TaskItem] { tasks.filter(\.isOpen) }

    /// The task the island shows.
    var nextTask: TaskItem? { openTasks.first }

    var doneToday: [TaskItem] {
        tasks
            .filter { $0.completedAt.map(Calendar.current.isDateInToday) ?? false }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    // MARK: - Changes

    func add(_ title: String, doNext: Bool = false) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        tasks.insert(TaskItem(title: title), at: doNext ? 0 : tasks.endIndex)
        save()
    }

    func update(_ task: TaskItem) {
        guard let index = index(of: task.id) else { return }
        tasks[index] = task
        save()
    }

    /// Does nothing when the task is already done, so a second tap on Done in the
    /// island can't finish the task after it.
    func complete(_ id: TaskItem.ID) {
        guard let index = index(of: id), tasks[index].isOpen else { return }
        tasks[index].completedAt = .now
        save()
    }

    func reopen(_ id: TaskItem.ID) {
        guard let index = index(of: id) else { return }
        tasks[index].completedAt = nil
        save()
    }

    func doNext(_ id: TaskItem.ID) {
        guard let index = index(of: id) else { return }
        tasks.insert(tasks.remove(at: index), at: 0)
        save()
    }

    /// Returns the place the task had, for `restore`.
    @discardableResult
    func delete(_ id: TaskItem.ID) -> Int? {
        guard let index = index(of: id) else { return nil }
        tasks.remove(at: index)
        save()
        return index
    }

    func restore(_ task: TaskItem, at index: Int) {
        guard self.index(of: task.id) == nil else { return }
        tasks.insert(task, at: min(index, tasks.endIndex))
        save()
    }

    /// Moves tasks within `openTasks`. Finished tasks stay where they are.
    func moveOpenTasks(from source: IndexSet, to destination: Int) {
        let open = openTasks
        let moved = source.map { open[$0] }
        let before = open[..<destination].filter { !moved.contains($0) }
        let after = open[destination...].filter { !moved.contains($0) }
        var reordered = (before + moved + after).makeIterator()
        tasks = tasks.map { $0.isOpen ? reordered.next() ?? $0 : $0 }
        save()
    }

    private func index(of id: TaskItem.ID) -> Int? {
        tasks.firstIndex { $0.id == id }
    }

    // MARK: - Storage

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            // The list may be fine, so don't let a save replace it.
            canSave = false
            storageError = "Your saved tasks couldn’t be opened. Close the app and open it again. \(error.localizedDescription)"
            return
        }
        do {
            tasks = try JSONDecoder().decode(SavedList.self, from: data).tasks
        } catch {
            // Keep the unreadable file, because the next save would replace it.
            let backup = fileURL.deletingPathExtension()
                .appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            storageError = "Your saved tasks couldn’t be read. \(error.localizedDescription)"
        }
    }

    private func save() {
        guard canSave else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(SavedList(tasks: tasks)).write(to: fileURL, options: .atomic)
            storageError = nil
        } catch {
            storageError = "Your tasks couldn’t be saved. \(error.localizedDescription)"
        }
    }
}
