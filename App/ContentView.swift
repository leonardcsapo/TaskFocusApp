import SwiftUI

struct ContentView: View {
    let store: TaskStore
    let island: IslandController

    @State private var actions: TaskActions
    /// Planned times start from now, so both views follow this clock. It holds whole
    /// minutes, so that the views are redrawn only when a new one starts.
    @State private var now = Date.now.wholeMinute
    @State private var touchHold = TouchHold()
    @Environment(\.scenePhase) private var scenePhase

    init(store: TaskStore, island: IslandController) {
        self.store = store
        self.island = island
        _actions = State(initialValue: TaskActions(store: store))
    }

    var body: some View {
        TabView {
            Tab("Tasks", systemImage: "checklist") {
                TaskListView(store: store, island: island, actions: actions, now: now, touchHold: touchHold)
            }
            Tab("Today", systemImage: "sun.max") {
                TodayView(store: store, actions: actions, now: now, touchHold: touchHold)
            }
            Tab("Upcoming", systemImage: "calendar") {
                UpcomingView(store: store, actions: actions, now: now)
            }
            Tab("Day", systemImage: "calendar.day.timeline.left") {
                DayView(store: store, actions: actions, now: now)
            }
            Tab("Projects", systemImage: "folder") {
                ProjectsView(store: store, actions: actions, now: now, touchHold: touchHold)
            }
        }
        .sheet(item: $actions.editing) { task in
            TaskEditor(
                task: task,
                isNew: !store.tasks.contains { $0.id == task.id },
                place: store.place(of: task),
                projects: store.projects,
                onSave: store.save,
                onDelete: { actions.delete(task) }
            )
        }
        .sheet(item: $actions.rescheduling) { task in
            DateSheet(task: task) { actions.reschedule(task, to: $0) }
        }
        .sheet(item: $actions.filing) { task in
            ProjectSheet(task: task, store: store) { actions.file(task, in: $0) }
        }
        .task(id: actions.undo?.id) {
            guard actions.undo != nil, (try? await Task.sleep(for: .seconds(UndoOffer.seconds))) != nil else { return }
            actions.undo = nil
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                island.sync()
                await touchHold.waitUntilFree()
                now = Date.now.wholeMinute
                try? await Task.sleep(for: .seconds(now.addingTimeInterval(60).timeIntervalSinceNow))
            }
        }
        .onChange(of: store.tasks) { island.sync() }
    }
}
