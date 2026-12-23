import SwiftUI

/// The tasks for today and those left over from earlier days, in the same order as
/// in the full list.
struct TodayView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold

    @State private var repair = ListRepair()
    @State private var movedRows = MovedRows()
    /// A new number builds the list again.
    @State private var listVersion = 0
    @State private var editMode = EditMode.inactive

    var body: some View {
        let today = CalendarDay(now)
        let plan = store.plan(at: now)
        let entries = movedRows.inOrder(plan.entries.filter { $0.task.day.map { $0 <= today } ?? false })
        let overdue = entries.map(\.task).filter { $0.day.map { $0 < today } ?? false }
        let done = store.doneToday

        NavigationStack {
            List {
                if !overdue.isEmpty {
                    Section {
                        HStack {
                            Text(overdue.count == 1 ? "1 task from an earlier day" : "\(overdue.count) tasks from earlier days")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Move to today") { actions.moveToToday(overdue) }
                        }
                        .font(.subheadline)
                    }
                }

                if !entries.isEmpty {
                    Section {
                        ForEach(entries) { entry in
                            TaskRow(
                                entry: entry,
                                isNext: entry.id == plan.next?.id,
                                now: now,
                                showsDay: false,
                                store: store,
                                actions: actions
                            )
                        }
                        // As in the full list, moveDisabled would block drops below timed tasks.
                        .onMove { source, destination in
                            movedRows.move(entries, from: source, to: destination, in: store, actions: actions, now: now)
                        }
                    }
                }

                DoneTodaySection(tasks: done) { store.reopen($0.id) }
            }
            .animation(.default, value: store.tasks)
            .overlay {
                if entries.isEmpty && done.isEmpty {
                    ContentUnavailableView(
                        "Nothing for today",
                        systemImage: "sun.max",
                        description: Text("Add a task here, or give one of your tasks a date.")
                    )
                }
            }
            .navigationTitle("Today")
            .toolbar {
                if entries.count > 1 || editMode.isEditing { ReorderButton(editMode: $editMode) }
            }
            .environment(\.editMode, $editMode)
            .id(listVersion)
            .gesture(TouchWatcher(hold: touchHold, repair: repair))
            .onAppear { repair.onBroken = { listVersion += 1 } }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    UndoToast(actions: actions)
                    AddTaskBar(
                        prompt: "Add a task for today",
                        onAdd: { title, doNext in store.add(title, doNext: doNext, day: today) },
                        onDetails: { title in actions.addTask(title: title, on: today) }
                    )
                }
            }
        }
    }
}

struct ReorderButton: View {
    @Binding var editMode: EditMode

    var body: some View {
        Button(editMode.isEditing ? "Done" : "Reorder") {
            withAnimation { editMode = editMode.isEditing ? .inactive : .active }
        }
    }
}
