import Foundation
import Observation

/// What the list and the day view both do with a task.
@MainActor
@Observable
final class TaskActions {
    var editing: TaskItem?
    var undo: UndoOffer?
    private let store: TaskStore

    init(store: TaskStore) {
        self.store = store
    }

    func complete(_ task: TaskItem) {
        store.complete(task.id)
        undo = UndoOffer(message: "“\(task.title)” done") { [store] in store.reopen(task.id) }
    }

    func delete(_ task: TaskItem) {
        guard let index = store.delete(task.id) else { return }
        undo = UndoOffer(message: "“\(task.title)” deleted") { [store] in store.restore(task, at: index) }
    }

    func setStart(of task: TaskItem, to start: Date) {
        guard task.startsAt != start else { return }
        var changed = task
        changed.startsAt = start
        changed.afterTaskID = nil
        store.update(changed)
        let time = start.formatted(date: .omitted, time: .shortened)
        undo = UndoOffer(message: "“\(task.title)” set to \(time)") { [store] in store.update(task) }
    }

    func addTask(at start: Date) {
        editing = TaskItem(title: "", startsAt: start)
    }
}
