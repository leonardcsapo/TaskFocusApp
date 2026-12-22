import SwiftUI

struct AddTaskBar: View {
    let prompt: String
    let onAdd: (_ title: String, _ doNext: Bool) -> Void
    /// Opens the full editor, for a date or a repeat.
    let onDetails: (_ title: String) -> Void

    @State private var title = ""
    @FocusState private var isFocused: Bool

    private var isBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                onDetails(title.trimmingCharacters(in: .whitespacesAndNewlines))
                title = ""
                isFocused = false
            } label: {
                Image(systemName: "calendar.badge.plus")
                    .foregroundStyle(.orange)
                    .frame(width: 36, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add with a date")

            TextField(prompt, text: $title)
                .focused($isFocused)
                .submitLabel(.done)
                .onSubmit {
                    // Return on an empty field closes the keyboard.
                    if !isBlank { add(doNext: false) }
                }
                .padding(.vertical, 10)

            if !isBlank {
                Button("Do next") { add(doNext: true) }
                    .buttonStyle(.bordered)
                Button("Add") { add(doNext: false) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 8)
        .padding(.vertical, 4)
        .background(Color(.secondarySystemGroupedBackground), in: .capsule)
        .shadow(color: .black.opacity(0.1), radius: 10, y: 2)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func add(doNext: Bool) {
        onAdd(title, doNext)
        title = ""
        isFocused = true
    }
}
