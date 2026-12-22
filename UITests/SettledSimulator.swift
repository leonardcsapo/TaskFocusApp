import XCTest

/// A freshly started simulator is so slow in its first minutes that iOS itself loses
/// moves: a task is put back, or its row is left hanging in the wrong place. In a
/// comparison on GitHub's Macs this happened to 5 of the first 7 moves and to none of
/// the 27 after that, whatever the app did. So the tests wait for that to be over.
@MainActor
enum SettledSimulator {
    private static let firstUse = Date.now

    static func wait() {
        let end = firstUse + 5 * 60
        guard Date.now < end else { return }
        // Starting the app is part of what makes the simulator slow at first.
        XCUIApplication().launch()
        Thread.sleep(forTimeInterval: max(0, end.timeIntervalSinceNow))
    }
}
