import Foundation

/// Places tasks on one day of the timeline. Tasks at the same time go side by side.
struct TimelineLayout {
    struct Item: Identifiable, Equatable {
        let entry: DayPlan.Entry
        let column: Int
        let columnCount: Int

        var id: TaskItem.ID { entry.id }
    }

    /// Shorter tasks take the room of this many minutes, so that their title fits.
    static let shortestShown: TimeInterval = 15 * 60

    let items: [Item]

    init(entries: [DayPlan.Entry], day: DateInterval) {
        func shownEnd(_ entry: DayPlan.Entry) -> Date {
            max(entry.end, entry.start.addingTimeInterval(Self.shortestShown))
        }

        var items: [Item] = []
        var group: [(entry: DayPlan.Entry, column: Int)] = []
        var columnEnds: [Date] = []

        func closeGroup() {
            items += group.map { Item(entry: $0.entry, column: $0.column, columnCount: columnEnds.count) }
            group = []
            columnEnds = []
        }

        let shown = entries
            .filter { $0.start < day.end && $0.end > day.start }
            .sorted { $0.start < $1.start }
        for entry in shown {
            if let groupEnd = columnEnds.max(), groupEnd <= entry.start { closeGroup() }
            if let column = columnEnds.firstIndex(where: { $0 <= entry.start }) {
                columnEnds[column] = shownEnd(entry)
                group.append((entry, column))
            } else {
                columnEnds.append(shownEnd(entry))
                group.append((entry, columnEnds.count - 1))
            }
        }
        closeGroup()
        self.items = items
    }
}
