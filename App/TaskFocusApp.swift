import SwiftUI

@main
struct TaskFocusApp: App {
    init() {
        UITestTasks.load(into: .shared)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: .shared, island: .shared)
                .tint(.orange)
                .task { await UITestTasks.startSecondActivity() }
        }
    }
}
