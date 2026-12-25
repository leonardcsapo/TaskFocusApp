import SwiftUI

struct TaskEditor: View {
    let task: TaskItem
    let store: TaskStore
    let onSave: (TaskItem) -> Void
    let onDelete: () -> Void

    /// Kept as state, because a new task stops being new when it is saved.
    @State private var isNew: Bool
    @State private var title: String
    @State private var label: String
    @State private var notes: String
    @State private var hasDate: Bool
    @State private var hasTime: Bool
    /// The day and the start time. Only the parts that are switched on count.
    @State private var start: Date
    @State private var repeats: RepeatChoice
    @State private var customRule: RepeatRule
    @State private var minutes: Int
    @State private var place: TaskPlace
    @State private var priority: Priority?
    @State private var steps: [Subtask]
    @State private var newStep = ""
    @State private var labelIDs: [TaskLabel.ID]
    @FocusState private var isTitleFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(
        task: TaskItem,
        isNew: Bool,
        place: TaskPlace,
        store: TaskStore,
        onSave: @escaping (TaskItem) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.task = task
        self.store = store
        self.onSave = onSave
        self.onDelete = onDelete
        _isNew = State(initialValue: isNew)
        _title = State(initialValue: task.title)
        _label = State(initialValue: task.islandLabel ?? "")
        _notes = State(initialValue: task.notes ?? "")
        _hasDate = State(initialValue: task.day != nil)
        _hasTime = State(initialValue: task.isTimed)
        _start = State(initialValue: task.startsAt ?? Self.usualStart(on: task.dueDay))
        _repeats = State(initialValue: RepeatChoice(task.repeats))
        _customRule = State(initialValue: task.repeats ?? RepeatRule(unit: .day, interval: 2))
        _minutes = State(initialValue: task.minutes)
        _place = State(initialValue: place)
        _priority = State(initialValue: task.priority)
        _steps = State(initialValue: task.steps)
        _labelIDs = State(initialValue: store.labels(of: task).map(\.id))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task", text: $title, axis: .vertical)
                        .focused($isTitleFocused)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...)
                }

                SubtaskSection(steps: $steps, newTitle: $newStep)
                placeSection
                dateSection
                timeSection

                Section {
                    TextField("Short name (optional)", text: $label)
                } header: {
                    Text("In the island")
                } footer: {
                    Text("The island fits one or two words. Without a short name, it shows the start of the task.")
                }

                if !isNew {
                    Section {
                        Button("Delete task", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "New task" : "Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(title.nilIfBlank == nil)
                }
            }
            .animation(.default, value: [hasDate, hasTime, repeats == .custom, customRule.unit == .week])
            .onAppear { isTitleFocused = isNew }
        }
    }

    private var placeSection: some View {
        Section {
            if !store.projects.isEmpty {
                Picker("Project", selection: $place) {
                    Text("Inbox").tag(TaskPlace.inbox)
                    ForEach(store.projects) { project in
                        Section {
                            Text(project.name).tag(TaskPlace(projectID: project.id))
                            ForEach(project.sections) { section in
                                Text("\(project.name) / \(section.name)")
                                    .tag(TaskPlace(projectID: project.id, sectionID: section.id))
                            }
                        }
                    }
                }
            }
            Picker("Priority", selection: $priority) {
                Text("None").tag(Priority?.none)
                ForEach(Priority.allCases, id: \.self) { Text($0.name).tag(Priority?.some($0)) }
            }
            NavigationLink {
                LabelPicker(store: store, selection: $labelIDs)
            } label: {
                LabeledContent("Labels", value: labelNames)
            }
        }
    }

    private var labelNames: String {
        let names = store.labels.filter { labelIDs.contains($0.id) }.map(\.name)
        return names.isEmpty ? "None" : names.joined(separator: ", ")
    }

    private var dateSection: some View {
        Section {
            Toggle("Date", isOn: hasDateSwitch)
            if hasDate {
                DatePicker("Day", selection: $start, displayedComponents: .date)
            }
            Picker("Repeat", selection: repeatChoice) {
                ForEach(RepeatChoice.allCases, id: \.self) { Text($0.name) }
            }
            if repeats == .custom {
                Stepper(value: $customRule.interval, in: 1...99) {
                    Text(customRule.interval == 1 ? "Every" : "Every \(customRule.interval)")
                }
                Picker("Unit", selection: $customRule.unit) {
                    ForEach(RepeatRule.Unit.allCases, id: \.self) { unit in
                        Text(customRule.interval == 1 ? unit.rawValue.capitalized : unit.rawValue.capitalized + "s")
                    }
                }
                .pickerStyle(.segmented)
                if customRule.unit == .week {
                    WeekdayPicker(weekdays: customWeekdays)
                }
            }
        } header: {
            Text("Date")
        } footer: {
            if let rule = pickedRule {
                let first = pickedDay.start.formatted(.dateTime.weekday(.wide).day().month(.wide))
                Text("\(rule.text), from \(first). When you tick it off, it comes back on its next day.")
            }
        }
    }

    private var timeSection: some View {
        Section {
            Toggle("Set start time", isOn: hasTimeSwitch)
            if hasTime {
                DatePicker("Starts", selection: $start, displayedComponents: .hourAndMinute)
                DatePicker("Ends", selection: end(from: start), in: start.addingTimeInterval(5 * 60)...)
            }
            Picker("Length", selection: $minutes) {
                ForEach(lengths, id: \.self) { Text(lengthText(minutes: $0)) }
            }
        } header: {
            Text("Time")
        } footer: {
            Text(hasTime
                ? "The task keeps this time, and your other tasks fit around it."
                : "Without a start time, the task takes the next free time in your day.")
        }
    }

    /// A start time and a repeat both need a date.
    private var hasDateSwitch: Binding<Bool> {
        Binding(
            get: { hasDate },
            set: {
                hasDate = $0
                if !$0 {
                    hasTime = false
                    repeats = .never
                }
            }
        )
    }

    private var hasTimeSwitch: Binding<Bool> {
        Binding(
            get: { hasTime },
            set: {
                hasTime = $0
                if $0 && !hasDate {
                    hasDate = true
                    start = Self.usualStart(on: nil)
                }
            }
        )
    }

    private var repeatChoice: Binding<RepeatChoice> {
        Binding(
            get: { repeats },
            set: {
                repeats = $0
                if $0 != .never { hasDate = true }
            }
        )
    }

    /// Shows the picked day while no other weekday is chosen.
    private var customWeekdays: Binding<[Int]> {
        Binding(
            get: { customRule.weekdays ?? [CalendarDay(start).weekday] },
            set: { customRule.weekdays = $0 }
        )
    }

    private var isScheduleUnchanged: Bool {
        CalendarDay(start) == task.day
            && repeats == RepeatChoice(task.repeats)
            && (repeats != .custom || customRule == task.repeats)
    }

    /// A rule is tied again to the picked day only after a change. Otherwise a task for
    /// the 31st would move to the 28th when it is edited in February.
    private var pickedRule: RepeatRule? {
        guard hasDate else { return nil }
        if isScheduleUnchanged { return task.repeats }
        return (repeats == .custom ? customRule : repeats.rule)?.anchored(to: CalendarDay(start))
    }

    /// The first day that fits the repeat.
    private var pickedDay: CalendarDay {
        let day = CalendarDay(start)
        return isScheduleUnchanged ? day : pickedRule?.first(from: day) ?? day
    }

    /// The next half hour today, or 9:00 on another day.
    private static func usualStart(on day: CalendarDay?) -> Date {
        guard let day, day != CalendarDay(.now) else { return Date.now.nextHalfHour }
        return day.at(hour: DayPlan.morningHour)
    }

    private func end(from start: Date) -> Binding<Date> {
        Binding(
            get: { start.addingTimeInterval(TimeInterval(minutes * 60)) },
            set: { minutes = max(TaskItem.shortestMinutes, Int(($0.timeIntervalSince(start) / 60).rounded())) }
        )
    }

    /// An end time can give a length that isn't one of the usual ones.
    private var lengths: [Int] {
        let usual = [5, 10, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120, 150, 180, 240, 300, 360, 480]
        return usual.contains(minutes) ? usual : (usual + [minutes]).sorted()
    }

    private func save() {
        guard let title = title.nilIfBlank else { return }
        var changed = task
        changed.title = title
        changed.islandLabel = label.nilIfBlank
        changed.notes = notes.nilIfBlank
        changed.minutes = minutes
        changed.place = place
        changed.priority = priority
        changed.labelIDs = labelIDs.isEmpty ? nil : labelIDs
        changed.steps = (steps + [Subtask(title: newStep)]).compactMap { step in
            guard let title = step.title.nilIfBlank else { return nil }
            var step = step
            step.title = title
            return step
        }
        changed.schedule(on: hasDate ? pickedDay : nil, at: hasTime ? start : nil)
        changed.repeats = pickedRule
        onSave(changed)
        dismiss()
    }
}

