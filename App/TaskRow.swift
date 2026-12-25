import SwiftUI

/// A task in one of the lists, with its swipe actions.
struct TaskRow: View {
    let entry: DayPlan.Entry
    var isNext = false
    let now: Date
    /// False in lists that already say which day it is.
    var showsDay = true
    /// False in a project's own list.
    var showsProject = true
    let store: TaskStore
    let actions: TaskActions

    /// Nil until the person folds or unfolds the subtasks. Those of the next task show by themselves.
    @State private var showsSubtasks: Bool?

    private var task: TaskItem { entry.task }
    private var isUnfolded: Bool { !task.steps.isEmpty && showsSubtasks ?? isNext }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mainLine
            if isUnfolded {
                SubtaskList(task: task, store: store)
                    .padding(.leading, 44)
            }
        }
        // Without this, a tap anywhere in the row would trigger all its buttons.
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button("Done", systemImage: "checkmark") { actions.complete(task) }
                .tint(.green)
            Button("Project", systemImage: "folder") { actions.filing = task }
                .tint(.indigo)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) { actions.delete(task) }
            Button("Date", systemImage: "calendar") { actions.rescheduling = task }
                .tint(.blue)
            if !isNext && !task.isTimed {
                Button("Do next", systemImage: "arrow.up.to.line") { store.doNext(task.id) }
                    .tint(.orange)
            }
        }
    }

    private var mainLine: some View {
        HStack(spacing: 12) {
            Button { actions.complete(task) } label: {
                Image(systemName: "circle")
                    .font(.title2.weight(task.priority == nil ? .regular : .semibold))
                    .foregroundStyle(circleStyle)
                    .background {
                        if let priority = task.priority {
                            Circle().fill(priority.color.opacity(0.15))
                        }
                    }
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Complete \(task.title)")

            Button { actions.editing = task } label: {
                VStack(alignment: .leading, spacing: 2) {
                    if isNext {
                        Text("Next")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                    Text(task.title)
                        .font(isNext ? .headline : .body)
                        .foregroundStyle(.primary)
                    if let notes = task.notes {
                        Text(notes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    details
                    let labels = store.labels(of: task)
                    if !labels.isEmpty { LabelTags(labels: labels) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("task")
            .accessibilityValue(task.priority?.name ?? "")
            .accessibilityHint("Opens the task for editing")

            if !task.steps.isEmpty { subtaskCount }
        }
    }

    private var subtaskCount: some View {
        let done = task.steps.count { !$0.isOpen }
        return Button { withAnimation { showsSubtasks = !isUnfolded } } label: {
            HStack(spacing: 4) {
                Text("\(done)/\(task.steps.count)")
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .imageScale(.small)
                    .rotationEffect(.degrees(isUnfolded ? 0 : -90))
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(done) of \(task.steps.count) subtasks done")
        .accessibilityHint(isUnfolded ? "Hides the subtasks" : "Shows the subtasks")
        .accessibilityIdentifier("subtasks")
    }
}

extension TaskRow {
    private var circleStyle: AnyShapeStyle {
        if let priority = task.priority { return AnyShapeStyle(priority.color) }
        return isNext ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary)
    }

    /// The project goes on its own line when it doesn't fit next to the times.
    @ViewBuilder
    private var details: some View {
        let details = TaskDetails(entry: entry, now: now, showsDay: showsDay)
        let place = store.place(of: task)
        if showsProject, let project = store.project(place.projectID) {
            let tag = ProjectTag(project: project, section: project.sections.first { $0.id == place.sectionID })
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    details
                    Spacer(minLength: 0)
                    tag
                }
                VStack(alignment: .leading, spacing: 2) {
                    details
                    tag
                }
            }
        } else {
            details
        }
    }
}

/// A later day of a repeating task. It can't be ticked off before its day, and a tap
/// opens the task that repeats.
struct RepeatRow: View {
    let item: ComingRepeats.Item
    let now: Date
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "repeat")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.entry.task.title)
                        .foregroundStyle(.secondary)
                    TaskDetails(entry: item.entry, now: now, showsDay: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("repeat")
        .accessibilityHint("Opens the repeating task for editing")
    }
}

/// The small line with the time, the day and how often the task repeats.
private struct TaskDetails: View {
    let entry: DayPlan.Entry
    let now: Date
    let showsDay: Bool

    private var task: TaskItem { entry.task }
    private var isLate: Bool { entry.isLate(at: now) }

    var body: some View {
        HStack(spacing: 4) {
            if task.isTimed {
                Image(systemName: "lock.fill")
                    .imageScale(.small)
                    .accessibilityLabel("Set time")
            }
            Text(times)
                .foregroundStyle(isLate ? Color.red : Color.secondary)
            if isLate { Text("Late").foregroundStyle(.red) }
            if let dueText {
                Text("· \(dueText)")
                    .foregroundStyle(isOverdue ? Color.red : Color.secondary)
            }
            if let repeats = task.repeats {
                Image(systemName: "repeat")
                    .imageScale(.small)
                    .padding(.leading, 4)
                    .accessibilityLabel("Repeats")
                Text(repeats.text)
            }
        }
        .lineLimit(1)
        .font(.caption)
        .foregroundStyle(Color.secondary)
    }

    private var isOverdue: Bool {
        guard let day = task.dueDay else { return false }
        return day < CalendarDay(now)
    }

    /// The planned time of a task for a later day says little, so that shows its length.
    private var times: String {
        let isLater = (task.dueDay ?? CalendarDay(now)) > CalendarDay(now)
        if isLater { return lengthText(minutes: task.minutes) }
        return showsDay ? entry.times(now: now) : entry.hours
    }

    /// Timed tasks show their day along with their time.
    private var dueText: String? {
        guard let day = task.dueDay else { return nil }
        if isOverdue { return "Due \(day.start.relativeDay(now: now))" }
        return showsDay ? day.start.relativeDay(now: now) : nil
    }
}

struct DoneTodaySection: View {
    let tasks: [TaskItem]
    let onReopen: (TaskItem) -> Void

    @State private var isExpanded = false

    var body: some View {
        if !tasks.isEmpty {
            Section {
                DisclosureGroup("Done today (\(tasks.count))", isExpanded: $isExpanded) {
                    ForEach(tasks) { task in
                        DoneRow(task: task) { onReopen(task) }
                    }
                }
            }
        }
    }
}

private struct DoneRow: View {
    let task: TaskItem
    let onReopen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onReopen) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 32, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reopen \(task.title)")

            Text(task.title)
                .strikethrough()
                .foregroundStyle(.secondary)
        }
    }
}
