import Foundation

/// How often a task comes back after it is done.
struct RepeatRule: Codable, Hashable {
    enum Unit: String, Codable, CaseIterable {
        case day, week, month, year
    }

    static let workdays = [2, 3, 4, 5, 6]

    var unit: Unit
    var interval = 1
    /// For weeks: the days it falls on, where 1 is Sunday.
    var weekdays: [Int]?
    /// For months and years: the day of the month it is meant for. Without it, a task
    /// for the 31st would stay on the 28th after February.
    var dayOfMonth: Int?

    /// The same rule, tied to the day that the person picked.
    func anchored(to day: CalendarDay) -> RepeatRule {
        var rule = self
        rule.interval = max(1, interval)
        rule.weekdays = nil
        rule.dayOfMonth = nil
        switch unit {
        case .day: break
        case .week: rule.weekdays = (weekdays ?? []).isEmpty ? [day.weekday] : weekdays?.sorted()
        case .month, .year: rule.dayOfMonth = day.day
        }
        return rule
    }

    /// The first day on or after `day` that fits the rule.
    func first(from day: CalendarDay) -> CalendarDay {
        guard unit == .week, let weekdays, !weekdays.isEmpty else { return day }
        return (0..<7).map(day.adding(days:)).first { weekdays.contains($0.weekday) } ?? day
    }

    /// The next day after `day`. Days up to `done`, when the task was finished, are
    /// skipped, so that a late task doesn't come back once for every day it was late.
    func next(after day: CalendarDay, done: CalendarDay) -> CalendarDay {
        var next = step(from: day)
        while next <= done { next = step(from: next) }
        return next
    }

    private func step(from day: CalendarDay) -> CalendarDay {
        let interval = max(1, interval)
        switch unit {
        case .day:
            return day.adding(days: interval)
        case .week:
            let firstWeekday = Calendar.current.firstWeekday
            let daysIntoWeek = (day.weekday - firstWeekday + 7) % 7
            let wanted = weekdays ?? [day.weekday]
            let thisWeek = (1..<8).prefix(6 - daysIntoWeek).map(day.adding(days:))
            if let next = thisWeek.first(where: { wanted.contains($0.weekday) }) { return next }
            return first(from: day.adding(days: 7 * interval - (weekdays == nil ? 0 : daysIntoWeek)))
        case .month:
            return day.adding(months: interval, dayOfMonth: dayOfMonth ?? day.day)
        case .year:
            return day.adding(months: 12 * interval, dayOfMonth: dayOfMonth ?? day.day)
        }
    }
}
