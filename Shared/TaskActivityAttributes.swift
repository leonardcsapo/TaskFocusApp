import ActivityKit

/// The task shown in the Dynamic Island and on the Lock Screen.
struct TaskActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
    }
}
