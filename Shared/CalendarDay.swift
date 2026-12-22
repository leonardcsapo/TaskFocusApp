import Foundation

/// A date without a time, such as a due date. It stays the same day in every time zone.
struct CalendarDay: Hashable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    /// For counting days, where clock changes must not get in the way.
    private static let counting: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private static var local: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day it is at `date` in the current time zone.
    init(_ date: Date) {
        self.init(date, in: Self.local)
    }

    private init(_ date: Date, in calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    private var components: DateComponents { DateComponents(year: year, month: month, day: day) }
    private var countingDate: Date { Self.counting.date(from: components) ?? .distantPast }

    /// Midnight in the current time zone.
    var start: Date { Self.local.date(from: components).map(Self.local.startOfDay) ?? .distantPast }

    /// The same time of day as `time`, on this day.
    func at(_ time: Date) -> Date {
        let parts = Self.local.dateComponents([.hour, .minute], from: time)
        return at(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    func at(hour: Int, minute: Int = 0) -> Date {
        Self.local.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }

    /// 1 is Sunday, as in `Calendar`.
    var weekday: Int { Self.counting.component(.weekday, from: countingDate) }

    func adding(days: Int) -> CalendarDay {
        CalendarDay(countingDate.addingTimeInterval(TimeInterval(days) * 24 * 60 * 60), in: Self.counting)
    }

    /// Uses the last day of a month that is too short for `dayOfMonth`.
    func adding(months: Int, dayOfMonth: Int) -> CalendarDay {
        let count = year * 12 + month - 1 + months
        let first = CalendarDay(year: count / 12, month: count % 12 + 1, day: 1)
        let length = Self.counting.range(of: .day, in: .month, for: first.countingDate)?.count ?? 28
        return CalendarDay(year: first.year, month: first.month, day: min(dayOfMonth, length))
    }

    static func < (a: CalendarDay, b: CalendarDay) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }
}

/// Saved as text, such as "2026-12-22".
extension CalendarDay: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "“\(text)” isn’t a date.")
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let text = [year, month, day].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: "-")
        try container.encode(text)
    }
}
