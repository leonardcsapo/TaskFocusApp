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
    }

    /// iOS ends a Live Activity after 8 hours, so its age decides when to replace it.
    var startedAt: Date
}
