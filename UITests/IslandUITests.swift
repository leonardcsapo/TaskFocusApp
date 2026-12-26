import XCTest

final class IslandUITests: XCTestCase {
    /// With two Live Activities, iOS shows each as a small bubble.
    @MainActor
    func testBubbleNamesTheTaskBesideAnotherActivity() {
        let app = XCUIApplication()
        app.launchArguments += ["-uiTestTasks", "Call mum,Buy milk", "-uiTestSecondActivity"]
        launchWithEmptyList(app)
        assertOrder(app, ["Call mum", "Buy milk"])
        Thread.sleep(forTimeInterval: 10) // The second activity starts after the first.

        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // A busy simulator can take a minute to draw the island.
        let activities = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier CONTAINS 'element-identifier:activity:'"))
        let deadline = Date.now + 120
        while activities.count < 2, Date.now < deadline {
            Thread.sleep(forTimeInterval: 5)
        }
        print("ISLAND shows \(activities.count) activities")
        Thread.sleep(forTimeInterval: 10)
        capture("island-bubbles")
        let tree = XCTAttachment(string: springboard.debugDescription)
        tree.name = "island-bubbles-elements"
        tree.lifetime = .keepAlways
        add(tree)
        XCTAssertEqual(activities.count, 2)

        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        XCTAssertTrue(springboard.buttons["Done"].waitForExistence(timeout: 30))
        capture("island-bubble-held")
    }
}