/// The repeats that are one tap away. Everything else is `custom`.
private enum RepeatChoice: CaseIterable {
    case never, daily, weekdays, weekly, monthly, yearly, custom

    init(_ rule: RepeatRule?) {
        guard let rule else {
            self = .never
            return
        }
        switch rule.unit {
        case _ where rule.interval > 1: self = .custom
        case .day: self = .daily
        case .week where rule.weekdays?.sorted() == RepeatRule.workdays: self = .weekdays
        case .week: self = (rule.weekdays ?? []).count > 1 ? .custom : .weekly
        case .month: self = .monthly
        case .year: self = .yearly
        }
    }

    var name: String {
        switch self {
        case .never: "Never"
        case .daily: "Every day"
        case .weekdays: "Every weekday"
        case .weekly: "Every week"
        case .monthly: "Every month"
        case .yearly: "Every year"
        case .custom: "Custom"
        }
    }

    /// Nil for `never` and `custom`.
    var rule: RepeatRule? {
        switch self {
        case .never, .custom: nil
        case .daily: RepeatRule(unit: .day)
        case .weekdays: RepeatRule(unit: .week, weekdays: RepeatRule.workdays)
        case .weekly: RepeatRule(unit: .week)
        case .monthly: RepeatRule(unit: .month)
        case .yearly: RepeatRule(unit: .year)
        }
    }
}

private struct WeekdayPicker: View {
    @Binding var weekdays: [Int]

    var body: some View {
        HStack {
            ForEach(RepeatRule.weekdaysInOrder, id: \.self) { weekday in
                let isOn = weekdays.contains(weekday)
                Button { toggle(weekday) } label: {
                    Text(Calendar.current.veryShortWeekdaySymbols[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(isOn ? Color.orange : Color(.tertiarySystemFill), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    /// The last day stays on, because the task has to come back on some day.
    private func toggle(_ weekday: Int) {
        if !weekdays.contains(weekday) {
            weekdays.append(weekday)
        } else if weekdays.count > 1 {
            weekdays.removeAll { $0 == weekday }
        }
    }
}

extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
