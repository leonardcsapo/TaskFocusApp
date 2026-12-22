import SwiftUI

@main
struct TaskFocusApp: App {
    var body: some Scene {
        WindowGroup {
            TaskListView(store: .shared, island: .shared)
                .tint(.orange)
        }
    }
}
