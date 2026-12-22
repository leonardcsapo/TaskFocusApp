import Foundation

/// Lets a UI test start with a set list instead of typing it. The app only does this
/// when a test starts it with `-uiTestTasks "Title,Title:minutes until its start"`.
@MainActor
enum UITestTasks {
    static func load(into store: TaskStore) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "-uiTestTasks"), flag + 1 < arguments.count else { return }

        for task in store.tasks { store.delete(task.id) }
        for item in arguments[flag + 1].split(separator: ",") {
            let parts = item.split(separator: ":")
            var task = TaskItem(title: String(parts[0]))
            if parts.count > 1, let minutes = Double(parts[1]) {
                task.startsAt = Date.now.wholeMinute.addingTimeInterval(minutes * 60)
            }
            if parts.count > 1, parts[1] == "done" { task.completedAt = .now }
            store.save(task)
        }
    }
}
