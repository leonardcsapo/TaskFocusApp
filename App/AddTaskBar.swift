import SwiftUI

struct AddTaskBar: View {
    let onAdd: (_ title: String, _ doNext: Bool) -> Void

    @State private var title = ""
    @FocusState private var isFocused: Bool

    private var isBlank: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField("Add a task", text: $title)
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
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(.bar)
    }

    private func add(doNext: Bool) {
        onAdd(title, doNext)
        title = ""
        isFocused = true
    }
}
