import SwiftUI

/// All projects and labels. The inbox holds the tasks that aren't in a project.
struct ProjectsView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold

    private enum Page: Hashable {
        case inbox
        case project(Project.ID)
        case label(TaskLabel.ID)
    }

    @State private var path: [Page] = []
    @State private var editing: Project?
    @State private var deleting: Project?
    @State private var editingLabel: TaskLabel?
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
                if !store.labels.isEmpty {
                    Section("Labels") {
                        ForEach(store.labels) { label in
                            link(to: label)
                                .swipeActions(edge: .trailing) {
                                    Button("Delete", systemImage: "trash", role: .destructive) { actions.delete(label) }
                                    Button("Edit", systemImage: "pencil") { editingLabel = label }
                                        .tint(.blue)
                                }
                        }
                        .onMove { store.moveLabels(from: $0, to: $1) }
                    }
                }
                Section {
                    Button("Add label", systemImage: "plus") { editingLabel = TaskLabel(name: "") }
                }
            }
            .animation(.default, value: store.projects)
            .animation(.default, value: store.labels)
            .navigationTitle("Projects")
            .toolbar {
                if store.projects.count > 1 || store.labels.count > 1 || editMode.isEditing { ReorderButton(editMode: $editMode) }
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
                case .label(let id):
                    LabelView(labelID: id, store: store, actions: actions, now: now)
                }
            }
        }
        .sheet(item: $editing) { project in
            ProjectEditor(project: project, isNew: store.project(project.id) == nil, onSave: store.save)
        }
        .sheet(item: $editingLabel) { label in
            LabelEditor(label: label, isNew: !store.labels.contains { $0.id == label.id }, onSave: store.save)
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

    private func link(to label: TaskLabel) -> some View {
        NavigationLink(value: Page.label(label.id)) {
            Label {
                Text(label.name)
            } icon: {
                Image(systemName: "tag.fill")
                    .foregroundStyle(label.color)
            }
            .badge(store.openTasks(with: label.id).count)
        }
        .accessibilityIdentifier("label")
    }
}
