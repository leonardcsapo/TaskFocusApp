import SwiftUI

/// The subtasks under a task in a list.
struct SubtaskList: View {
    let task: TaskItem
    let store: TaskStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(task.steps) { step in
                Button { store.setSubtask(step.id, of: task.id, done: step.isOpen) } label: {
                    HStack(spacing: 8) {
                        SubtaskCircle(isOpen: step.isOpen)
                        Text(step.title)
                            .font(.subheadline)
                            .strikethrough(!step.isOpen)
                            .foregroundStyle(step.isOpen ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    }
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("\(step.isOpen ? "Complete" : "Reopen") subtask \(step.title)")
            }
        }
    }
}

private struct SubtaskCircle: View {
    let isOpen: Bool

    var body: some View {
        Image(systemName: isOpen ? "circle" : "checkmark.circle.fill")
            .foregroundStyle(.secondary)
    }
}

/// Adds, renames, moves and removes the subtasks in the editor.
struct SubtaskSection: View {
    @Binding var steps: [Subtask]
    /// What is typed in the last field. The editor saves it too.
    @Binding var newTitle: String
    @FocusState private var isAdding: Bool

    var body: some View {
        Section("Subtasks") {
            ForEach($steps) { $step in
                HStack(spacing: 10) {
                    Button { step.completedAt = step.isOpen ? .now : nil } label: {
                        SubtaskCircle(isOpen: step.isOpen)
                            .frame(minHeight: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(step.isOpen ? "Complete" : "Reopen") subtask \(step.title)")
                    TextField("Subtask", text: $step.title)
                }
            }
            .onDelete { steps.remove(atOffsets: $0) }
            .onMove { steps.move(fromOffsets: $0, toOffset: $1) }

            HStack(spacing: 10) {
                Image(systemName: "plus")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                TextField("Add subtask", text: $newTitle)
                    .focused($isAdding)
                    .submitLabel(.next)
                    .onSubmit {
                        guard let title = newTitle.nilIfBlank else { return }
                        steps.append(Subtask(title: title))
                        newTitle = ""
                        isAdding = true
                    }
            }
        }
    }
}
