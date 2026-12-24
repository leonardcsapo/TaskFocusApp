import SwiftUI

extension DayPlan.Entry {
    /// Such as "15:00–15:45", with the day in front when it isn't today.
    func times(now: Date) -> String {
        if Calendar.current.isDate(start, inSameDayAs: now) { return hours }
        return "\(start.relativeDay(now: now)), \(hours)"
    }

    var hours: String { (start..<end).formatted(date: .omitted, time: .shortened) }
}

extension Date {
    func relativeDay(now: Date, inSentence: Bool = false) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: self)
        ).day
        switch days {
        case 0: return inSentence ? "today" : "Today"
        case 1: return inSentence ? "tomorrow" : "Tomorrow"
        case -1: return inSentence ? "yesterday" : "Yesterday"
        default: return formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
    }

    var wholeMinute: Date {
        Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
    }

    /// The next full or half hour.
    var nextHalfHour: Date {
        let step: TimeInterval = 30 * 60
        return Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / step).rounded(.up) * step)
    }
}

extension RepeatRule {
    /// Such as "Every day" or "Every 2 weeks on Mon, Thu".
    var text: String {
        let every = interval > 1 ? "Every \(interval) \(unit.rawValue)s" : "Every \(unit.rawValue)"
        switch unit {
        case .day, .year:
            return every
        case .week:
            guard let weekdays, !weekdays.isEmpty else { return every }
            if interval == 1, weekdays.sorted() == Self.workdays { return "Every weekday" }
            let names = Self.weekdaysInOrder.filter(weekdays.contains).map {
                Calendar.current.shortWeekdaySymbols[$0 - 1]
            }.joined(separator: ", ")
            return interval == 1 ? "Every \(names)" : "\(every) on \(names)"
        case .month:
            return dayOfMonth.map { "\(every) on day \($0)" } ?? every
        }
    }

    /// From the first day of the week where the person lives.
    static var weekdaysInOrder: [Int] {
        (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 }
    }
}

/// Such as "45 min" or "1 hr, 30 min".
func lengthText(minutes: Int) -> String {
    Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
}
