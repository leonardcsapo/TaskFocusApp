import Foundation

/// Tasks are saved as JSON. Give any property added later an optional type, so
/// that lists saved by earlier versions still load.
struct TaskItem: Codable, Identifiable, Hashable {
    static let defaultMinutes = 30
    static let shortestMinutes = 5

    var id = UUID()
    var title: String
    /// Replaces the title in the compact island, where little text fits.
    var islandLabel: String?
    var notes: String?
    var completedAt: Date?
    /// Set for a task with a set start time. Other tasks fill the time around it.
    var startsAt: Date?
    /// Nil means the default length. Read `minutes` instead.
    var durationMinutes: Int?
    /// The timed task that this task was moved below. Without it, the task would
    /// go back to any free time before the timed one.
    var afterTaskID: UUID?

    var isOpen: Bool { completedAt == nil }
    var isTimed: Bool { startsAt != nil }

    var minutes: Int {
        get { max(Self.shortestMinutes, durationMinutes ?? Self.defaultMinutes) }
        set { durationMinutes = max(Self.shortestMinutes, newValue) }
    }

    var duration: TimeInterval { TimeInterval(minutes * 60) }

    var endsAt: Date? { startsAt?.addingTimeInterval(duration) }
}
