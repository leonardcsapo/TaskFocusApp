import ActivityKit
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
            store.save(task)
        }
    }

    /// Starts another Live Activity when a test asks for it with `-uiTestSecondActivity`, so
    /// that iOS shrinks both to bubbles, as it does when another app uses the island.
    static func startSecondActivity() async {
        guard ProcessInfo.processInfo.arguments.contains("-uiTestSecondActivity") else { return }
        for _ in 0..<60 {
            let running = Activity<TaskActivityAttributes>.activities
            if running.count > 1 { return }
            if let first = running.first {
                _ = try? Activity.request(
                    attributes: TaskActivityAttributes(startedAt: .now), content: first.content
                )
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }
}
