import SwiftUI

struct TaskEditor: View {
    let task: TaskItem
    let onSave: (TaskItem) -> Void
    let onDelete: () -> Void

    @State private var title: String
    @State private var label: String
    @State private var notes: String
    @Environment(\.dismiss) private var dismiss

    init(task: TaskItem, onSave: @escaping (TaskItem) -> Void, onDelete: @escaping () -> Void) {
        self.task = task
        self.onSave = onSave
        self.onDelete = onDelete
        _title = State(initialValue: task.title)
        _label = State(initialValue: task.islandLabel ?? "")
        _notes = State(initialValue: task.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task", text: $title, axis: .vertical)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...)
                }

                Section {
                    TextField("Short name (optional)", text: $label)
                } header: {
                    Text("In the island")
                } footer: {
                    Text("The island fits one or two words. Without a short name, it shows the start of the task.")
                }

                Section {
                    Button("Delete task", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Edit task")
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
        }
    }

    private func save() {
        guard let title = title.nilIfBlank else { return }
        var changed = task
        changed.title = title
        changed.islandLabel = label.nilIfBlank
        changed.notes = notes.nilIfBlank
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
