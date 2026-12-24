import SwiftUI

/// The tasks of one project under its sections, or those in the inbox.
struct ProjectView: View {
    /// Nil for the inbox.
    let projectID: Project.ID?
    let store: TaskStore
    let actions: TaskActions
    let now: Date
    let touchHold: TouchHold
    let onDeleted: () -> Void

    @State private var repair = ListRepair()
    @State private var movedRows = MovedRows()
    /// A new number builds the list again.
    @State private var listVersion = 0
    @State private var editMode = EditMode.inactive
    @State private var editingProject: Project?
    @State private var isDeleting = false
    /// The section that is being named. A new one isn't in the project yet.
    @State private var namedSection: ProjectSection?
    @State private var sectionName = ""

    var body: some View {
        let project = store.project(projectID)
        let plan = store.plan(at: now)
        let entries = Dictionary(uniqueKeysWithValues: plan.all.map { ($0.id, $0) })
        let rows = movedRows.inOrder(store.rows(in: projectID))
        let open = store.openTasks(in: projectID)
        let done = store.doneToday.filter { store.place(of: $0).projectID == projectID }

        List {
            if !rows.isEmpty {
                Section {
                    // The section headers are rows too, because SwiftUI can't move a row
                    // from one list section to another.
                    ForEach(rows) { row in
                        switch row {
                        case .task(let task):
                            if let entry = entries[task.id] {
                                TaskRow(
                                    entry: entry,
                                    isNext: entry.id == plan.next?.id,
                                    now: now,
                                    showsProject: false,
                                    store: store,
                                    actions: actions
                                )
                            }
                        case .section(let section):
                            header(section, count: open.count { $0.sectionID == section.id })
                        }
                    }
                    .onMove { source, destination in
                        movedRows.move(rows, from: source, to: destination) {
                            store.moveRows(in: projectID, from: source, to: destination)
                            return store.rows(in: projectID).map(\.id)
                        }
                    }
                } footer: {
                    if project?.sections.isEmpty == false, !open.isEmpty {
                        Text("Hold a task or a section and drag it to move it.")
                    }
                }
            }

            DoneTodaySection(tasks: done) { store.reopen($0.id) }
        }
        .animation(.default, value: store.tasks)
        .animation(.default, value: store.projects)
        .overlay {
            if rows.isEmpty && done.isEmpty {
                ContentUnavailableView(
                    projectID == nil ? "Your inbox is empty" : "No tasks here yet",
                    systemImage: projectID == nil ? "tray" : "checklist",
                    description: Text(projectID == nil
                        ? "Tasks without a project show here."
                        : "Add a task below, or swipe right on one of your tasks and tap Project.")
                )
            }
        }
        .navigationTitle(project?.name ?? "Inbox")
        .toolbar {
            if rows.count > 1 || editMode.isEditing { ReorderButton(editMode: $editMode) }
            if let project {
                menu(for: project, open: open)
            } else if !open.isEmpty {
                Menu("More", systemImage: "ellipsis") { sortButton }
            }
        }
        .environment(\.editMode, $editMode)
        .id(listVersion)
        .gesture(TouchWatcher(hold: touchHold, repair: repair))
        .onAppear { repair.onBroken = { listVersion += 1 } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                UndoToast(actions: actions)
                AddTaskBar(
                    prompt: project.map { "Add a task to \($0.name)" } ?? "Add a task",
                    onAdd: { title, doNext in
                        store.add(title, doNext: doNext, in: TaskPlace(projectID: projectID))
                    },
                    onDetails: { title in
                        actions.addTask(title: title, on: nil, in: TaskPlace(projectID: projectID))
                    }
                )
            }
        }
        .sheet(item: $editingProject) { project in
            ProjectEditor(project: project, isNew: false, onSave: store.save)
        }
        .alert(isNewSection ? "New section" : "Rename section", isPresented: isNamingSection) {
            TextField("Name", text: $sectionName)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: saveSection)
        }
    }

    // MARK: - Menu

    private func menu(for project: Project, open: [TaskItem]) -> some View {
        Menu("More", systemImage: "ellipsis") {
            Button("Add section", systemImage: "rectangle.stack.badge.plus") {
                name(ProjectSection(name: ""))
            }
            if !open.isEmpty { sortButton }
            Button("Edit project", systemImage: "pencil") { editingProject = project }
            Button("Delete project", systemImage: "trash", role: .destructive) {
                if open.isEmpty { delete(project, keepingTasks: true) } else { isDeleting = true }
            }
        }
        .confirmationDialog("Delete “\(project.name)”?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("Delete and keep tasks") { delete(project, keepingTasks: true) }
            Button(open.count == 1 ? "Delete with 1 task" : "Delete with \(open.count) tasks", role: .destructive) {
                delete(project, keepingTasks: false)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Tasks that you keep go to the inbox.")
        }
    }

    private var sortButton: some View {
        Button("Sort by priority", systemImage: "flag") { actions.sortByPriority(in: projectID) }
    }

    private func delete(_ project: Project, keepingTasks: Bool) {
        onDeleted()
        actions.delete(project, keepingTasks: keepingTasks)
    }

    // MARK: - Sections

    private func header(_ section: ProjectSection, count: Int) -> some View {
        SectionRow(
            section: section,
            count: count,
            onToggle: { store.toggleCollapsed(section, in: projectID) },
            onAdd: {
                actions.addTask(on: nil, in: TaskPlace(projectID: projectID, sectionID: section.id))
            }
        )
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                if let projectID { actions.delete(section, in: projectID) }
            }
            Button("Rename", systemImage: "pencil") { name(section) }
                .tint(.blue)
        }
    }

    private var isNewSection: Bool { namedSection?.name.isEmpty ?? true }

    private var isNamingSection: Binding<Bool> {
        Binding(get: { namedSection != nil }, set: { if !$0 { namedSection = nil } })
    }

    private func name(_ section: ProjectSection) {
        sectionName = section.name
        namedSection = section
    }

    private func saveSection() {
        guard var section = namedSection, let name = sectionName.nilIfBlank,
              var project = store.project(projectID) else { return }
        section.name = name
        if let index = project.sections.firstIndex(where: { $0.id == section.id }) {
            project.sections[index] = section
        } else {
            project.sections.append(section)
        }
        store.save(project)
    }
}

/// Names a section, folds it and adds a task to it.
private struct SectionRow: View {
    let section: ProjectSection
    let count: Int
    let onToggle: () -> Void
    let onAdd: () -> Void

    private var isCollapsed: Bool { section.isCollapsed == true }

    var body: some View {
        HStack {
            Button(action: onToggle) {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isCollapsed ? -90 : 0))
                    Text(section.name)
                        .font(.subheadline.weight(.semibold))
                    Text("\(count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(section.name), \(count)")
            .accessibilityHint(isCollapsed ? "Shows the tasks in this section" : "Hides the tasks in this section")
            .accessibilityIdentifier("section")

            Button("Add a task to \(section.name)", systemImage: "plus", action: onAdd)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
    }
}
