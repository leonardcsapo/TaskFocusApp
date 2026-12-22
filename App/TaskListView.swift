import SwiftUI

struct TaskListView: View {
    let store: TaskStore
    let island: IslandController

    @State private var editing: TaskItem?
    @State private var undo: UndoOffer?
    @State private var showsDone = false
    /// Shows a drag handle on each task. Outside this mode, a task can still be
    /// moved by holding it first.
    @State private var editMode = EditMode.inactive
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let open = store.openTasks
        let done = store.doneToday

        NavigationStack {
            List {
                IslandProblems(store: store, island: island)

                if !open.isEmpty {
                    Section {
                        ForEach(open) { task in
                            row(for: task, isNext: task.id == open.first?.id)
                        }
                        .onMove { source, destination in
                            store.moveOpenTasks(from: source, to: destination)
                        }
                    } footer: {
                        if open.count > 1 {
                            Text(editMode.isEditing
                                ? "Drag the handles to change the order."
                                : "To change the order, tap Reorder, or hold a task and drag it.")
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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    if let undo {
                        UndoToast(offer: undo) { self.undo = nil }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    AddTaskBar { title, doNext in store.add(title, doNext: doNext) }
                }
                .animation(.default, value: undo?.id)
            }
        }
        .sheet(item: $editing) { task in
            TaskEditor(task: task, onSave: store.update, onDelete: { delete(task) })
        }
        .task(id: undo?.id) {
            guard undo != nil, (try? await Task.sleep(for: .seconds(5))) != nil else { return }
            undo = nil
        }
        .onChange(of: store.tasks) { island.sync() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { island.sync() }
        }
    }

    private func row(for task: TaskItem, isNext: Bool) -> some View {
        TaskRow(
            task: task,
            isNext: isNext,
            onComplete: { complete(task) },
            onOpen: { editing = task }
        )
        .swipeActions(edge: .leading) {
            Button("Done", systemImage: "checkmark") { complete(task) }
                .tint(.green)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(task) }
            if !isNext {
                Button("Do next", systemImage: "arrow.up.to.line") { store.doNext(task.id) }
                    .tint(.orange)
            }
        }
    }

    private func complete(_ task: TaskItem) {
        store.complete(task.id)
        undo = UndoOffer(message: "“\(task.title)” done") { store.reopen(task.id) }
    }

    private func delete(_ task: TaskItem) {
        guard let index = store.delete(task.id) else { return }
        undo = UndoOffer(message: "“\(task.title)” deleted") { store.restore(task, at: index) }
    }
}

private struct TaskRow: View {
    let task: TaskItem
    let isNext: Bool
    let onComplete: () -> Void
    let onOpen: () -> Void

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
