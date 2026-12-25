import Foundation
import Observation

/// The projects and the one ordered list of tasks. `DayPlan` turns it into the order on screen, which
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
        /// Nil in lists saved before there were projects.
        var projects: [Project]?
        /// Nil in lists saved before there were labels.
        var labels: [TaskLabel]?
    }

    private(set) var tasks: [TaskItem] = []
    private(set) var projects: [Project] = []
    private(set) var labels: [TaskLabel] = []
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

    func add(
        _ title: String, doNext: Bool = false, day: CalendarDay? = nil, in place: TaskPlace = .inbox,
        labelIDs: [TaskLabel.ID]? = nil
    ) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var task = TaskItem(title: title, dueDay: day)
        task.place = place
        task.labelIDs = labelIDs
        tasks.insert(task, at: doNext ? 0 : position(for: task))
        save()
    }

    /// Saves a task from the editor, which can be a new one.
    func save(_ task: TaskItem) {
        if index(of: task.id) == nil {
            tasks.insert(task, at: position(for: task))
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
            tasks.insert(task, at: min(index, position(for: task)))
        }
        save()
    }

    /// A task for a set day goes above those for any time, so that they don't keep it
    /// out of the island. After that, it stays wherever the person moves it.
    private func position(for task: TaskItem) -> Int {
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
                // The new one started with all its subtasks open.
                task.steps = task.steps.map { step in
                    var step = step
                    step.completedAt = step.completedAt ?? old.steps.first { $0.id == step.id }?.completedAt
                    return step
                }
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

    /// Does nothing when the subtask is already so, for the same reason as in `complete`.
    /// The task itself stays open after its last subtask.
    func setSubtask(_ id: Subtask.ID, of taskID: TaskItem.ID, done: Bool, now: Date = .now) {
        guard let index = index(of: taskID),
              let step = tasks[index].steps.firstIndex(where: { $0.id == id }),
              tasks[index].steps[step].isOpen == done
        else { return }
        tasks[index].steps[step].completedAt = done ? now : nil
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

    // MARK: - Projects

    func project(_ id: Project.ID?) -> Project? {
        projects.first { $0.id == id }
    }

    /// Where the task is filed. A deleted project counts as the inbox.
    func place(of task: TaskItem) -> TaskPlace {
        guard let project = project(task.projectID) else { return .inbox }
        let section = project.sections.first { $0.id == task.sectionID }
        return TaskPlace(projectID: project.id, sectionID: section?.id)
    }

    /// The unfinished tasks of a project, or of the inbox, in list order.
    func openTasks(in projectID: Project.ID?) -> [TaskItem] {
        openTasks.filter { place(of: $0).projectID == projectID }
    }

    /// Tasks without a section come first, then each section with its tasks. The tasks
    /// follow the order of the whole list. Set times and days don't change it here.
    func rows(in projectID: Project.ID?) -> [ProjectRow] {
        let bySection = Dictionary(grouping: openTasks(in: projectID)) { place(of: $0).sectionID }
        let sections = project(projectID)?.sections ?? []
        return (bySection[nil] ?? []).map(ProjectRow.task) + sections.flatMap { section in
            let tasks = section.isCollapsed == true ? [] : bySection[section.id] ?? []
            return [.section(section)] + tasks.map(ProjectRow.task)
        }
    }

    /// Saves a new project or one that was changed.
    func save(_ project: Project) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
        } else {
            projects.append(project)
        }
        save()
    }

    func moveProjects(from source: IndexSet, to destination: Int) {
        guard let moved = Self.moving(projects, from: source, to: destination) else { return }
        projects = moved
        save()
    }

    /// Unfinished tasks are deleted too, or go to the inbox. Finished ones always stay,
    /// so that they still count as done today.
    @discardableResult
    func deleteProject(_ id: Project.ID, keepingTasks: Bool) -> RemovedProject? {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return nil }
        let filed = tasks.enumerated().filter { $0.element.projectID == id }.map { (index: $0.offset, task: $0.element) }
        let deletedIDs = keepingTasks ? [] : Set(filed.map(\.task).filter(\.isOpen).map(\.id))
        let removed = RemovedProject(project: projects[index], index: index, tasks: filed, deletedIDs: deletedIDs)
        projects.remove(at: index)
        for item in filed { tasks[item.index].place = .inbox }
        tasks.removeAll { deletedIDs.contains($0.id) }
        save()
        return removed
    }

    func restore(_ removed: RemovedProject) {
        guard project(removed.project.id) == nil else { return }
        projects.insert(removed.project, at: min(removed.index, projects.endIndex))
        for item in removed.tasks {
            if let index = index(of: item.task.id) {
                tasks[index].place = item.task.place
            } else if removed.deletedIDs.contains(item.task.id) {
                tasks.insert(item.task, at: min(item.index, tasks.endIndex))
            }
        }
        save()
    }

    @discardableResult
    func deleteSection(_ id: ProjectSection.ID, in projectID: Project.ID) -> RemovedSection? {
        guard let projectIndex = projects.firstIndex(where: { $0.id == projectID }),
              let index = projects[projectIndex].sections.firstIndex(where: { $0.id == id })
        else { return nil }
        let section = projects[projectIndex].sections.remove(at: index)
        let taskIDs = Set(tasks.filter { $0.sectionID == id }.map(\.id))
        for index in tasks.indices where taskIDs.contains(tasks[index].id) { tasks[index].sectionID = nil }
        save()
        return RemovedSection(section: section, index: index, projectID: projectID, taskIDs: taskIDs)
    }

    func restore(_ removed: RemovedSection) {
        guard let projectIndex = projects.firstIndex(where: { $0.id == removed.projectID }) else { return }
        let end = projects[projectIndex].sections.endIndex
        projects[projectIndex].sections.insert(removed.section, at: min(removed.index, end))
        for index in tasks.indices
        where removed.taskIDs.contains(tasks[index].id) && tasks[index].place == TaskPlace(projectID: removed.projectID) {
            tasks[index].sectionID = removed.section.id
        }
        save()
    }

    /// Moves rows of `rows(in:)`. A task goes to the section it is dropped in. A section
    /// takes its tasks along.
    func moveRows(in projectID: Project.ID?, from source: IndexSet, to destination: Int) {
        let rows = rows(in: projectID)
        guard let dropped = Self.moving(rows, from: source, to: destination) else { return }
        let moved = source.map { rows[$0] }

        if moved.contains(where: { $0.section != nil }) {
            guard let index = projects.firstIndex(where: { $0.id == projectID }) else { return }
            projects[index].sections = dropped.compactMap(\.section)
            save()
            return
        }

        var waiting = Set(moved.map(\.id))
        for (place, row) in dropped.enumerated() where waiting.contains(row.id) {
            waiting.remove(row.id)
            let section = dropped[..<place].last { $0.section != nil }?.section
            let above = dropped[..<place].last?.task
            let below = dropped[(place + 1)...].first { !waiting.contains($0.id) }?.task
            move(row.id, below: above?.id, above: below?.id)
            guard let index = index(of: row.id) else { continue }
            tasks[index].sectionID = section?.id
            if let section, section.isCollapsed == true { setCollapsed(false, section.id, in: projectID) }
        }
        save()
    }

    /// Moves a task in the whole list no further than needed. The project shows only some
    /// of the tasks, and the order of the others must not change.
    private func move(_ id: TaskItem.ID, below aboveID: TaskItem.ID?, above belowID: TaskItem.ID?) {
        guard let index = index(of: id) else { return }
        let target: Int
        if let above = aboveID.flatMap(self.index(of:)), above > index {
            target = above
        } else if let below = belowID.flatMap(self.index(of:)), below < index {
            target = below
        } else {
            return
        }
        var task = tasks.remove(at: index)
        task.afterTaskID = nil
        tasks.insert(task, at: target)
    }

    func toggleCollapsed(_ section: ProjectSection, in projectID: Project.ID?) {
        setCollapsed(section.isCollapsed != true, section.id, in: projectID)
        save()
    }

    private func setCollapsed(_ isCollapsed: Bool, _ id: ProjectSection.ID, in projectID: Project.ID?) {
        guard let projectIndex = projects.firstIndex(where: { $0.id == projectID }),
              let index = projects[projectIndex].sections.firstIndex(where: { $0.id == id })
        else { return }
        projects[projectIndex].sections[index].isCollapsed = isCollapsed
    }

    /// Puts the project's most important tasks first, once. They trade places only with
    /// each other. Returns the tasks as they were, for `restoreOrder`, or nil if nothing changed.
    func sortByPriority(in projectID: Project.ID?) -> [TaskItem]? {
        let old = openTasks(in: projectID)
        func rank(_ task: TaskItem) -> Int { task.priority?.rawValue ?? Priority.allCases.count + 1 }
        let sorted = old.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
        guard sorted != old else { return nil }
        arrange(sorted.map { task in
            var task = task
            task.afterTaskID = nil
            return task
        })
        return old
    }

    func restoreOrder(_ old: [TaskItem]) { arrange(old) }

    /// Puts these tasks in this order, in the places that they have now. Everything else
    /// about them stays as it is now.
    private func arrange(_ wanted: [TaskItem]) {
        let ids = Set(wanted.map(\.id))
        var current = Dictionary(uniqueKeysWithValues: tasks.filter { ids.contains($0.id) }.map { ($0.id, $0) })
        for task in wanted { current[task.id]?.afterTaskID = task.afterTaskID }
        var ordered = wanted.compactMap { current[$0.id] }.makeIterator()
        tasks = tasks.map { ids.contains($0.id) ? ordered.next() ?? $0 : $0 }
        save()
    }

    /// Nil when the indices don't fit, which happens if the list changed during a drag.
    private static func moving<Element>(_ items: [Element], from source: IndexSet, to destination: Int) -> [Element]? {
        guard destination <= items.count, source.allSatisfy(items.indices.contains) else { return nil }
        let before = items.indices[..<destination].filter { !source.contains($0) }
        let after = items.indices[destination...].filter { !source.contains($0) }
        return (before + Array(source) + after).map { items[$0] }
    }

    // MARK: - Labels

    func labels(of task: TaskItem) -> [TaskLabel] {
        guard let ids = task.labelIDs else { return [] }
        return labels.filter { ids.contains($0.id) }
    }

    /// The unfinished tasks with a label, in list order.
    func openTasks(with labelID: TaskLabel.ID) -> [TaskItem] {
        openTasks.filter { $0.labelIDs?.contains(labelID) ?? false }
    }

    /// Saves a new label or one that was changed.
    func save(_ label: TaskLabel) {
        if let index = labels.firstIndex(where: { $0.id == label.id }) {
            labels[index] = label
        } else {
            labels.append(label)
        }
        save()
    }

    /// Finds a label by its name, or makes it.
    func label(named name: String, colorName: String) -> TaskLabel.ID {
        if let label = labels.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) { return label.id }
        let label = TaskLabel(name: name, colorName: colorName)
        save(label)
        return label.id
    }

    func moveLabels(from source: IndexSet, to destination: Int) {
        guard let moved = Self.moving(labels, from: source, to: destination) else { return }
        labels = moved
        save()
    }

    /// The tasks themselves stay.
    @discardableResult
    func deleteLabel(_ id: TaskLabel.ID) -> RemovedLabel? {
        guard let index = labels.firstIndex(where: { $0.id == id }) else { return nil }
        let label = labels.remove(at: index)
        let taskIDs = Set(tasks.filter { $0.labelIDs?.contains(id) ?? false }.map(\.id))
        for index in tasks.indices where taskIDs.contains(tasks[index].id) {
            tasks[index].labelIDs?.removeAll { $0 == id }
        }
        save()
        return RemovedLabel(label: label, index: index, taskIDs: taskIDs)
    }

    func restore(_ removed: RemovedLabel) {
        guard !labels.contains(where: { $0.id == removed.label.id }) else { return }
        labels.insert(removed.label, at: min(removed.index, labels.endIndex))
        for index in tasks.indices where removed.taskIDs.contains(tasks[index].id) {
            tasks[index].labelIDs = (tasks[index].labelIDs ?? []) + [removed.label.id]
        }
        save()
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
            let saved = try JSONDecoder().decode(SavedList.self, from: data)
            tasks = saved.tasks
            projects = saved.projects ?? []
            labels = saved.labels ?? []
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
            try JSONEncoder().encode(SavedList(tasks: tasks, projects: projects, labels: labels)).write(to: fileURL, options: .atomic)
            storageError = nil
        } catch {
            storageError = "Your tasks couldn’t be saved. \(error.localizedDescription)"
        }
    }
}
