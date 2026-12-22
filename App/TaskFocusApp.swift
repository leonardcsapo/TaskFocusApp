import SwiftUI

@main
struct TaskFocusApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView(store: .shared, island: .shared)
                .tint(.orange)
        }
    }
}
