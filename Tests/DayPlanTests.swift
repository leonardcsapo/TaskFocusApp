import XCTest
@testable import TaskFocus

@MainActor
final class DayPlanTests: XCTestCase {
    /// 10:00 on some day.
    private let now = Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 10))!

    private func at(_ hour: Double) -> Date { now.addingTimeInterval((hour - 10) * 3600) }

    private func task(_ title: String, at hour: Double? = nil, minutes: Int? = nil) -> TaskItem {
        TaskItem(title: title, startsAt: hour.map { at($0) }, durationMinutes: minutes)
    }

    /// Each task as its title and start hour, such as "A 10.5".
    private func summary(_ plan: DayPlan) -> [String] {
        plan.entries.map { "\($0.task.title) \($0.start.timeIntervalSince(now) / 3600 + 10)" }
    }

    private func store(_ tasks: [TaskItem]) -> TaskStore {
        let store = TaskStore(fileURL: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/tasks.json"))
        for task in tasks { store.save(task) }
        return store
    }

    func testTasksFollowEachOtherForThirtyMinutesEach() {
        let plan = DayPlan(tasks: [task("A"), task("B", minutes: 60), task("C")], now: now)
        XCTAssertEqual(summary(plan), ["A 10.0", "B 10.5", "C 11.5"])
    }

    func testPlanStartsAtTheNextFiveMinutes() {
        let plan = DayPlan(tasks: [task("A")], now: now.addingTimeInterval(61))
        XCTAssertEqual(plan.next?.start, now.addingTimeInterval(5 * 60))
    }

    func testTasksFillTheTimeAroundTimedOnes() {
        let plan = DayPlan(tasks: [task("M", at: 11), task("A"), task("B"), task("C")], now: now)
        XCTAssertEqual(summary(plan), ["A 10.0", "B 10.5", "M 11.0", "C 11.5"])
    }

    func testTaskThatDoesNotFitWaitsButKeepsItsPlaceInTheOrder() {
        let plan = DayPlan(tasks: [task("A"), task("B", minutes: 90), task("C"), task("M", at: 11)], now: now)
        XCTAssertEqual(summary(plan), ["A 10.0", "M 11.0", "B 11.5", "C 13.0"])
    }

    func testFirstTaskIsNextEvenWhenItOnlyFitsLater() {
        let plan = DayPlan(tasks: [task("A", minutes: 120), task("M", at: 11)], now: now)
        XCTAssertEqual(summary(plan), ["A 11.5", "M 11.0"])
    }

    func testTimedTaskIsNextOnceItStartsAndStaysWhenLate() {
        let tasks = [task("A"), task("M", at: 11)]
        XCTAssertEqual(DayPlan(tasks: tasks, now: at(10.9)).next?.task.title, "A")
        let started = DayPlan(tasks: tasks, now: at(11))
        XCTAssertEqual(summary(started), ["M 11.0", "A 11.5"])
        let late = DayPlan(tasks: tasks, now: at(12))
        XCTAssertEqual(summary(late), ["M 11.0", "A 12.0"])
        XCTAssertEqual(late.next?.isLate(at: at(12)), true)
    }

    func testPlanContinuesPastMidnight() {
        let plan = DayPlan(tasks: [task("A"), task("B")], now: at(23.75))
        XCTAssertEqual(summary(plan), ["A 23.75", "B 24.25"])
    }

    func testOverlappingTimedTasksAreFound() {
        let plan = DayPlan(tasks: [task("M", at: 11), task("N", at: 11.25), task("O", at: 11.75), task("A")], now: now)
        let titles = plan.entries.filter { plan.overlapping.contains($0.id) }.map(\.task.title)
        XCTAssertEqual(titles, ["M", "N"])
    }

    func testMovingBelowATimedTaskKeepsItThere() {
        let store = store([task("A"), task("M", at: 11), task("B")])
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.0", "B 10.5", "M 11.0"])
        store.movePlannedTasks(from: [1], to: 3, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.0", "M 11.0", "B 11.5"])
        store.movePlannedTasks(from: [0], to: 2, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["M 11.0", "A 11.5", "B 12.0"])
        store.movePlannedTasks(from: [2], to: 0, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["B 10.0", "M 11.0", "A 11.5"])
    }

    /// The first task shows first even when it only fits after the timed one, so
    /// moving it below has to change more than its time.
    func testMovingATaskThatDoesNotFitBelowATimedTask() {
        let store = store([task("A"), task("M", at: 10.25)])
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.75", "M 10.25"])
        store.movePlannedTasks(from: [0], to: 2, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["M 10.25", "A 10.75"])
        XCTAssertEqual(store.tasks.first { $0.title == "A" }?.isTimed, false)
    }

    func testOtherTasksKeepTheirPlaceInAMove() {
        let store = store([task("A"), task("M", at: 10.25), task("B"), task("C")])
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.75", "M 10.25", "B 11.25", "C 11.75"])
        store.movePlannedTasks(from: [0], to: 3, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["M 10.25", "B 10.75", "A 11.25", "C 11.75"])
    }

    func testMovingBetweenTwoTimedTasks() {
        let store = store([task("A"), task("B"), task("M", at: 12), task("N", at: 14)])
        store.movePlannedTasks(from: [0], to: 3, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["B 10.0", "M 12.0", "A 12.5", "N 14.0"])
        store.movePlannedTasks(from: [2], to: 4, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["B 10.0", "M 12.0", "N 14.0", "A 14.5"])
    }

    func testFinishingTheTimedTaskFreesTheTasksBelowIt() throws {
        let store = store([task("A"), task("M", at: 11)])
        store.movePlannedTasks(from: [0], to: 2, now: now)
        XCTAssertEqual(store.plan(at: now).next?.task.title, "M")
        store.complete(try XCTUnwrap(store.plan(at: now).next?.id))
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.0"])
    }

    func testMovingATimedTaskMovesTheOthersAroundIt() {
        let store = store([task("A"), task("M", at: 11)])
        store.movePlannedTasks(from: [1], to: 0, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["M 11.0", "A 11.5"])
        store.movePlannedTasks(from: [0], to: 2, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["A 10.0", "M 11.0"])
    }

    func testMovingBothTasksBelowTheTimedOne() {
        let store = store([task("A"), task("B"), task("M", at: 17.5)])
        store.movePlannedTasks(from: [0], to: 3, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["B 10.0", "M 17.5", "A 18.0"])
        store.movePlannedTasks(from: [0], to: 3, now: now)
        XCTAssertEqual(summary(store.plan(at: now)), ["M 17.5", "A 18.0", "B 18.5"])
    }

    func testMovingBelowATimedTaskAfterMidnight() {
        for hour in stride(from: 18.0, through: 23.75, by: 0.25) {
            let night = at(hour + 1.0 / 60)
            let store = store([task("A"), task("B"), task("M", at: hour + 3)])
            store.movePlannedTasks(from: [1], to: 3, now: night)
            XCTAssertEqual(store.plan(at: night).entries.map(\.task.title), ["A", "M", "B"], "at \(hour)")
            store.movePlannedTasks(from: [0], to: 2, now: night)
            XCTAssertEqual(store.plan(at: night).entries.map(\.task.title), ["M", "A", "B"], "at \(hour)")
        }
    }

    func testTimelinePutsOverlappingTasksSideBySide() {
        let plan = DayPlan(tasks: [
            task("M", at: 11, minutes: 60), task("N", at: 11.5), task("O", at: 12), task("P", at: 35),
        ], now: now)
        let day = DateInterval(start: at(0), end: at(24))
        let layout = TimelineLayout(entries: plan.entries, day: day)
        XCTAssertEqual(layout.items.map(\.entry.task.title), ["M", "N", "O"])
        XCTAssertEqual(layout.items.map(\.column), [0, 1, 0])
        XCTAssertEqual(layout.items.map(\.columnCount), [2, 2, 1])
    }

    func testIslandSwitchesToTheTimedTaskWhenItStarts() {
        var state = TaskActivityAttributes.ContentState(
            taskID: "a", title: "A", label: "A", followingTitle: "B", openCount: 3
        )
        state.upcoming = .init(taskID: "m", title: "M", label: "M", startsAt: at(11), endsAt: at(11.5))
        XCTAssertEqual(state.current(isStale: false, now: at(10.5)).taskID, "a")
        XCTAssertEqual(state.current(isStale: true, now: at(10.5)).taskID, "a")
        let switched = state.current(isStale: true, now: at(11))
        XCTAssertEqual(switched.taskID, "m")
        XCTAssertEqual(switched.followingTitle, "A")
    }
}
