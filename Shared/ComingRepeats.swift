import Foundation

/// The days on which repeating tasks come back after their current time. These are only
/// shown: a task gets its next day for real when it is ticked off.
struct ComingRepeats {
    struct Item: Identifiable, Hashable {
        let entry: DayPlan.Entry
        /// The task that repeats, which is the one to edit.
        let original: TaskItem

        var id: TaskItem.ID { entry.id }
    }

    private struct Occurrence {
        let task: TaskItem
        let original: TaskItem
    }

    private let plan: DayPlan
    private let byDay: [CalendarDay: [Occurrence]]

    var days: Set<CalendarDay> { Set(byDay.keys) }

    init(tasks: [TaskItem], plan: DayPlan, now: Date, through last: CalendarDay) {
        var byDay: [CalendarDay: [Occurrence]] = [:]
        for task in tasks where task.isOpen {
            // As if the task were ticked off now, and then on each of its days.
            guard let rule = task.repeats, let next = task.nextOccurrence(doneAt: now), var day = next.day else { continue }
            while day <= last {
                var copy = next
                copy.id = task.id.combined(with: day)
                copy.schedule(on: day, at: task.startsAt)
                byDay[day, default: []].append(Occurrence(task: copy, original: task))
                day = rule.next(after: day, done: day)
            }
        }
        self.plan = plan
        self.byDay = byDay
    }

    /// By time. Those without a set start time take the free time from the morning on.
    func items(on day: CalendarDay) -> [Item] {
        guard let occurrences = byDay[day] else { return [] }
        let timed = occurrences.compactMap { occurrence in
            occurrence.task.startsAt.map { DayPlan.Entry(task: occurrence.task, start: $0) }
        }
        let flexible = DayPlan.fill(
            occurrences.map(\.task).filter { !$0.isTimed },
            from: day.at(hour: DayPlan.morningHour),
            around: (plan.all + timed).sorted { $0.start < $1.start },
            anchors: []
        )
        let originals = Dictionary(uniqueKeysWithValues: occurrences.map { ($0.task.id, $0.original) })
        return (timed + flexible)
            .sorted { $0.start < $1.start }
            .compactMap { entry in originals[entry.id].map { Item(entry: entry, original: $0) } }
    }
}

private extension UUID {
    /// The same id each time for the same day, so that the views can follow it.
    func combined(with day: CalendarDay) -> UUID {
        var bytes = uuid
        bytes.0 ^= UInt8(truncatingIfNeeded: day.year)
        bytes.1 ^= UInt8(truncatingIfNeeded: day.year >> 8)
        bytes.2 ^= UInt8(truncatingIfNeeded: day.month)
        bytes.3 ^= UInt8(truncatingIfNeeded: day.day)
        return UUID(uuid: bytes)
    }
}
