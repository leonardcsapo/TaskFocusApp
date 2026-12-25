import SwiftUI

/// Files a task in a project in one or two taps.
struct ProjectSheet: View {
    let task: TaskItem
    let store: TaskStore
    let onPick: (TaskPlace) -> Void

    @State private var newProject: Project?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    choice("Inbox", place: .inbox) { ProjectIcon(project: nil) }
                }
                ForEach(store.projects) { project in
                    Section {
                        choice(project.name, place: TaskPlace(projectID: project.id)) { ProjectIcon(project: project) }
                        ForEach(project.sections) { section in
                            choice(section.name, place: TaskPlace(projectID: project.id, sectionID: section.id)) {
                                Color.clear
                            }
                        }
                    }
                }
                Section {
                    Button("New project", systemImage: "plus") { newProject = Project(name: "") }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle(task.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(item: $newProject) { project in
                ProjectEditor(project: project, isNew: true) { saved in
                    store.save(saved)
                    pick(TaskPlace(projectID: saved.id))
                }
            }
        }
    }

    private func choice(_ name: String, place: TaskPlace, @ViewBuilder icon: () -> some View) -> some View {
        let isCurrent = store.place(of: task) == place
        return Button { pick(place) } label: {
            HStack {
                Label { Text(name) } icon: { icon() }
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.orange)
                }
            }
            .contentShape(Rectangle())
        }
        .foregroundStyle(.primary)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func pick(_ place: TaskPlace) {
        onPick(place)
        dismiss()
    }
}
