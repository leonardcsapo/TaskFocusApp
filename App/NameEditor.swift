import SwiftUI

/// Names something and gives it a color.
struct NameEditor: View {
    let title: String
    let onSave: (_ name: String, _ colorName: String) -> Void

    @State private var name: String
    @State private var color: ProjectColor
    @FocusState private var isNameFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(title: String, name: String, colorName: String?, onSave: @escaping (String, String) -> Void) {
        self.title = title
        self.onSave = onSave
        _name = State(initialValue: name)
        _color = State(initialValue: colorName.flatMap(ProjectColor.init) ?? .blue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .focused($isNameFocused)
                }
                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(ProjectColor.allCases, id: \.self) { choice in
                            Button { color = choice } label: {
                                Circle()
                                    .fill(choice.color)
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        if choice == color {
                                            Image(systemName: "checkmark")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(choice.rawValue.capitalized)
                            .accessibilityAddTraits(choice == color ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let name = name.nilIfBlank else { return }
                        onSave(name, color.rawValue)
                        dismiss()
                    }
                    .disabled(name.nilIfBlank == nil)
                }
            }
            .onAppear { isNameFocused = name.isEmpty }
        }
    }
}

struct ProjectEditor: View {
    let project: Project
    let isNew: Bool
    let onSave: (Project) -> Void

    var body: some View {
        NameEditor(
            title: isNew ? "New project" : "Edit project", name: project.name, colorName: project.colorName
        ) { name, colorName in
            var changed = project
            changed.name = name
            changed.colorName = colorName
            onSave(changed)
        }
    }
}

struct LabelEditor: View {
    let label: TaskLabel
    let isNew: Bool
    let onSave: (TaskLabel) -> Void

    var body: some View {
        NameEditor(
            title: isNew ? "New label" : "Edit label", name: label.name, colorName: label.colorName
        ) { name, colorName in
            var changed = label
            changed.name = name
            changed.colorName = colorName
            onSave(changed)
        }
    }
}
