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
    private var dropped: [UUID]?

    /// The rows in the order to show them.
    func inOrder<Row: Identifiable>(_ entries: [Row]) -> [Row] where Row.ID == UUID {
        guard let dropped, dropped.count == entries.count else { return entries }
        let byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        let ordered = dropped.compactMap { byID[$0] }
        return ordered.count == entries.count ? ordered : entries
    }

    func move(
        _ rows: [DayPlan.Entry], from source: IndexSet, to destination: Int,
        in store: TaskStore, actions: TaskActions, now: Date
    ) {
        let ids = Set(rows.map(\.id))
        move(rows, from: source, to: destination) {
            store.movePlannedTasks(in: rows, from: source, to: destination, now: now)
            return store.plan(at: now).entries.map(\.id).filter(ids.contains)
        } onPutBack: {
            actions.explain("Tasks with a set time stay in time order")
        }
    }

    /// `save` makes the move and returns the order that came out of it.
    func move<Row: Identifiable>(
        _ rows: [Row], from source: IndexSet, to destination: Int,
        save: () -> [UUID], onPutBack: @escaping () -> Void = {}
    ) where Row.ID == UUID {
        var wanted = rows.map(\.id)
        wanted.move(fromOffsets: source, toOffset: destination)
        let kept = save()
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
            onPutBack()
        }
    }
}
