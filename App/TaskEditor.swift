import SwiftUI

struct TaskEditor: View {
    let task: TaskItem
    let onSave: (TaskItem) -> Void
    let onDelete: () -> Void

    /// Kept as state, because a new task stops being new when it is saved.
    @State private var isNew: Bool
    @State private var title: String
    @State private var label: String
    @State private var notes: String
    @State private var start: Date?
    @State private var minutes: Int
    @FocusState private var isTitleFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(
        task: TaskItem,
        isNew: Bool,
        onSave: @escaping (TaskItem) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.task = task
        self.onSave = onSave
        self.onDelete = onDelete
        _isNew = State(initialValue: isNew)
        _title = State(initialValue: task.title)
        _label = State(initialValue: task.islandLabel ?? "")
        _notes = State(initialValue: task.notes ?? "")
        _start = State(initialValue: task.startsAt)
        _minutes = State(initialValue: task.minutes)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task", text: $title, axis: .vertical)
                        .focused($isTitleFocused)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...)
                }

                timeSection

                Section {
                    TextField("Short name (optional)", text: $label)
                } header: {
                    Text("In the island")
                } footer: {
                    Text("The island fits one or two words. Without a short name, it shows the start of the task.")
                }

                if !isNew {
                    Section {
                        Button("Delete task", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "New task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(title.nilIfBlank == nil)
                }
            }
            .animation(.default, value: start == nil)
            .onAppear { isTitleFocused = isNew }
        }
    }

    private var timeSection: some View {
        Section {
            Toggle("Set start time", isOn: hasStart)
            if let start {
                DatePicker("Starts", selection: Binding(
                    get: { start },
                    set: { self.start = $0 }
                ))
                DatePicker("Ends", selection: end(from: start), in: start.addingTimeInterval(5 * 60)...)
            }
            Picker("Length", selection: $minutes) {
                ForEach(lengths, id: \.self) { Text(lengthText(minutes: $0)) }
            }
        } header: {
            Text("Time")
        } footer: {
            Text(start == nil
                ? "Without a start time, the task takes the next free time in your day."
                : "The task keeps this time, and your other tasks fit around it.")
        }
    }

    private var hasStart: Binding<Bool> {
        Binding(
            get: { start != nil },
            set: { start = $0 ? task.startsAt ?? Date.now.nextHalfHour : nil }
        )
    }

    private func end(from start: Date) -> Binding<Date> {
        Binding(
            get: { start.addingTimeInterval(TimeInterval(minutes * 60)) },
            set: { minutes = max(TaskItem.shortestMinutes, Int(($0.timeIntervalSince(start) / 60).rounded())) }
        )
    }

    /// An end time can give a length that isn't one of the usual ones.
    private var lengths: [Int] {
        let usual = [5, 10, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120, 150, 180, 240, 300, 360, 480]
        return usual.contains(minutes) ? usual : (usual + [minutes]).sorted()
    }

    private func save() {
        guard let title = title.nilIfBlank else { return }
        var changed = task
        changed.title = title
        changed.islandLabel = label.nilIfBlank
        changed.notes = notes.nilIfBlank
        changed.startsAt = start
        changed.minutes = minutes
        if start != nil { changed.afterTaskID = nil }
        onSave(changed)
        dismiss()
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
