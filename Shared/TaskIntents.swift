import AppIntents
import Foundation

// iOS runs a LiveActivityIntent in the app's own process, even when the button is
// in the widget extension. That is how Done reaches the task list without an App Group.

/// The Done button in the island and on the Lock Screen.
struct CompleteTaskIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Complete Task"
    static let isDiscoverable = false

    @Parameter(title: "Task ID")
    var taskID: String

    /// Only this subtask is ticked off when it is set.
    @Parameter(title: "Subtask ID")
    var subtaskID: String?

    init() {}

    init(taskID: String, subtaskID: String?) {
        self.taskID = taskID
        self.subtaskID = subtaskID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: taskID) {
            if let subtaskID {
                if let step = UUID(uuidString: subtaskID) { TaskStore.shared.setSubtask(step, of: id, done: true) }
            } else {
                TaskStore.shared.complete(id)
            }
        }
        await IslandController.shared.sync().value
        return .result()
    }
}

/// Brings the island back without opening the app, for example from a morning automation.
struct ShowNextTaskIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Show Next Task"
    static let description = IntentDescription("Shows your next task in the Dynamic Island and on the Lock Screen.")

    @MainActor
    func perform() async throws -> some IntentResult {
        await IslandController.shared.sync().value
        return .result()
    }
}
