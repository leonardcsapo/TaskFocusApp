import SwiftUI

/// The hours of a day with the tasks on top. Tapping free time adds a task there,
/// and holding a task before dragging it gives it a new start time.
struct TimelineCanvas: View {
    let day: DateInterval
    let now: Date
    let plan: DayPlan
    let finished: [DayPlan.Entry]
    /// Later days of repeating tasks, which can be opened but not moved or ticked off.
    let repeats: [ComingRepeats.Item]
    let actions: TaskActions

    private static let hourHeight: CGFloat = 88
    private static let labelWidth: CGFloat = 58
    private static let dragStep: TimeInterval = 5 * 60

    private struct Drag: Equatable {
        let id: TaskItem.ID
        let originalStart: Date
        var start: Date
    }

    @State private var drag: Drag?
    /// Letting go of a held block also counts as a tap on it, which shouldn't open it.
    @State private var lastDragEnd = Date.distantPast

    /// 23 or 25 on the days when the clocks change.
    private var hourCount: Int { Int((day.duration / 3600).rounded()) }
    private var height: CGFloat { CGFloat(hourCount) * Self.hourHeight }

    var body: some View {
        let layout = TimelineLayout(entries: plan.all + finished + repeats.map(\.entry), day: day)
        let overlapping = plan.overlapping

        ZStack(alignment: .topLeading) {
            hours
            GeometryReader { geometry in
                let width = geometry.size.width - Self.labelWidth - 12
                ForEach(layout.items) { item in
                    block(item, width: width, overlaps: overlapping.contains(item.id))
                }
            }
            if day.contains(now) { nowLine }
        }
        .frame(height: height)
        .animation(.snappy, value: plan)
        .sensoryFeedback(.selection, trigger: drag?.start) { _, new in new != nil }
    }

    // MARK: - Hours

