import Foundation
import Observation

/// The one ordered list of tasks. `DayPlan` turns it into the order on screen, which
/// differs from the order of `tasks` only around tasks with a set start time.
/// Finished tasks keep their place, so reopening one puts it back where it was.
@MainActor
@Observable
final class TaskStore {
    /// A UI test can name its own list at launch, to start without tasks.
    static let shared = TaskStore(
        fileURL: URL.applicationSupportDirectory
            .appending(path: "\(UserDefaults.standard.string(forKey: "listName") ?? "tasks").json")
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

    func add(_ title: String, doNext: Bool = false, day: CalendarDay? = nil) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let task = TaskItem(title: title, dueDay: day)
        tasks.insert(task, at: doNext ? 0 : place(for: task))
        save()
    }

    /// Saves a task from the editor, which can be a new one.
    func save(_ task: TaskItem) {
        if index(of: task.id) == nil {
            tasks.insert(task, at: place(for: task))
            save()
        } else {
            update(task)
        }
    }

    func update(_ task: TaskItem) {
        guard let index = index(of: task.id) else { return }
        let gotDay = tasks[index].day == nil && task.dueDay != nil
        tasks[index] = task
        if gotDay {
            tasks.remove(at: index)
            tasks.insert(task, at: min(index, place(for: task)))
        }
        save()
    }

    /// A task for a set day goes above those for any time, so that they don't keep it
    /// out of the island. After that, it stays wherever the person moves it.
    private func place(for task: TaskItem) -> Int {
        guard task.dueDay != nil else { return tasks.endIndex }
        let lastWithDay = tasks.lastIndex { $0.isOpen && $0.dueDay != nil }
        return lastWithDay.map { $0 + 1 } ?? 0
    }

    /// Does nothing when the task is already done, so a second tap on Done in the
    /// island can't finish the task after it. For the same reason, a repeating task
    /// comes back as a new one. That one is returned.
    @discardableResult
    func complete(_ id: TaskItem.ID, now: Date = .now) -> TaskItem? {
        guard let index = index(of: id), tasks[index].isOpen else { return nil }
        let next = tasks[index].nextOccurrence(doneAt: now)
        tasks[index].completedAt = now
        tasks[index].nextOccurrenceID = next?.id
        if let next { tasks.insert(next, at: index + 1) }
        save()
        return next
    }

    /// A repeating task takes back the place of the one that came after it, with any
    /// changes made there. If that one is done or deleted, this is a last single time.
    func reopen(_ id: TaskItem.ID) {
        guard let index = index(of: id), !tasks[index].isOpen else { return }
        var task = tasks[index]
        if task.repeats != nil {
            if let nextIndex = tasks.firstIndex(where: { $0.id == task.nextOccurrenceID && $0.isOpen }) {
                let old = task
                task = tasks[nextIndex]
                task.id = old.id
                task.startsAt = old.startsAt
                task.dueDay = old.dueDay
                if task.repeats == nil { task.repeats = old.repeats }
                tasks[index] = task
                tasks.remove(at: nextIndex)
            } else {
                task.repeats = nil
            }
        }
        task.completedAt = nil
        task.nextOccurrenceID = nil
        if let index = self.index(of: id) { tasks[index] = task }
        save()
    }

    func doNext(_ id: TaskItem.ID) {
        guard let index = index(of: id) else { return }
        var task = tasks.remove(at: index)
        task.afterTaskID = nil
        let today = CalendarDay(.now)
        if let day = task.dueDay, day > today { task.dueDay = today }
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

    /// Moves tasks within `rows`, which are some or all of the plan's entries. Timed
    /// tasks keep their time, so moving one puts the other tasks before or after it.
    /// Tasks that aren't in `rows` stay where they are.
    func movePlannedTasks(
        in rows: [DayPlan.Entry]? = nil, from source: IndexSet, to destination: Int, now: Date = .now
    ) {
        let rows = rows ?? plan(at: now).entries
        guard destination <= rows.count, source.allSatisfy(rows.indices.contains) else { return }
        let moved = source.map { rows[$0] }
        let movedIDs = Set(moved.map(\.id))
        let before = rows[..<destination].filter { !movedIDs.contains($0.id) }
        let after = rows[destination...].filter { !movedIDs.contains($0.id) }
        let dropped = before + moved + after

        let rowIDs = Set(rows.map(\.id))
        var above: Set<TaskItem.ID> = []
        var reordered = dropped.map { row in
            var task = row.task
            if let tie = task.afterTaskID,
               movedIDs.contains(task.id) || (rowIDs.contains(tie) && !above.contains(tie)) {
                task.afterTaskID = nil
            }
            above.insert(task.id)
            return task
        }.makeIterator()
        tasks = tied(
            tasks.map { rowIDs.contains($0.id) ? reordered.next() ?? $0 : $0 },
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
