import SwiftUI

/// Moves tasks in a list, and puts them back when the plan doesn't keep the new order,
/// such as after swapping two tasks with a set time.
///
/// SwiftUI shows the new order by itself as soon as a row is dropped. When the plan stays
/// as it was, SwiftUI sees no change and leaves the row in the wrong place until the list
/// is next redrawn. So this first shows the order as dropped, and then the real one.
@MainActor
@Observable
final class MovedRows {
    private var dropped: [TaskItem.ID]?

    /// The entries in the order to show them.
    func inOrder(_ entries: [DayPlan.Entry]) -> [DayPlan.Entry] {
        guard let dropped, dropped.count == entries.count else { return entries }
        let byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let ordered = dropped.compactMap { byID[$0] }
        return ordered.count == entries.count ? ordered : entries
    }

    func move(
        _ rows: [DayPlan.Entry], from source: IndexSet, to destination: Int,
        in store: TaskStore, actions: TaskActions, now: Date
    ) {
        var wanted = rows.map(\.id)
        wanted.move(fromOffsets: source, toOffset: destination)
        store.movePlannedTasks(in: rows, from: source, to: destination, now: now)
        let kept = store.plan(at: now).entries.map(\.id).filter(wanted.contains)
        guard kept != wanted else {
            dropped = nil
            return
        }

        dropped = wanted
        Task {
            // Lets the row land first.
            try? await Task.sleep(for: .seconds(0.35))
            guard dropped == wanted else { return }
            withAnimation { dropped = nil }
            actions.explain("Tasks with a set time stay in time order")
        }
    }
}
