import SwiftUI

/// The tasks with one label, from all projects.
struct LabelView: View {
    let labelID: TaskLabel.ID
    let store: TaskStore
    let actions: TaskActions
    let now: Date

    var body: some View {
        let label = store.labels.first { $0.id == labelID }
        let plan = store.plan(at: now)
        let entries = Dictionary(uniqueKeysWithValues: plan.all.map { ($0.id, $0) })
        let open = store.openTasks(with: labelID).compactMap { entries[$0.id] }

        List {
            if !open.isEmpty {
                Section {
                    ForEach(open) { entry in
                        TaskRow(entry: entry, isNext: entry.id == plan.next?.id, now: now, store: store, actions: actions)
                    }
                }
            }
        }
        .animation(.default, value: store.tasks)
        .overlay {
            if open.isEmpty {
                ContentUnavailableView(
                    "No tasks with this label",
                    systemImage: "tag",
                    description: Text("Add a task below, or open one of your tasks and tap Labels.")
                )
            }
        }
        .navigationTitle(label?.name ?? "Label")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                UndoToast(actions: actions)
                AddTaskBar(
                    prompt: "Add a task with this label",
                    onAdd: { title, doNext in store.add(title, doNext: doNext, labelIDs: [labelID]) },
                    onDetails: { title in actions.addTask(title: title, on: nil, labelIDs: [labelID]) }
                )
            }
        }
    }
}

/// Picks the labels of a task in the editor. A new one can be made by typing its name.
struct LabelPicker: View {
    let store: TaskStore
    @Binding var selection: [TaskLabel.ID]

    @State private var newName = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        Form {
            Section {
                TextField("New label", text: $newName)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit(add)
            } footer: {
                if store.labels.isEmpty {
                    Text("Labels group tasks across projects, such as “Errand” or “5 minutes”.")
                }
            }
            if !store.labels.isEmpty {
                Section {
                    ForEach(store.labels) { label in
                        let isOn = selection.contains(label.id)
                        Button { toggle(label.id) } label: {
                            HStack {
                                Label {
                                    Text(label.name).foregroundStyle(Color.primary)
                                } icon: {
                                    Image(systemName: "tag.fill").foregroundStyle(label.color)
                                }
                                Spacer()
                                if isOn {
                                    Image(systemName: "checkmark").foregroundStyle(.orange)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
            }
        }
        .animation(.default, value: store.labels)
        .navigationTitle("Labels")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func toggle(_ id: TaskLabel.ID) {
        if selection.contains(id) {
            selection.removeAll { $0 == id }
        } else {
            selection.append(id)
        }
    }

    /// Return on an empty field closes the keyboard.
    private func add() {
        guard let name = newName.nilIfBlank else { return }
        let id = store.label(named: name, colorName: ProjectColor.forNewLabel(number: store.labels.count).rawValue)
        if !selection.contains(id) { selection.append(id) }
        newName = ""
        isFocused = true
    }
}
