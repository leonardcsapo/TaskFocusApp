import SwiftUI

/// The next seven days, and any later days that have tasks.
struct UpcomingView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date

    var body: some View {
        let today = CalendarDay(now)
        let entries = store.plan(at: now).all
            .filter { $0.task.day.map { $0 > today } ?? false }
            .sorted { $0.start < $1.start }
        let byDay = Dictionary(grouping: entries) { $0.task.day ?? today }
        let days = Set((1...7).map(today.adding(days:))).union(byDay.keys).sorted()

        NavigationStack {
            Group {
              if UserDefaults.standard.bool(forKey: "oldUpcoming") {
            List {
                ForEach(days, id: \.self) { day in
                    Section {
                        ForEach(byDay[day] ?? []) { entry in
                            TaskRow(entry: entry, now: now, showsDay: false, store: store, actions: actions)
                        }
                    } header: {
                        header(for: day)
                    }
                }
            }
              } else {
            List {
                ForEach(days, id: \.self) { day in
                    Section {
                        DayRow(day: day, now: now) { actions.addTask(on: day) }
                        ForEach(byDay[day] ?? []) { entry in
                            TaskRow(entry: entry, now: now, showsDay: false, store: store, actions: actions)
                        }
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

    private func header(for day: CalendarDay) -> some View {
        let isTomorrow = day == CalendarDay(now).adding(days: 1)
        let date = day.start.formatted(.dateTime.weekday(.wide).day().month(.wide))
        return HStack {
            Text(isTomorrow ? "Tomorrow, \(date)" : date)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer()
            Button { actions.addTask(on: day) } label: {
                Image(systemName: "plus")
                    .frame(width: 44, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Add a task on \(date)")
            .accessibilityIdentifier("add-on-day")
        }
        .textCase(nil)
    }
}

/// Names the day and adds a task to it. This is a normal row and not a section header,
/// because opening the tab could freeze with a list of mostly empty sections.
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
