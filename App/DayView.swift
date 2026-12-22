import SwiftUI

/// One day as 24 hours, with a block for each task.
struct DayView: View {
    let store: TaskStore
    let actions: TaskActions
    let now: Date

    /// Nil shows today, also after midnight.
    @State private var pickedDay: Date?
    /// Raised to scroll back to the current time when today already shows.
    @State private var scrollRequest = 0

    private var calendar: Calendar { .current }

    private var day: DateInterval {
        calendar.dateInterval(of: .day, for: pickedDay ?? now)
            ?? DateInterval(start: calendar.startOfDay(for: now), duration: 24 * 60 * 60)
    }

    var body: some View {
        let plan = store.plan(at: now)
        let day = day

        NavigationStack {
            VStack(spacing: 0) {
                DayStrip(
                    today: calendar.startOfDay(for: now),
                    selected: day.start,
                    marked: Set(plan.entries.filter(\.task.isTimed).map { calendar.startOfDay(for: $0.start) }),
                    onSelect: { pickedDay = calendar.isDate($0, inSameDayAs: now) ? nil : $0 }
                )
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        TimelineCanvas(
                            day: day,
                            now: now,
                            plan: plan,
                            finished: finished,
                            actions: actions
                        )
                        .padding(.vertical, 12)
                    }
                    .onAppear { scroll(proxy, plan: plan) }
                    .onChange(of: day.start) { scroll(proxy, plan: plan) }
                    .onChange(of: scrollRequest) { withAnimation { scroll(proxy, plan: plan) } }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Today") {
                        pickedDay = nil
                        scrollRequest += 1
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add a task", systemImage: "plus") { actions.addTask(at: newTaskStart) }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                UndoToast(actions: actions)
                    .padding(.bottom, 8)
            }
        }
    }

    private var title: String {
        let relative = day.start.relativeDay(now: now)
        let date = day.start.formatted(.dateTime.day().month(.wide))
        let isNear = abs(day.start.timeIntervalSince(calendar.startOfDay(for: now))) < 36 * 60 * 60
        return isNear ? "\(relative), \(date)" : day.start.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private var newTaskStart: Date {
        pickedDay == nil ? now.nextHalfHour : day.start.addingTimeInterval(9 * 60 * 60)
    }

    /// Only tasks with a set time, because the others have no known time once done.
    private var finished: [DayPlan.Entry] {
        store.tasks.compactMap { task in
            guard !task.isOpen, let start = task.startsAt else { return nil }
            return DayPlan.Entry(task: task, start: start)
        }
    }

    /// Shows the current time, or the first task on another day.
    private func scroll(_ proxy: ScrollViewProxy, plan: DayPlan) {
        let target: Date
        if day.contains(now) {
            target = now
        } else {
            let first = plan.entries.map(\.start).filter { day.contains($0) }.min()
            target = first ?? day.start.addingTimeInterval(8 * 60 * 60)
        }
        let hour = Int(target.timeIntervalSince(day.start) / 3600)
        proxy.scrollTo(max(0, hour - 1), anchor: .top)
    }
}

/// A row of days to pick from. A dot marks days that have tasks with a set time.
private struct DayStrip: View {
    let today: Date
    let selected: Date
    let marked: Set<Date>
    let onSelect: (Date) -> Void

    private var days: [Date] {
        (-7...60).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 4) {
                    ForEach(days, id: \.self) { day in
                        Button { onSelect(day) } label: { label(for: day) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                            .accessibilityAddTraits(day == selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollIndicators(.hidden)
            .frame(height: 68)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { withAnimation { proxy.scrollTo(selected, anchor: .center) } }
        }
    }

    private func label(for day: Date) -> some View {
        let isSelected = day == selected
        return VStack(spacing: 3) {
            Text(day.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(day.formatted(.dateTime.day()))
                .font(.body.weight(isSelected || day == today ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.white : day == today ? Color.orange : Color.primary)
                .frame(width: 34, height: 34)
                .background(isSelected ? Color.orange : Color.clear, in: .circle)
            Circle()
                .fill(marked.contains(day) ? Color.orange : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(width: 46)
        .contentShape(Rectangle())
    }
}
