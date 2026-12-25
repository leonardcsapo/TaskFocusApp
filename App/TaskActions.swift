import Foundation
import Observation

/// What the list and the day view both do with a task.
@MainActor
@Observable
final class TaskActions {
    var editing: TaskItem?
    var rescheduling: TaskItem?
    /// The task to pick a project for.
    var filing: TaskItem?
    var undo: UndoOffer?
    private let store: TaskStore

    init(store: TaskStore) {
        self.store = store
    }

    func complete(_ task: TaskItem) {
        let next = store.complete(task.id)
        let back = next?.day.map { ", back \($0.start.relativeDay(now: .now, inSentence: true))" } ?? ""
        undo = UndoOffer(message: "“\(task.title)” done\(back)") { [store] in store.reopen(task.id) }
    }

    func delete(_ task: TaskItem) {
        guard let index = store.delete(task.id) else { return }
        undo = UndoOffer(message: "“\(task.title)” deleted") { [store] in store.restore(task, at: index) }
    }

    /// Doesn't replace an offer to undo something.
    func explain(_ message: String) {
        guard undo?.action == nil else { return }
        undo = UndoOffer(message: message)
    }

    func setStart(of task: TaskItem, to start: Date) {
        guard task.startsAt != start else { return }
        var changed = task
        changed.schedule(on: CalendarDay(start), at: start)
        store.update(changed)
        let time = start.formatted(date: .omitted, time: .shortened)
        undo = UndoOffer(message: "“\(task.title)” set to \(time)") { [store] in store.update(task) }
    }

    /// Keeps the time of a task with a set start time.
    func reschedule(_ task: TaskItem, to day: CalendarDay?) {
        guard task.day != day else { return }
        var changed = task
        changed.schedule(on: day, at: task.startsAt)
        store.update(changed)
        let place = day.map { "moved to \($0.start.relativeDay(now: .now, inSentence: true))" } ?? "has no date now"
        undo = UndoOffer(message: "“\(task.title)” \(place)") { [store] in store.update(task) }
    }

    /// A start time that has already passed is dropped, or the task would be late again.
    func moveToToday(_ tasks: [TaskItem]) {
        let today = CalendarDay(.now)
        for task in tasks {
            var changed = task
            changed.schedule(on: today, at: task.startsAt.flatMap { today.at($0) > .now ? $0 : nil })
            store.update(changed)
        }
        let message = tasks.count == 1 ? "1 task moved to today" : "\(tasks.count) tasks moved to today"
        undo = UndoOffer(message: message) { [store] in
            for task in tasks { store.update(task) }
        }
    }

    func addTask(at start: Date) {
        editing = TaskItem(title: "", startsAt: start)
    }

    func addTask(title: String = "", on day: CalendarDay?, in place: TaskPlace = .inbox, labelIDs: [TaskLabel.ID]? = nil) {
        var task = TaskItem(title: title, dueDay: day)
        task.place = place
        task.labelIDs = labelIDs
        editing = task
    }

    // MARK: - Projects and labels

    func file(_ task: TaskItem, in place: TaskPlace) {
        guard store.place(of: task) != place else { return }
        var changed = task
        changed.place = place
        store.update(changed)
        let name = store.project(place.projectID)?.name ?? "Inbox"
        undo = UndoOffer(message: "“\(task.title)” moved to \(name)") { [store] in store.update(task) }
    }

    func delete(_ project: Project, keepingTasks: Bool) {
        guard let removed = store.deleteProject(project.id, keepingTasks: keepingTasks) else { return }
        undo = UndoOffer(message: "“\(project.name)” deleted") { [store] in store.restore(removed) }
    }

    func delete(_ section: ProjectSection, in projectID: Project.ID) {
        guard let removed = store.deleteSection(section.id, in: projectID) else { return }
        let kept = removed.taskIDs.isEmpty ? "" : ", tasks kept"
        undo = UndoOffer(message: "“\(section.name)” deleted\(kept)") { [store] in store.restore(removed) }
    }

    func delete(_ label: TaskLabel) {
        guard let removed = store.deleteLabel(label.id) else { return }
        undo = UndoOffer(message: "Label “\(label.name)” deleted") { [store] in store.restore(removed) }
    }

    func sortByPriority(in projectID: Project.ID?) {
        guard let old = store.sortByPriority(in: projectID) else {
            explain("Already in order of priority")
            return
        }
        undo = UndoOffer(message: "Sorted by priority") { [store] in store.restoreOrder(old) }
    }
}
