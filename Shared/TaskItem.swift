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
    /// The day of a task without a set start time. Read `day` instead, which also
    /// covers tasks with one.
    var dueDay: CalendarDay?
    var repeats: RepeatRule?
    /// On a finished repeating task: the task that took its place.
    var nextOccurrenceID: UUID?
    /// Read `TaskStore.place(of:)` instead, which leaves out deleted projects and sections.
    var projectID: Project.ID?
    var sectionID: ProjectSection.ID?
    /// Read `priority` instead.
    var priorityLevel: Int?
    /// Read `steps` instead.
    var subtasks: [Subtask]?
    /// Read `TaskStore.labels(of:)` instead, which leaves out deleted labels.
    var labelIDs: [TaskLabel.ID]?

    var isOpen: Bool { completedAt == nil }
    var isTimed: Bool { startsAt != nil }

    var minutes: Int {
        get { max(Self.shortestMinutes, durationMinutes ?? Self.defaultMinutes) }
        set { durationMinutes = max(Self.shortestMinutes, newValue) }
    }

    var duration: TimeInterval { TimeInterval(minutes * 60) }

    /// Nil means no priority. It is only a mark, and doesn't change the order by itself.
    var priority: Priority? {
        get { priorityLevel.flatMap(Priority.init) }
        set { priorityLevel = newValue?.rawValue }
    }

    var steps: [Subtask] {
        get { subtasks ?? [] }
        set { subtasks = newValue.isEmpty ? nil : newValue }
    }

    var place: TaskPlace {
        get { TaskPlace(projectID: projectID, sectionID: sectionID) }
        set {
            projectID = newValue.projectID
            sectionID = newValue.sectionID
        }
    }

    /// The day the task is for. Nil means any time.
    var day: CalendarDay? { startsAt.map { CalendarDay($0) } ?? dueDay }

    /// Sets the day and, optionally, a start time on it.
    mutating func schedule(on day: CalendarDay?, at time: Date? = nil) {
        startsAt = day.flatMap { day in time.map(day.at) }
        dueDay = startsAt == nil ? day : nil
        if startsAt != nil { afterTaskID = nil }
        if day == nil { repeats = nil }
    }

    /// The task that takes over once this one is done. Until 4:00, the night still
    /// counts as the day before, so a habit ticked off after midnight isn't skipped
    /// on the new day.
    func nextOccurrence(doneAt now: Date) -> TaskItem? {
        guard let repeats, let day else { return nil }
        let doneDay = CalendarDay(now.addingTimeInterval(-4 * 60 * 60))
        var next = self
        next.id = UUID()
        next.completedAt = nil
        next.nextOccurrenceID = nil
        next.afterTaskID = nil
        next.steps = steps.map { step in
            var step = step
            step.completedAt = nil
            return step
        }
        next.schedule(on: repeats.next(after: day, done: doneDay), at: startsAt)
        return next
    }

    var endsAt: Date? { startsAt?.addingTimeInterval(duration) }
}
