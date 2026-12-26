import Foundation

/// A step of a task. It has no date or time of its own.
struct Subtask: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var completedAt: Date?

    var isOpen: Bool { completedAt == nil }
}

/// A mark that tasks from different projects can share, such as "Errand".
struct TaskLabel: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    /// A `ProjectColor`, kept as text as in `Project`.
    var colorName: String?
}

/// What it takes to undo deleting a label.
struct RemovedLabel {
    let label: TaskLabel
    let index: Int
    let taskIDs: Set<TaskItem.ID>
}

/// What to do now for a task: its first open subtask, or else the task itself.
struct Objective: Equatable {
    let title: String
    /// Nil when the objective is the task itself.
    let subtaskID: Subtask.ID?
    /// Such as "Clean the oven, 1 of 3". Nil for a task without subtasks.
    let detail: String?
    /// What comes after it within the same task.
    let followingTitle: String?

    init(_ task: TaskItem) {
        let steps = task.steps
        let open = steps.filter(\.isOpen)
        if let step = open.first {
            title = step.title
            subtaskID = step.id
            let number = (steps.firstIndex(of: step) ?? 0) + 1
            detail = "\(task.title.prefix(60)), \(number) of \(steps.count)"
            // After the last step, the task itself is still to be ticked off.
            followingTitle = open.count > 1 ? open[1].title : task.title
        } else {
            title = task.title
            subtaskID = nil
            detail = steps.isEmpty ? nil : steps.count == 1 ? "Subtask done" : "All \(steps.count) subtasks done"
            followingTitle = nil
        }
    }
}
