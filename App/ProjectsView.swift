import SwiftUI

/// All projects. The inbox holds the tasks that aren't in one.
struct ProjectsView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold

    private enum Page: Hashable {
        case inbox
        case project(Project.ID)
    }

    @State private var path: [Page] = []
    @State private var editing: Project?
    @State private var deleting: Project?
    @State private var editMode = EditMode.inactive

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    link(to: .inbox, project: nil)
                }
                if !store.projects.isEmpty {
                    Section("Projects") {
                        ForEach(store.projects) { project in
                            link(to: .project(project.id), project: project)
                                .swipeActions(edge: .trailing) {
                                    // Without the destructive role, which would hide the row
                                    // before the question is answered.
                                    Button("Delete", systemImage: "trash") { askToDelete(project) }
                                        .tint(.red)
                                    Button("Edit", systemImage: "pencil") { editing = project }
                                        .tint(.blue)
                                }
                        }
                        .onMove { store.moveProjects(from: $0, to: $1) }
                    }
                }
                Section {
                    Button("Add project", systemImage: "plus") { editing = Project(name: "") }
                } footer: {
                    if store.projects.isEmpty {
                        Text("A project groups tasks that belong together, such as “Home” or “Work”. Your tasks also stay in the Tasks list, in one order.")
                    }
                }
            }
            .animation(.default, value: store.projects)
            .navigationTitle("Projects")
            .toolbar {
                if store.projects.count > 1 || editMode.isEditing { ReorderButton(editMode: $editMode) }
            }
            .environment(\.editMode, $editMode)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                UndoToast(actions: actions)
                    .padding(.bottom, 8)
            }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .inbox:
                    projectView(nil)
                case .project(let id):
                    projectView(id)
                }
            }
        }
        .sheet(item: $editing) { project in
            ProjectEditor(project: project, isNew: store.project(project.id) == nil, onSave: store.save)
        }
        .alert("Delete “\(deleting?.name ?? "")”?", isPresented: isDeleting, presenting: deleting) { project in
            let count = store.openTasks(in: project.id).count
            Button("Delete and keep tasks") { delete(project, keepingTasks: true) }
            Button(count == 1 ? "Delete with 1 task" : "Delete with \(count) tasks", role: .destructive) {
                delete(project, keepingTasks: false)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Tasks that you keep go to the inbox.")
        }
    }

    private var isDeleting: Binding<Bool> {
        Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
    }

    private func askToDelete(_ project: Project) {
        if store.openTasks(in: project.id).isEmpty {
            delete(project, keepingTasks: true)
        } else {
            deleting = project
        }
    }

    private func delete(_ project: Project, keepingTasks: Bool) {
        path.removeAll()
        actions.delete(project, keepingTasks: keepingTasks)
    }

    private func projectView(_ id: Project.ID?) -> some View {
        ProjectView(
            projectID: id, store: store, actions: actions, now: now, touchHold: touchHold,
            onDelete: askToDelete
        )
    }

    private func link(to page: Page, project: Project?) -> some View {
        NavigationLink(value: page) {
            Label {
                Text(project?.name ?? "Inbox")
            } icon: {
                ProjectIcon(project: project)
            }
            .badge(store.openTasks(in: project?.id).count)
        }
        .accessibilityIdentifier("project")
    }
}

struct ProjectEditor: View {
    let project: Project
    let isNew: Bool
    let onSave: (Project) -> Void

    @State private var name: String
    @State private var color: ProjectColor
    @FocusState private var isNameFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(project: Project, isNew: Bool, onSave: @escaping (Project) -> Void) {
        self.project = project
        self.isNew = isNew
        self.onSave = onSave
        _name = State(initialValue: project.name)
        _color = State(initialValue: project.colorName.flatMap(ProjectColor.init) ?? .blue)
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
            .navigationTitle(isNew ? "New project" : "Edit project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let name = name.nilIfBlank else { return }
                        var changed = project
                        changed.name = name
                        changed.colorName = color.rawValue
                        onSave(changed)
                        dismiss()
                    }
                    .disabled(name.nilIfBlank == nil)
                }
            }
            .onAppear { isNameFocused = isNew }
        }
    }
}
