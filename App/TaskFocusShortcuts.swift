import AppIntents

struct TaskFocusShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ShowNextTaskIntent(),
            phrases: ["Show my next task in \(.applicationName)"],
            shortTitle: "Show Next Task",
            systemImageName: "checkmark.circle"
        )
    }
}
