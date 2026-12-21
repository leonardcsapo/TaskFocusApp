import ActivityKit
import SwiftUI

struct ContentView: View {
    @AppStorage("taskTitle") private var title = "Buy milk"
    @State private var isShowing = !Activity<TaskActivityAttributes>.activities.isEmpty
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Form {
                Section("Next task") {
                    TextField("Task", text: $title)
                        .submitLabel(.done)
                }

                Section {
                    Button(isShowing ? "Update the island" : "Show in the island") {
                        run(show)
                    }
                    .disabled(trimmedTitle.isEmpty || isBusy)

                    if isShowing {
                        Button("Remove from the island", role: .destructive) {
                            run(endAll)
                        }
                        .disabled(isBusy)
                    }
                } footer: {
                    Text("Then swipe up to leave the app. The task should stay at the top of the screen.")
                }

                Section("Checks") {
                    LabeledContent("Island part installed", value: extensionInstalled ? "Yes" : "No")
                    LabeledContent("Live Activities allowed", value: activitiesEnabled ? "Yes" : "No")
                    LabeledContent("Task showing", value: isShowing ? "Yes" : "No")
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Island Test")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Sideloading tools can strip app extensions, which would remove the island view.
    private var extensionInstalled: Bool {
        guard let url = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        else { return false }
        return items.contains { $0.pathExtension == "appex" }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        isBusy = true
        errorMessage = nil
        Task { @MainActor in
            do {
                try await action()
            } catch {
                errorMessage = "\(error.localizedDescription) (\(error))"
            }
            refresh()
            isBusy = false
        }
    }

    private func refresh() {
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        isShowing = Activity<TaskActivityAttributes>.activities.contains { $0.activityState == .active }
    }

    private func show() async throws {
        let content = ActivityContent(
            state: TaskActivityAttributes.ContentState(title: trimmedTitle),
            staleDate: nil
        )
        let active = Activity<TaskActivityAttributes>.activities.filter { $0.activityState == .active }
        if active.isEmpty {
            _ = try Activity.request(attributes: TaskActivityAttributes(), content: content)
        } else {
            for activity in active {
                await activity.update(content)
            }
        }
    }

    private func endAll() async throws {
        for activity in Activity<TaskActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
