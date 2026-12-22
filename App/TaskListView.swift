import SwiftUI

struct TaskListView: View {
    let store: TaskStore
    let island: IslandController
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold

    @State private var showsDone = false
    /// Shows a drag handle on each task. Outside this mode, a task can still be
    /// moved by holding it first.
    @State private var editMode = EditMode.inactive

    var body: some View {
        let open = store.plan(at: now).entries
        let done = store.doneToday

        NavigationStack {
            List {
                IslandProblems(store: store, island: island)

                if !open.isEmpty {
                    Section {
                        ForEach(open) { entry in
                            row(for: entry, isNext: entry.id == open.first?.id)
                                .lab(!Lab.has(1)) { $0.moveDisabled(entry.task.isTimed) }
                        }
                        .onMove { source, destination in
                            store.movePlannedTasks(from: source, to: destination, now: now)
                        }
                    } footer: {
                        if open.count > 1 {
                            Text(orderHint(hasTimed: open.contains { $0.task.isTimed }))
                        }
                    }
                }

                if !done.isEmpty {
                    Section {
                        DisclosureGroup("Done today (\(done.count))", isExpanded: $showsDone) {
                            ForEach(done) { task in
                                DoneRow(task: task) { store.reopen(task.id) }
                            }
                        }
                    }
                }
            }
            .animation(.default, value: store.tasks)
            .overlay {
                if open.isEmpty && done.isEmpty {
                    ContentUnavailableView(
                        "No tasks yet",
                        systemImage: "checkmark.circle",
                        description: Text("The first task you add shows at the top of your iPhone.")
                    )
                }
            }
            .navigationTitle("Tasks")
            .toolbar {
                if open.count > 1 || editMode.isEditing {
                    Button(editMode.isEditing ? "Done" : "Reorder") {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                }
            }
            .environment(\.editMode, $editMode)
            .gesture(TouchWatcher(hold: touchHold))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    UndoToast(actions: actions)
                    AddTaskBar { title, doNext in store.add(title, doNext: doNext) }
                }
            }
        }
    }

    private func orderHint(hasTimed: Bool) -> String {
        let hint = editMode.isEditing
            ? "Drag the handles to change the order."
            : "To change the order, tap Reorder, or hold a task and drag it."
        return hasTimed ? hint + " Tasks with a set start time keep their time, and the others can go before or after them." : hint
    }

    private func row(for entry: DayPlan.Entry, isNext: Bool) -> some View {
        let task = entry.task
        return TaskRow(
            entry: entry,
            isNext: isNext,
            times: entry.times(now: now),
            isLate: entry.isLate(at: now),
            onComplete: { actions.complete(task) },
            onOpen: { actions.editing = task }
        )
        .swipeActions(edge: .leading) {
            Button("Done", systemImage: "checkmark") { actions.complete(task) }
                .tint(.green)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) { actions.delete(task) }
            if !isNext && !task.isTimed {
                Button("Do next", systemImage: "arrow.up.to.line") { store.doNext(task.id) }
                    .tint(.orange)
            }
        }
    }
}

private struct TaskRow: View {
    let entry: DayPlan.Entry
    let isNext: Bool
    let times: String
    let isLate: Bool
    let onComplete: () -> Void
    let onOpen: () -> Void

    private var task: TaskItem { entry.task }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onComplete) {
                Image(systemName: "circle")
                    .font(.title2)
                    .foregroundStyle(isNext ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Complete \(task.title)")

            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    if isNext {
                        Text("Next")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                    Text(task.title)
                        .font(isNext ? .headline : .body)
                        .foregroundStyle(.primary)
                    if let notes = task.notes {
                        Text(notes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    timeLine
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("task")
            .accessibilityHint("Opens the task for editing")
        }
        // Without this, a tap anywhere in the row would trigger both buttons.
        .buttonStyle(.plain)
    }

    private var timeLine: some View {
        HStack(spacing: 4) {
            if task.isTimed {
                Image(systemName: "lock.fill")
                    .imageScale(.small)
                    .accessibilityLabel("Set time")
            }
            Text(times)
            if isLate { Text("Late") }
        }
        .font(.caption)
        .foregroundStyle(isLate ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
    }
}

private struct DoneRow: View {
    let task: TaskItem
    let onReopen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onReopen) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reopen \(task.title)")

            Text(task.title)
                .strikethrough()
                .foregroundStyle(.secondary)
        }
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

/// Temporary: finds out what stops a move past a timed task.
enum Lab {
    static let off = UserDefaults.standard.string(forKey: "lab") ?? ""
    static func has(_ n: Int) -> Bool { off.contains("\(n)") }

    @MainActor static func seed(_ store: TaskStore) {
        guard let seed = UserDefaults.standard.string(forKey: "seed") else { return }
        for task in store.tasks { store.delete(task.id) }
        for part in seed.split(separator: ",") {
            let fields = part.split(separator: ":")
            var task = TaskItem(title: String(fields[0]))
            if fields.count > 1, let minutes = Double(fields[1]) {
                task.startsAt = Date.now.wholeMinute.addingTimeInterval(minutes * 60)
            }
            store.save(task)
        }
    }
}

extension View {
    @ViewBuilder func lab(_ on: Bool, _ change: (Self) -> some View) -> some View {
        if on { change(self) } else { self }
    }
}
