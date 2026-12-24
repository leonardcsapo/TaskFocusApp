import SwiftUI

/// The next seven days, and any later days that have tasks.
struct UpcomingView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date

    var body: some View {
        let today = CalendarDay(now)
        let plan = store.plan(at: now)
        let entries = plan.all
            .filter { $0.task.day.map { $0 > today } ?? false }
            .sorted { $0.start < $1.start }
        let byDay = Dictionary(grouping: entries) { $0.task.day ?? today }
        let days = Set((1...7).map(today.adding(days:))).union(byDay.keys).sorted()
        let repeats = ComingRepeats(tasks: store.tasks, plan: plan, now: now, through: days.last ?? today)

        NavigationStack {
            List {
                ForEach(days, id: \.self) { day in
                    Section {
                        DayRow(day: day, now: now) { actions.addTask(on: day) }
                        ForEach(rows(byDay[day] ?? [], repeats.items(on: day))) { row in
                            switch row {
                            case .task(let entry):
                                TaskRow(entry: entry, now: now, showsDay: false, store: store, actions: actions)
                            case .comingRepeat(let item):
                                RepeatRow(item: item, now: now) { actions.editing = item.original }
                            }
                        }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .animation(.default, value: store.tasks)
            .navigationTitle("Upcoming")
            .safeAreaInset(edge: .bottom, spacing: 0) {
                UndoToast(actions: actions)
                    .padding(.bottom, 8)
            }
        }
    }

    private func rows(_ entries: [DayPlan.Entry], _ repeats: [ComingRepeats.Item]) -> [Row] {
        (entries.map(Row.task) + repeats.map(Row.comingRepeat)).sorted { $0.entry.start < $1.entry.start }
    }
}

private enum Row: Identifiable {
    case task(DayPlan.Entry)
    case comingRepeat(ComingRepeats.Item)

    var id: TaskItem.ID { entry.id }

    var entry: DayPlan.Entry {
        switch self {
        case .task(let entry): entry
        case .comingRepeat(let item): item.entry
        }
    }
}

/// Names the day and adds a task to it. This is a normal row and not a section header,
/// so that a day without tasks isn't an empty section.
private struct DayRow: View {
    let day: CalendarDay
    let now: Date
    let onAdd: () -> Void

    var body: some View {
        let isTomorrow = day == CalendarDay(now).adding(days: 1)
        let date = day.start.formatted(.dateTime.weekday(.wide).day().month(.wide))
        HStack {
            Text(isTomorrow ? "Tomorrow, \(date)" : date)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Button("Add a task on \(date)", systemImage: "plus", action: onAdd)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("add-on-day")
        }
    }
}
