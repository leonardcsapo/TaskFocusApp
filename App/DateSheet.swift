import SwiftUI

/// Moves a task to another day in one or two taps.
struct DateSheet: View {
    let task: TaskItem
    let onPick: (CalendarDay?) -> Void

    @State private var date: Date
    @Environment(\.dismiss) private var dismiss

    init(task: TaskItem, onPick: @escaping (CalendarDay?) -> Void) {
        self.task = task
        self.onPick = onPick
        _date = State(initialValue: task.day?.start ?? .now)
    }

    var body: some View {
        let today = CalendarDay(.now)
        NavigationStack {
            Form {
                Section {
                    choice("Today", systemImage: "sun.max", day: today)
                    choice("Tomorrow", systemImage: "sunrise", day: today.adding(days: 1))
                    choice("Next Monday", systemImage: "calendar", day: nextMonday(after: today))
                    // A repeating task needs a day to repeat from.
                    if task.day != nil && task.repeats == nil {
                        choice("No date", systemImage: "calendar.badge.minus", day: nil)
                    }
                }
                Section {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }
            }
            .navigationTitle(task.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { pick(CalendarDay(date)) }
                }
            }
        }
    }

    private func choice(_ title: String, systemImage: String, day: CalendarDay?) -> some View {
        Button { pick(day) } label: {
            Label(title, systemImage: systemImage)
                .badge(day?.start.formatted(.dateTime.weekday(.abbreviated).day()))
        }
        .foregroundStyle(.primary)
    }

    private func nextMonday(after day: CalendarDay) -> CalendarDay {
        RepeatRule(unit: .week, weekdays: [2]).first(from: day.adding(days: 1))
    }

    private func pick(_ day: CalendarDay?) {
        onPick(day)
        dismiss()
    }
}
