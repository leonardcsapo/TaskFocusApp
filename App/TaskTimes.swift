import SwiftUI

extension DayPlan.Entry {
    /// Such as "15:00–15:45", with the day in front when it isn't today.
    func times(now: Date) -> String {
        let times = (start..<end).formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDate(start, inSameDayAs: now) { return times }
        return "\(start.relativeDay(now: now)), \(times)"
    }
}

extension Date {
    func relativeDay(now: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: self)
        ).day
        switch days {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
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

/// Such as "45 min" or "1 hr, 30 min".
func lengthText(minutes: Int) -> String {
    Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
}
