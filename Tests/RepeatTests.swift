import XCTest
@testable import TaskFocus

@MainActor
final class RepeatTests: XCTestCase {
    /// Tuesday 10 March 2026, 10:00.
    private let today = CalendarDay(year: 2026, month: 3, day: 10)
    private var now: Date { today.at(hour: 10) }

    private func day(_ month: Int, _ day: Int, _ year: Int = 2026) -> CalendarDay {
        CalendarDay(year: year, month: month, day: day)
    }

    private func store(_ tasks: [TaskItem]) -> TaskStore {
        let store = TaskStore(fileURL: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/tasks.json"))
        // Saving puts each task with a day after the one before it.
        for task in tasks { store.save(task) }
        return store
    }

    private func daily(_ title: String, _ day: CalendarDay) -> TaskItem {
        TaskItem(title: title, dueDay: day, repeats: RepeatRule(unit: .day))
    }

    private func titles(_ entries: [DayPlan.Entry]) -> [String] { entries.map(\.task.title) }

    // MARK: - Rules

    func testDaysAndIntervals() {
        XCTAssertEqual(RepeatRule(unit: .day).next(after: day(2, 28), done: day(2, 28)), day(3, 1))
        XCTAssertEqual(RepeatRule(unit: .day, interval: 3).next(after: day(3, 10), done: day(3, 10)), day(3, 13))
        XCTAssertEqual(RepeatRule(unit: .week).anchored(to: today).next(after: today, done: today), day(3, 17))
    }

    func testLateTaskSkipsMissedDays() {
        XCTAssertEqual(RepeatRule(unit: .day).next(after: day(3, 5), done: today), day(3, 11))
        XCTAssertEqual(RepeatRule(unit: .day, interval: 3).next(after: day(3, 5), done: today), day(3, 11))
    }

    func testEarlyTaskMovesOnFromItsOwnDay() {
        XCTAssertEqual(RepeatRule(unit: .day).next(after: day(3, 12), done: today), day(3, 13))
    }

    func testWeekdays() {
        let workdays = RepeatRule(unit: .week, weekdays: RepeatRule.workdays)
        XCTAssertEqual(workdays.next(after: today, done: today), day(3, 11))
        XCTAssertEqual(workdays.next(after: day(3, 13), done: day(3, 13)), day(3, 16))
        // Every second week on Tuesday and Thursday.
        let rule = RepeatRule(unit: .week, interval: 2, weekdays: [3, 5])
        XCTAssertEqual(rule.next(after: today, done: today), day(3, 12))
        XCTAssertEqual(rule.next(after: day(3, 12), done: day(3, 12)), day(3, 24))
        XCTAssertEqual(rule.first(from: day(3, 13)), day(3, 17))
    }

    func testShortMonthsDoNotMoveTheDay() {
        let monthly = RepeatRule(unit: .month).anchored(to: day(1, 31))
        XCTAssertEqual(monthly.next(after: day(1, 31), done: day(1, 31)), day(2, 28))
        XCTAssertEqual(monthly.next(after: day(2, 28), done: day(2, 28)), day(3, 31))
        XCTAssertEqual(RepeatRule(unit: .month).next(after: day(12, 5), done: day(12, 5)), day(1, 5, 2027))
        let yearly = RepeatRule(unit: .year).anchored(to: day(2, 29, 2024))
        XCTAssertEqual(yearly.next(after: day(2, 29, 2024), done: day(2, 29, 2024)), day(2, 28, 2025))
        XCTAssertEqual(yearly.next(after: day(2, 28, 2027), done: day(2, 28, 2027)), day(2, 29, 2028))
    }

    // MARK: - Coming days

    private func coming(_ tasks: [TaskItem], at now: Date? = nil, days: Int = 7) -> ComingRepeats {
        let now = now ?? self.now
        return ComingRepeats(
            tasks: tasks, plan: DayPlan(tasks: tasks, now: now), now: now,
            through: CalendarDay(now).adding(days: days)
        )
    }

    func testOpenHabitShowsOnItsComingDaysAtItsTime() throws {
        var habit = TaskItem(title: "Habit", repeats: RepeatRule(unit: .day))
        habit.schedule(on: today, at: today.at(hour: 17))
        let coming = coming([habit])
        XCTAssertEqual(coming.days, Set((1...7).map(today.adding(days:))))
        let item = try XCTUnwrap(coming.items(on: day(3, 12)).first)
        XCTAssertEqual(item.entry.start, day(3, 12).at(hour: 17))
        XCTAssertEqual(item.original, habit)
        // The views follow a day by its id, which has to be its own and stay the same.
        XCTAssertEqual(item.id, self.coming([habit]).items(on: day(3, 12)).first?.id)
        XCTAssertEqual(Set((1...7).flatMap { coming.items(on: today.adding(days: $0)) }.map(\.id) + [habit.id]).count, 8)
    }

    func testComingDaysFollowTheRule() {
        let weekly = TaskItem(title: "W", dueDay: today, repeats: RepeatRule(unit: .week, weekdays: [3, 5]))
        XCTAssertEqual(coming([weekly], days: 14).days, [day(3, 12), day(3, 17), day(3, 19), day(3, 24)])
        XCTAssertEqual(coming([TaskItem(title: "Once", dueDay: today)]).days, [])
        // A task that is already for a later day comes back after that one.
        XCTAssertEqual(coming([daily("L", day(3, 14))]).days, [day(3, 15), day(3, 16), day(3, 17)])
        // Missed days don't come back.
        XCTAssertEqual(coming([daily("M", day(3, 5))], days: 2).days, [day(3, 11), day(3, 12)])
    }

    func testComingDayIsTheOneTheTaskGetsWhenTickedOff() {
        let late = today.at(hour: 1)
        for due in [day(3, 9), today, day(3, 11)] {
            let store = store([daily("A", due)])
            let shown = coming(store.tasks, at: late).days.min()
            XCTAssertEqual(store.complete(store.tasks[0].id, now: late)?.day, shown)
        }
    }

    func testComingRepeatsFitAroundTheOtherTasks() {
        var timed = TaskItem(title: "T", repeats: RepeatRule(unit: .day))
        timed.schedule(on: today, at: today.at(hour: 9))
        let tasks = [daily("A", today), timed, TaskItem(title: "Real", dueDay: day(3, 11))]
        let items = coming(tasks).items(on: day(3, 12))
        XCTAssertEqual(titles(items.map(\.entry)), ["T", "A"])
        XCTAssertEqual(items.last?.entry.start, day(3, 12).at(hour: 9, minute: 30))
        XCTAssertFalse(coming(tasks).items(on: day(3, 11)).contains { $0.entry.start == day(3, 11).at(hour: 9) && $0.entry.task.title == "A" })
    }

    // MARK: - Completing

    func testRepeatingTaskComesBackOnItsNextDay() throws {
        let store = store([daily("A", today), daily("B", today)])
        let first = store.tasks[0]
        store.complete(first.id, now: now)
        // A second tap on Done in the island must not finish tomorrow's one too.
        XCTAssertNil(store.complete(first.id, now: now))
        XCTAssertEqual(titles(store.plan(at: now).entries), ["B"])
        XCTAssertEqual(titles(store.plan(at: now).later), ["A"])
        XCTAssertEqual(store.openTasks.first?.dueDay, day(3, 11))
        // It takes its old place on the next day.
        XCTAssertEqual(titles(store.plan(at: day(3, 11).at(hour: 8)).entries), ["A", "B"])
    }

    func testTimeOfDayIsKept() {
        var task = daily("Gym", today)
        task.schedule(on: today, at: today.at(hour: 18, minute: 30))
        let next = task.nextOccurrence(doneAt: now)
        XCTAssertEqual(next?.startsAt, day(3, 11).at(hour: 18, minute: 30))
        XCTAssertNil(next?.dueDay)
    }

    func testTimeOfDayIsKeptWhenTheClocksChange() {
        let before = day(3, 28)
        var task = daily("Gym", before)
        task.schedule(on: before, at: before.at(hour: 18))
        XCTAssertEqual(task.nextOccurrence(doneAt: before.at(hour: 18))?.startsAt, day(3, 29).at(hour: 18))
    }

    func testTickingOffAfterMidnightDoesNotSkipTheNewDay() {
        XCTAssertEqual(daily("A", today).nextOccurrence(doneAt: day(3, 11).at(hour: 1))?.day, day(3, 11))
        XCTAssertEqual(daily("A", today).nextOccurrence(doneAt: day(3, 11).at(hour: 9))?.day, day(3, 12))
        XCTAssertEqual(daily("A", day(3, 11)).nextOccurrence(doneAt: day(3, 11).at(hour: 1))?.day, day(3, 12))
    }

    func testUndoTakesTheNextOneBack() throws {
        let store = store([daily("A", today), daily("B", today)])
        let before = store.tasks
        let next = try XCTUnwrap(store.complete(before[0].id, now: now))
        var renamed = next
        renamed.title = "A2"
        store.update(renamed)
        store.reopen(before[0].id)
        XCTAssertEqual(store.tasks.map(\.title), ["A2", "B"])
        XCTAssertEqual(store.tasks.map(\.id), before.map(\.id))
        XCTAssertEqual(store.tasks[0].dueDay, today)
        XCTAssertEqual(store.tasks[0].repeats, before[0].repeats)
        XCTAssertNil(store.tasks[0].nextOccurrenceID)
    }

    func testReopeningAfterTheSeriesMovedOnGivesASingleTask() throws {
        let store = store([daily("A", today)])
        let first = store.tasks[0].id
        let next = try XCTUnwrap(store.complete(first, now: now))
        store.complete(next.id, now: now)
        store.reopen(first)
        XCTAssertNil(store.tasks.first { $0.id == first }?.repeats)
        XCTAssertEqual(store.openTasks.count, 2)
    }

    // MARK: - Days in the plan

    func testTasksForLaterDaysWait() {
        let tasks = [
            TaskItem(title: "Tomorrow", dueDay: day(3, 11)),
            TaskItem(title: "Any time"),
            TaskItem(title: "Late", dueDay: day(3, 9)),
        ]
        let plan = DayPlan(tasks: tasks, now: now)
        XCTAssertEqual(titles(plan.entries), ["Any time", "Late"])
        XCTAssertEqual(plan.later.map(\.start), [day(3, 11).at(hour: 9)])
        XCTAssertEqual(DayPlan(tasks: tasks, now: day(3, 11).at(hour: 7)).next?.task.title, "Tomorrow")
    }

    func testNothingIsNextWhenOnlyLaterDaysAreLeft() {
        let plan = DayPlan(tasks: [TaskItem(title: "A", dueDay: day(3, 11))], now: now)
        XCTAssertNil(plan.next)
        XCTAssertEqual(titles(plan.later), ["A"])
    }

    func testTimedTaskSoonAfterMidnightCountsForNow() {
        let task = TaskItem(title: "Night call", startsAt: day(3, 11).at(hour: 1))
        XCTAssertEqual(titles(DayPlan(tasks: [task], now: today.at(hour: 22)).entries), ["Night call"])
        XCTAssertEqual(titles(DayPlan(tasks: [task], now: now).later), ["Night call"])
    }

    func testNewTaskForADayGoesAboveThoseForAnyTime() {
        let store = store([TaskItem(title: "A"), TaskItem(title: "B")])
        store.add("C", day: today)
        store.add("D", day: today)
        XCTAssertEqual(store.tasks.map(\.title), ["C", "D", "A", "B"])
        // Moving a task by hand always wins.
        store.movePlannedTasks(from: [2], to: 0, now: now)
        XCTAssertEqual(titles(store.plan(at: now).entries), ["A", "C", "D", "B"])
    }

    func testGivingATaskADayMovesItUp() {
        let store = store([TaskItem(title: "A"), TaskItem(title: "B")])
        var task = store.tasks[1]
        task.schedule(on: today)
        store.update(task)
        XCTAssertEqual(store.tasks.map(\.title), ["B", "A"])
    }

    func testMovingInOnlySomeOfTheRows() {
        let store = store([
            TaskItem(title: "A", dueDay: today), TaskItem(title: "B", dueDay: today), TaskItem(title: "X"),
        ])
        store.movePlannedTasks(from: [2], to: 1, now: now)
        XCTAssertEqual(store.tasks.map(\.title), ["A", "X", "B"])
        let rows = store.plan(at: now).entries.filter { $0.task.day != nil }
        store.movePlannedTasks(in: rows, from: [1], to: 0, now: now)
        XCTAssertEqual(store.tasks.map(\.title), ["B", "X", "A"])
    }

    func testMovesLeaveLaterTasksAlone() {
        let store = store([daily("Later", day(3, 11)), TaskItem(title: "A"), TaskItem(title: "B")])
        store.movePlannedTasks(from: [1], to: 0, now: now)
        XCTAssertEqual(store.tasks.map(\.title), ["Later", "B", "A"])
    }

    func testNextChangeIsTheNewDayOrTheNextStart() {
        let night = today.at(hour: 22)
        let hour: TimeInterval = 3600
        let tomorrow = TaskItem(title: "Tomorrow", dueDay: day(3, 11))
        let anyTime = TaskItem(title: "Any time")
        XCTAssertEqual(DayPlan.nextChange(of: [tomorrow, anyTime], after: night, within: 7 * hour)?.date, day(3, 11).start)
        XCTAssertNil(DayPlan.nextChange(of: [anyTime, tomorrow], after: night, within: 7 * hour))
        XCTAssertNil(DayPlan.nextChange(of: [tomorrow, anyTime], after: now, within: 7 * hour))
        let call = TaskItem(title: "Call", startsAt: today.at(hour: 23))
        let change = DayPlan.nextChange(of: [tomorrow, anyTime, call], after: night, within: 7 * hour)
        XCTAssertEqual(change?.entry.task.title, "Call")
    }

    // MARK: - Saving

    func testDayAndRepeatAreSaved() throws {
        var task = daily("A", today)
        task.repeats = RepeatRule(unit: .week, interval: 2, weekdays: [3])
        let data = try JSONEncoder().encode(task)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("2026-03-10"))
        XCTAssertEqual(try JSONDecoder().decode(TaskItem.self, from: data), task)
    }
}
