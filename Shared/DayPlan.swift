import Foundation

/// Gives every unfinished task a time. Timed tasks stay at their start time. The
/// others follow each other in list order, from now on, in the free time between
/// the timed ones. A task that doesn't fit before a timed task waits until after it.
struct DayPlan: Equatable {
    struct Entry: Identifiable, Hashable {
        let task: TaskItem
        let start: Date

        var id: TaskItem.ID { task.id }
        var end: Date { start.addingTimeInterval(task.duration) }

        func isLate(at now: Date) -> Bool { task.isTimed && end <= now }
    }

    /// The next task, then the others by time.
    let entries: [Entry]

    var next: Entry? { entries.first }

    init(tasks: [TaskItem], now: Date) {
        let open = tasks.filter(\.isOpen)
        let timed = open
            .compactMap { task in task.startsAt.map { Entry(task: task, start: $0) } }
            .sorted { $0.start < $1.start }

        var flexible: [Entry] = []
        var free = Self.roundedUp(now)
        for task in open where !task.isTimed {
            var start = free
            if let earlier = timed.first(where: { $0.id == task.afterTaskID }) {
                start = max(start, earlier.end)
            }
            for busy in timed where busy.end > start {
                if busy.start >= start.addingTimeInterval(task.duration) { break }
                start = busy.end
            }
            let entry = Entry(task: task, start: start)
            flexible.append(entry)
            free = entry.end
        }

        let next: Entry?
        if let due = timed.first, due.start <= now {
            next = due
        } else if let first = flexible.first, !timed.contains(where: { $0.id == first.task.afterTaskID }) {
            // It is next even when it only fits after a timed task, because the
            // person put it first.
            next = first
        } else {
            next = timed.first
        }

        let byTime = (timed + flexible).sorted {
            $0.start == $1.start ? $0.task.isTimed && !$1.task.isTimed : $0.start < $1.start
        }
        entries = (next.map { [$0] } ?? []) + byTime.filter { $0.id != next?.id }
    }

    /// The first timed task that is still to start.
    func nextTimed(after now: Date) -> Entry? {
        entries.filter { $0.task.isTimed && $0.start > now }.min { $0.start < $1.start }
    }

    /// Timed tasks that share some of their time with another timed task.
    var overlapping: Set<TaskItem.ID> {
        let timed = entries.filter(\.task.isTimed)
        return Set(timed.filter { entry in
            timed.contains { $0.id != entry.id && $0.start < entry.end && entry.start < $0.end }
        }.map(\.id))
    }

    /// Whole five minutes, so that planned times are easy to read.
    private static func roundedUp(_ date: Date) -> Date {
        let step: TimeInterval = 5 * 60
        return Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.up) * step)
    }
}
