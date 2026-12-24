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
    /// How far ahead the next change is sent along. An activity has at least this long left.
    private static let lookAhead = maximumAge - renewalAge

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
        // Setting a property redraws the list, even when its value stays the same.
        let enabled = ActivityAuthorizationInfo().areActivitiesEnabled
        if activitiesEnabled != enabled { activitiesEnabled = enabled }
        if errorMessage != nil { errorMessage = nil }

        let existing = Activity<TaskActivityAttributes>.activities
        let running = existing.filter { $0.activityState == .active || $0.activityState == .stale }

        guard let state = nextState() else {
            let allDone = TaskActivityAttributes.ContentState(
                taskID: nil,
                title: store.openTasks.isEmpty ? "All done" : "All done for today",
                label: "Done",
                followingTitle: nil,
                openCount: 0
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
                content: ActivityContent(state: state, staleDate: Self.staleDate(for: state, startedAt: .now))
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
                staleDate: Self.staleDate(for: state, startedAt: activity.attributes.startedAt)
            ))
        }
    }

    private static func staleDate(
        for state: TaskActivityAttributes.ContentState, startedAt: Date
    ) -> Date {
        min(startedAt + maximumAge, state.upcoming?.startsAt ?? .distantFuture)
    }

    /// Nil when nothing is left to do and nothing starts soon.
    private func nextState(now: Date = .now) -> TaskActivityAttributes.ContentState? {
        let plan = store.plan(at: now)
        let change = DayPlan.nextChange(of: store.tasks, after: now, within: Self.lookAhead)
        let upcoming = change.map { date, entry in
            TaskActivityAttributes.UpcomingTask(
                taskID: entry.id.uuidString,
                title: entry.task.islandTitle,
                label: entry.task.shortLabel,
                startsAt: entry.task.startsAt ?? date,
                endsAt: entry.task.endsAt
            )
        }
        guard let next = plan.next else {
            // Staying on is the only way for the island to show that task by itself.
            guard let change, let upcoming else { return nil }
            return TaskActivityAttributes.ContentState(
                taskID: nil,
                title: "All done for today",
                label: "Done",
                followingTitle: upcoming.title,
                openCount: 0,
                followingStartsAt: change.entry.task.startsAt,
                upcoming: upcoming
            )
        }
        let following = plan.entries.dropFirst().first
        return TaskActivityAttributes.ContentState(
            taskID: next.id.uuidString,
            title: next.task.islandTitle,
            label: next.task.shortLabel,
            followingTitle: following?.task.islandTitle,
            openCount: plan.entries.count,
            startsAt: next.task.startsAt,
            endsAt: next.task.endsAt,
            followingStartsAt: following?.task.startsAt,
            upcoming: upcoming
        )
    }
}

/// iOS allows 4 KB for the whole state, so long titles are cut.
private extension TaskItem {
    var islandTitle: String { String(title.prefix(120)) }
    var shortLabel: String { String((islandLabel ?? title).prefix(30)) }
}
