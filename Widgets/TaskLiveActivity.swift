import ActivityKit
import SwiftUI
import WidgetKit

struct TaskLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TaskActivityAttributes.self) { context in
            TaskSummary(state: context.shownState, isStale: context.isStale)
                .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    // Keeps the text clear of the island's round corners.
                    TaskSummary(state: context.shownState, isStale: context.isStale)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                }
            } compactLeading: {
                StatusIcon(state: context.shownState)
            } compactTrailing: {
                Text(context.shownState.label)
                    .font(.caption)
                    .lineLimit(1)
                    .frame(maxWidth: 80)
            } minimal: {
                MinimalTask(state: context.shownState)
            }
            .keylineTint(.orange)
        }
    }
}

private extension ActivityViewContext<TaskActivityAttributes> {
    var shownState: TaskActivityAttributes.ContentState { state.current(isStale: isStale) }
}

private struct StatusIcon: View {
    let state: TaskActivityAttributes.ContentState

    var body: some View {
        Image(systemName: state.taskID == nil ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(.orange)
    }
}

/// The bubble that is left when another app uses the island too. iOS makes it at most
/// 45 points wide, so it shows the start of the task's name in two small lines.
private struct MinimalTask: View {
    let state: TaskActivityAttributes.ContentState

    var body: some View {
        if state.taskID == nil {
            StatusIcon(state: state)
        } else {
            // In landscape the bubble can be too narrow for text.
            ViewThatFits(in: .horizontal) {
                Text(state.label)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.orange)
                    .frame(width: 42)
                StatusIcon(state: state)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(state.title)
        }
    }
}

/// The full view, used on the Lock Screen and in the expanded island.
private struct TaskSummary: View {
    let state: TaskActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                Text(state.title)
                    .font(.headline)
                    .lineLimit(2)
                if let following {
                    Text(following)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let taskID = state.taskID {
                Button(intent: CompleteTaskIntent(taskID: taskID, subtaskID: state.subtaskID)) {
                    Label("Done", systemImage: "checkmark")
                        .font(.subheadline.weight(.semibold))
                }
                .tint(.orange)
            } else {
                StatusIcon(state: state)
                    .font(.title2)
            }
        }
    }

    private var caption: String? {
        if state.taskID == nil { return nil }
        if let detail = state.detail, !isStale || state.startsAt != nil { return detail }
        if let start = state.startsAt, let end = state.endsAt, start < end {
            return (start..<end).formatted(date: .omitted, time: .shortened)
        }
        if state.startsAt != nil, state.endsAt == nil { return "For today" }
        if isStale { return "Open the app to refresh" }
        return state.openCount == 1 ? "Last task" : "Next of \(state.openCount) tasks"
    }

    private var following: String? {
        guard let title = state.followingTitle else { return nil }
        guard let start = state.followingStartsAt else { return "Then: \(title)" }
        return "At \(start.formatted(date: .omitted, time: .shortened)): \(title)"
    }
}
