import SwiftUI

struct TaskListView: View {
    let store: TaskStore
    let island: IslandController
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold

    @State private var repair = ListRepair()
    @State private var movedRows = MovedRows()
    /// A new number builds the list again.
    @State private var listVersion = 0
    /// Shows a drag handle on each task. Outside this mode, a task can still be
    /// moved by holding it first.
    @State private var editMode = EditMode.inactive

    var body: some View {
        let plan = store.plan(at: now)
        let open = movedRows.inOrder(plan.entries)
        let done = store.doneToday

        NavigationStack {
            List {
                IslandProblems(store: store, island: island)

                if !open.isEmpty {
                    Section {
                        ForEach(open) { entry in
                            TaskRow(entry: entry, isNext: entry.id == plan.next?.id, now: now, store: store, actions: actions)
                        }
                        // Don't use moveDisabled on timed tasks: such a row makes no space
                        // for others, so nothing could be dropped below it.
                        .onMove { source, destination in
                            movedRows.move(open, from: source, to: destination, in: store, actions: actions, now: now)
                        }
                    } footer: {
                        if open.count > 1 {
                            Text(orderHint(hasTimed: open.contains { $0.task.isTimed }))
                        }
                    }
                }

                if !plan.later.isEmpty {
                    Section("Later") {
                        ForEach(plan.later) { entry in
                            TaskRow(entry: entry, now: now, store: store, actions: actions)
                        }
                    }
                }

                DoneTodaySection(tasks: done) { store.reopen($0.id) }
            }
            .animation(.default, value: store.tasks)
            .overlay {
                if plan.all.isEmpty && done.isEmpty {
                    ContentUnavailableView(
                        "No tasks yet",
                        systemImage: "checkmark.circle",
                        description: Text("The first task you add shows at the top of your iPhone.")
                    )
                }
            }
            .navigationTitle("Tasks")
            .toolbar {
                if open.count > 1 || editMode.isEditing { ReorderButton(editMode: $editMode) }
            }
            .environment(\.editMode, $editMode)
            .id(listVersion)
            .gesture(TouchWatcher(hold: touchHold, repair: repair))
            .onAppear { repair.onBroken = { listVersion += 1 } }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    UndoToast(actions: actions)
                    AddTaskBar(
                        prompt: "Add a task",
                        onAdd: { title, doNext in store.add(title, doNext: doNext) },
                        onDetails: { title in actions.addTask(title: title, on: nil) }
                    )
                }
            }
        }
    }

    private func orderHint(hasTimed: Bool) -> String {
        let hint = editMode.isEditing
            ? "Drag the handles to change the order."
            : "To change the order, tap Reorder, or hold a task and drag it."
        return hasTimed ? hint + " Tasks with a set start time keep their time." : hint
    }
}

/// Explains why the task isn't showing in the island, or why the list isn't saved.
private struct IslandProblems: View {
    let store: TaskStore
    let island: IslandController
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let message = store.storageError {
            Section { problem(message) }
        }
        if !Self.extensionInstalled {
            Section {
                problem("The island part of the app is missing. Install it again with “Remove app extensions” turned off.")
            }
        } else if !island.activitiesEnabled {
            Section {
                problem("Live Activities are off, so your next task can’t show in the island.")
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        } else if let message = island.errorMessage {
            Section { problem("Your next task couldn’t be shown in the island. \(message)") }
        }
    }

    private func problem(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.subheadline)
    }

    /// Sideloading tools can strip app extensions, and the island view is one.
    private static let extensionInstalled: Bool = {
        guard let folder = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return false }
        return items.contains { $0.pathExtension == "appex" }
    }()
}