    private var hours: some View {
        VStack(spacing: 0) {
            ForEach(0..<hourCount, id: \.self) { hour in
                HStack(alignment: .top, spacing: 8) {
                    Text(day.start.addingTimeInterval(TimeInterval(hour) * 3600), format: .dateTime.hour().minute())
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: Self.labelWidth - 14, alignment: .trailing)
                        .offset(y: -7)
                    VStack(spacing: 0) {
                        Divider()
                        Spacer()
                        Divider().opacity(0.4)
                        Spacer()
                    }
                }
                .frame(height: Self.hourHeight)
                .id(hour)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { location in
            let halfHours = (location.y / Self.hourHeight * 2).rounded(.down)
            actions.addTask(at: day.start.addingTimeInterval(TimeInterval(halfHours) * 30 * 60))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hours of the day")
        .accessibilityIdentifier("hours")
    }

    private var nowLine: some View {
        HStack(spacing: 0) {
            Circle().frame(width: 9, height: 9)
            Rectangle().frame(height: 1.5)
        }
        .foregroundStyle(.red)
        .padding(.leading, Self.labelWidth - 9)
        .offset(y: position(of: now) - 4.5)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Blocks

    private func position(of date: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(day.start) / 3600) * Self.hourHeight
    }

    private func block(_ item: TimelineLayout.Item, width: CGFloat, overlaps: Bool) -> some View {
        let isDragged = drag?.id == item.id
        let original = repeats.first { $0.id == item.id }?.original
        let entry = isDragged
            ? DayPlan.Entry(task: item.entry.task, start: drag?.start ?? item.entry.start)
            : item.entry
        // A task that runs past midnight shows its part of this day.
        let top = max(0, position(of: entry.start))
        let shortest = CGFloat(TimelineLayout.shortestShown / 3600) * Self.hourHeight
        let bottom = min(height, max(position(of: entry.end), top + shortest))
        let columnWidth = width / CGFloat(item.columnCount)

        return TaskBlock(
            entry: entry,
            isNext: entry.id == plan.next?.id,
            isLate: entry.task.isOpen && entry.isLate(at: now),
            overlaps: overlaps,
            isDragged: isDragged,
            isComingRepeat: original != nil,
            onComplete: { actions.complete(entry.task) },
            onOpen: {
                guard drag == nil, lastDragEnd.timeIntervalSinceNow < -0.5 else { return }
                actions.editing = original ?? entry.task
            }
        )
        .frame(width: columnWidth - 3, height: max(shortest, bottom - top) - 2)
        .gesture(
            HoldAndDrag(
                isEnabled: entry.task.isOpen && original == nil,
                onBegin: {
                    drag = Drag(id: item.id, originalStart: item.entry.start, start: item.entry.start)
                },
                onMove: moveDrag,
                onEnd: { finished in endDrag(of: item.entry.task, save: finished) }
            )
        )
        .offset(x: Self.labelWidth + columnWidth * CGFloat(item.column), y: top + 1)
        .zIndex(isDragged ? 1 : 0)
    }

    private func moveDrag(by distance: CGFloat) {
        guard let current = drag else { return }
        let moved = current.originalStart.addingTimeInterval(TimeInterval(distance / Self.hourHeight) * 3600)
        let steps = (moved.timeIntervalSince(day.start) / Self.dragStep).rounded()
        let start = day.start.addingTimeInterval(steps * Self.dragStep)
        drag?.start = min(max(start, day.start), day.end.addingTimeInterval(-Self.dragStep))
    }

    private func endDrag(of task: TaskItem, save: Bool) {
        // Letting go without moving leaves a task without a set time as it is.
        if save, let drag, drag.start != drag.originalStart {
            actions.setStart(of: task, to: drag.start)
        }
        drag = nil
        lastDragEnd = .now
    }
}

private struct TaskBlock: View {
    let entry: DayPlan.Entry
    let isNext: Bool
    let isLate: Bool
    let overlaps: Bool
    let isDragged: Bool
    let isComingRepeat: Bool
    let onComplete: () -> Void
    let onOpen: () -> Void

    private var task: TaskItem { entry.task }
    /// Short blocks have room for one line.
    private var showsTimes: Bool { task.minutes >= 30 || isDragged }
    private var accent: Color { isLate ? .red : .orange }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(accent)
                .frame(width: 4)

            Button(action: onComplete) {
                Image(systemName: isComingRepeat ? "repeat" : task.isOpen ? "circle" : "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(isNext ? AnyShapeStyle(accent) : AnyShapeStyle(.secondary))
                    .frame(width: 32)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .contentShape(Rectangle())
            }
            .disabled(!task.isOpen || isComingRepeat)
            .accessibilityLabel("Complete \(task.title)")
            .accessibilityHidden(isComingRepeat)

            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(task.title)
                            .font(.subheadline.weight(task.isTimed || isNext ? .semibold : .regular))
                            .strikethrough(!task.isOpen)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if overlaps {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                                .accessibilityLabel("Overlaps another task")
                        }
                        if task.isTimed {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(accent)
                                .accessibilityLabel("Set time")
                        }
                    }
                    .imageScale(.small)
                    if showsTimes {
                        Text((entry.start..<entry.end).formatted(date: .omitted, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier(isComingRepeat ? "repeat-block" : "block")
            .accessibilityHint("Opens the task for editing")
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
        .padding(.trailing, 6)
        .background(task.isTimed ? AnyShapeStyle(accent.opacity(0.22)) : AnyShapeStyle(.fill.tertiary))
        // Keeps the hour lines from showing through.
        .background(.background)
        .clipShape(.rect(cornerRadius: 7))
        .opacity(isComingRepeat ? 0.7 : task.isOpen ? 1 : 0.5)
        .shadow(color: .black.opacity(isDragged ? 0.25 : 0), radius: 8, y: 3)
        .scaleEffect(isDragged ? 1.02 : 1)
    }
}

/// A SwiftUI drag gesture on the blocks would stop the timeline from scrolling, so
/// this uses the system's long press, which starts only after a hold.
private struct HoldAndDrag: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let onBegin: () -> Void
    let onMove: (CGFloat) -> Void
    /// The value is false when iOS cancels the drag.
    let onEnd: (Bool) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var startY: CGFloat = 0

        /// The buttons in a block would otherwise keep the hold from being noticed.
        /// Scrolling stays exclusive, so the timeline holds still during a drag.
        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            !(other is UIPanGestureRecognizer)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.35
        recognizer.delegate = context.coordinator
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        // The block moves with the finger, so measure in the window.
        let y = recognizer.location(in: nil).y
        switch recognizer.state {
        case .began:
            context.coordinator.startY = y
            onBegin()
        case .changed:
            onMove(y - context.coordinator.startY)
        case .ended:
            onEnd(true)
        case .cancelled, .failed:
            onEnd(false)
        default:
            break
        }
    }
}
