import ActivityKit
import Foundation
import Observation

/// Keeps the Live Activity showing the next task.
@MainActor
@Observable
final class IslandController {
    static let shared = IslandController(store: .shared)

    /// An activity older than this is replaced at the next chance, which restarts
    /// the 8 hours that iOS allows it.
    private static let renewalAge: TimeInterval = 60 * 60
    private static let maximumAge: TimeInterval = 8 * 60 * 60

    private(set) var activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
    private(set) var errorMessage: String?
    private let store: TaskStore
    @ObservationIgnored private var lastSync: Task<Void, Never>?

    init(store: TaskStore) {
        self.store = store
    }

    /// Syncs run one at a time and read the list when they start, so the last one
    /// always leaves the newest task showing.
    @discardableResult
    func sync() -> Task<Void, Never> {
        let previous = lastSync
        let task = Task {
            await previous?.value
            await showNextTask()
        }
        lastSync = task
        return task
    }

    private func showNextTask() async {
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        errorMessage = nil

        let existing = Activity<TaskActivityAttributes>.activities
        let running = existing.filter { $0.activityState == .active || $0.activityState == .stale }

        guard let state = nextState() else {
            let allDone = TaskActivityAttributes.ContentState(
                taskID: nil, title: "All done", label: "Done", followingTitle: nil, openCount: 0
            )
            for activity in running {
                await activity.end(
                    ActivityContent(state: allDone, staleDate: nil),
                    dismissalPolicy: .after(.now + 5 * 60)
                )
            }
            return
        }
        guard activitiesEnabled else { return }

        if let current = running.first, current.attributes.startedAt.timeIntervalSinceNow > -Self.renewalAge {
            await update(running, to: state)
            return
        }

        do {
            let new = try Activity.request(
                attributes: TaskActivityAttributes(startedAt: .now),
                content: ActivityContent(state: state, staleDate: .now + Self.maximumAge)
            )
            for activity in existing where activity.id != new.id {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        } catch {
            // iOS can refuse a new activity while the app is in the background.
            // The old one still works then, so show the task there.
            if running.isEmpty {
                errorMessage = error.localizedDescription
            } else {
                await update(running, to: state)
            }
        }
    }

    private func update(
        _ activities: [Activity<TaskActivityAttributes>],
        to state: TaskActivityAttributes.ContentState
    ) async {
        for activity in activities where activity.content.state != state {
            await activity.update(ActivityContent(
                state: state,
                staleDate: activity.attributes.startedAt + Self.maximumAge
            ))
        }
    }

    private func nextState() -> TaskActivityAttributes.ContentState? {
        guard let next = store.nextTask else { return nil }
        let open = store.openTasks
        // iOS allows 4 KB for the whole state, so long titles are cut.
        return TaskActivityAttributes.ContentState(
            taskID: next.id.uuidString,
            title: String(next.title.prefix(120)),
            label: String((next.islandLabel ?? next.title).prefix(30)),
            followingTitle: open.dropFirst().first.map { String($0.title.prefix(120)) },
            openCount: open.count
        )
    }
}
