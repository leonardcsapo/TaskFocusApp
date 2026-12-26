import ActivityKit
import Foundation

/// The task shown in the Dynamic Island and on the Lock Screen.
struct TaskActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Nil once every task is done.
        var taskID: String?
        var title: String
        /// Short text for the compact island.
        var label: String
        var followingTitle: String?
        var openCount: Int
        /// Set when the task has a set start time.
        var startsAt: Date?
        var endsAt: Date?
        var followingStartsAt: Date?
        /// Takes over at its start time.
        var upcoming: UpcomingTask?
        /// Set when the title is a subtask of the task.
        var subtaskID: String?
        /// Says which task the subtask belongs to.
        var detail: String?

        /// The app can't update the island at a set time. iOS does redraw it when its
        /// content goes stale, so that happens when the upcoming task starts.
        func current(isStale: Bool, now: Date = .now) -> ContentState {
            // The margin is for iOS drawing the stale view slightly early.
            guard isStale, let upcoming, upcoming.startsAt <= now.addingTimeInterval(60) else { return self }
            return ContentState(
                taskID: upcoming.taskID,
                title: upcoming.title,
                label: upcoming.label,
                followingTitle: taskID == nil ? nil : title,
                openCount: openCount,
                startsAt: upcoming.startsAt,
                endsAt: upcoming.endsAt,
                subtaskID: upcoming.subtaskID,
                detail: upcoming.detail
            )
        }
    }

    /// A task with a set start time, or one for tomorrow, which starts at midnight.
    struct UpcomingTask: Codable, Hashable {
        var taskID: String
        var title: String
        var label: String
        var startsAt: Date
        /// Nil for a task without a set time.
        var endsAt: Date?
        var subtaskID: String?
        var detail: String?
    }

    /// iOS ends a Live Activity after 8 hours, so its age decides when to replace it.
    var startedAt: Date
}
