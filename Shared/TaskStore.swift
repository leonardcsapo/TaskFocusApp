import Foundation
import Observation

/// The one ordered list of tasks. `DayPlan` turns it into the order on screen, which
/// differs from the order of `tasks` only around tasks with a set start time.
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

    func plan(at now: Date = .now) -> DayPlan { DayPlan(tasks: tasks, now: now) }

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

    /// Saves a task from the editor, which can be a new one.
    func save(_ task: TaskItem) {
        if index(of: task.id) == nil {
            tasks.append(task)
            save()
        } else {
            update(task)
        }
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
        var task = tasks.remove(at: index)
        task.afterTaskID = nil
        tasks.insert(task, at: 0)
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

    /// Moves tasks within the plan's entries. Timed tasks keep their time, so moving
    /// one puts the other tasks before or after it. Finished tasks stay where they are.
    func movePlannedTasks(from source: IndexSet, to destination: Int, now: Date = .now) {
        let rows = plan(at: now).entries
        let moved = source.map { rows[$0] }
        let movedIDs = Set(moved.map(\.id))
        let before = rows[..<destination].filter { !movedIDs.contains($0.id) }
        let after = rows[destination...].filter { !movedIDs.contains($0.id) }
        let dropped = before + moved + after

        var above: Set<TaskItem.ID> = []
        var reordered = dropped.map { row in
            var task = row.task
            if let tie = task.afterTaskID, movedIDs.contains(task.id) || !above.contains(tie) {
                task.afterTaskID = nil
            }
            above.insert(task.id)
            return task
        }.makeIterator()
        tasks = tied(
            tasks.map { $0.isOpen ? reordered.next() ?? $0 : $0 },
            toKeep: dropped, now: now
        )
        save()
    }

    /// Ties each task that would otherwise jump over the timed task above it, so that
    /// the plan keeps the order in `rows`.
    private func tied(_ tasks: [TaskItem], toKeep rows: [DayPlan.Entry], now: Date) -> [TaskItem] {
        var tasks = tasks
        var order = DayPlan(tasks: tasks, now: now).entries.map(\.id)
        var timedAbove: TaskItem.ID?
        for row in rows {
            if row.task.isTimed {
                // Tasks can't come before one that is already over.
                timedAbove = row.end > now ? row.id : nil
            } else if let timedAbove,
                      let place = order.firstIndex(of: row.id),
                      let timedPlace = order.firstIndex(of: timedAbove),
                      place < timedPlace,
                      let index = tasks.firstIndex(where: { $0.id == row.id }) {
                tasks[index].afterTaskID = timedAbove
                order = DayPlan(tasks: tasks, now: now).entries.map(\.id)
            }
        }
        return tasks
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
