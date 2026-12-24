import Foundation

/// A named group of tasks. Tasks without one are in the inbox. As with `TaskItem`, give
/// any property added later an optional type, so that saved lists still load.
struct Project: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    /// A `ProjectColor`. Kept as text, so that an unknown color can't make the list unreadable.
    var colorName: String?
    var sections: [ProjectSection] = []
}

/// A part of a project, such as "Kitchen" in "Home".
struct ProjectSection: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var isCollapsed: Bool?
}

/// Where a task is filed. Nil for both means the inbox.
struct TaskPlace: Hashable {
    static let inbox = TaskPlace()

    var projectID: Project.ID?
    var sectionID: ProjectSection.ID?
}

enum Priority: Int, CaseIterable {
    case first = 1, second, third
}

/// A line in the view of one project: a task, or the header of a section.
enum ProjectRow: Identifiable, Hashable {
    case task(TaskItem)
    case section(ProjectSection)

    var id: UUID {
        switch self {
        case .task(let task): task.id
        case .section(let section): section.id
        }
    }

    var task: TaskItem? {
        if case .task(let task) = self { task } else { nil }
    }

    var section: ProjectSection? {
        if case .section(let section) = self { section } else { nil }
    }
}

/// What it takes to undo deleting a project.
struct RemovedProject {
    let project: Project
    let index: Int
    /// The project's tasks as they were, with their index in the whole list.
    let tasks: [(index: Int, task: TaskItem)]
    let deletedIDs: Set<TaskItem.ID>
}

/// What it takes to undo deleting a section. Its tasks stay in the project.
struct RemovedSection {
    let section: ProjectSection
    let index: Int
    let projectID: Project.ID
    let taskIDs: Set<TaskItem.ID>
}
