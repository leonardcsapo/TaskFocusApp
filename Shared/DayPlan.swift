import Foundation

/// Gives every unfinished task a time. Timed tasks stay at their start time. The
/// others follow each other in list order, from now on, in the free time between
/// the timed ones. A task that doesn't fit before a timed task waits until after it.
/// Tasks for a later day do the same on that day, from the morning on.
struct DayPlan: Equatable {
    struct Entry: Identifiable, Hashable {
        let task: TaskItem
        let start: Date

        var id: TaskItem.ID { task.id }
        var end: Date { start.addingTimeInterval(task.duration) }

        func isLate(at now: Date) -> Bool { task.isTimed && end <= now }
    }

    /// When tasks for a later day start.
    static let morningHour = 9
    /// A timed task this close counts as one for now, also when it is after midnight.
    private static let soon: TimeInterval = 6 * 60 * 60

    /// What can be done now: the next task, then the others by time.
    let entries: [Entry]
    /// Tasks for later days, by time.
    let later: [Entry]
    let next: Entry?

    var all: [Entry] { entries + later }

    init(tasks: [TaskItem], now: Date) {
        let today = CalendarDay(now)
        let open = tasks.filter(\.isOpen)
        let timed = open
            .compactMap { task in task.startsAt.map { Entry(task: task, start: $0) } }
            .sorted { $0.start < $1.start }
        let soonEnd = max(today.adding(days: 1).start, now.addingTimeInterval(Self.soon))
        let timedNow = timed.filter { $0.start < soonEnd }

        let flexible = open.filter { !$0.isTimed }
        let flexibleLater = flexible.filter { ($0.dueDay ?? today) > today }
        let flexibleNow = flexible.filter { ($0.dueDay ?? today) <= today }

        // Later days go first, because tasks without a day can fill the time around them.
        var busy = timed
        var plannedLater: [Entry] = []
        for (day, tasks) in Dictionary(grouping: flexibleLater, by: { $0.dueDay ?? today }).sorted(by: { $0.key < $1.key }) {
            let planned = Self.fill(tasks, from: day.at(hour: Self.morningHour), around: busy, anchors: [])
            plannedLater += planned
            busy = (busy + planned).sorted { $0.start < $1.start }
        }
        let plannedNow = Self.fill(flexibleNow, from: Self.roundedUp(now), around: busy, anchors: timedNow)

        let next: Entry?
        if let due = timedNow.first, due.start <= now {
            next = due
        } else if let first = plannedNow.first, !timedNow.contains(where: { $0.id == first.task.afterTaskID }) {
            // It is next even when it only fits after a timed task, because the
            // person put it first.
            next = first
        } else {
            next = timedNow.first
        }

        self.next = next
        entries = (next.map { [$0] } ?? []) + Self.byTime(timedNow + plannedNow).filter { $0.id != next?.id }
        later = Self.byTime(timed.filter { $0.start >= soonEnd } + plannedLater)
    }

    /// Plans `tasks` one after the other. `busy` is in order of time. A task that was
    /// moved below one of the `anchors` stays after it.
    private static func fill(
        _ tasks: [TaskItem], from start: Date, around busy: [Entry], anchors: [Entry]
    ) -> [Entry] {
        var free = start
        return tasks.map { task in
            var start = free
            if let earlier = anchors.first(where: { $0.id == task.afterTaskID }) {
                start = max(start, earlier.end)
            }
            for other in busy where other.end > start {
                if other.start >= start.addingTimeInterval(task.duration) { break }
                start = other.end
            }
            let entry = Entry(task: task, start: start)
            free = entry.end
            return entry
        }
    }

    private static func byTime(_ entries: [Entry]) -> [Entry] {
        entries.sorted {
            $0.start == $1.start ? $0.task.isTimed && !$1.task.isTimed : $0.start < $1.start
        }
    }

    /// When another task becomes the next one if nothing gets done, either because it
    /// starts or because its day begins.
    static func nextChange(
        of tasks: [TaskItem], after now: Date, within limit: TimeInterval
    ) -> (date: Date, entry: Entry)? {
        let current = DayPlan(tasks: tasks, now: now).next
        let midnight = CalendarDay(now).adding(days: 1).start
        let starts = tasks.filter(\.isOpen).compactMap(\.startsAt)
        let dates = Set(starts + [midnight]).filter { $0 > now && $0 <= now.addingTimeInterval(limit) }
        for date in dates.sorted() {
            if let next = DayPlan(tasks: tasks, now: date).next, next.id != current?.id {
                return (date, next)
            }
        }
        return nil
    }

    /// Timed tasks that share some of their time with another timed task.
    var overlapping: Set<TaskItem.ID> {
        let timed = all.filter(\.task.isTimed)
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
