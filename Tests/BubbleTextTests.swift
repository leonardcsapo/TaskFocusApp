import SwiftUI
import XCTest

/// The simulator never shows two Live Activities of one app, so the real bubble can't be tested
/// there. This draws its text at the sizes that Apple gives for the bubble.
final class BubbleTextTests: XCTestCase {
    func testLinesKeepWordsWhole() {
        XCTAssertEqual(BubbleText.lines(of: "Gym"), ["Gym"])
        XCTAssertEqual(BubbleText.lines(of: "Groceries"), ["Groceries"])
        XCTAssertEqual(BubbleText.lines(of: "Call mum"), ["Call", "mum"])
        XCTAssertEqual(BubbleText.lines(of: "Call the  dentist"), ["Call the", "dentist"])
        XCTAssertEqual(BubbleText.lines(of: "Water the plants"), ["Water", "the plants"])
        XCTAssertEqual(BubbleText.lines(of: " "), [])
    }

    @MainActor
    func testNamesFitTheBubble() throws {
        for label in ["Gym", "Call mum", "Groceries", "Appointment", "Water the plants", "Call the dentist"] {
            let size = try draw(BubbleText(label: label), width: 45).size
            XCTAssertEqual(size.width, 39, accuracy: 1, label)
            XCTAssertLessThanOrEqual(size.height, 30, label)

            let bubble = BubbleText(label: label)
                .frame(width: 45, height: 36.67)
                .background(.black)
                .clipShape(.capsule)
            let attachment = XCTAttachment(image: try draw(bubble, width: 45))
            attachment.name = "bubble-\(label)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    /// iOS keeps margins of its own, so less than 45 points can be left.
    @MainActor
    func testNarrowBubbleStillShowsText() throws {
        let oneLine = try draw(BubbleText(label: "Gym"), width: 28).size.height
        for width in [28.0, 34.0] {
            let image = try draw(BubbleText(label: "Water the plants").background(.black), width: width)
            XCTAssertEqual(image.size.width, width, accuracy: 1)
            XCTAssertGreaterThan(image.size.height, oneLine * 1.4, "Both lines should show")
            let attachment = XCTAttachment(image: image)
            attachment.name = "bubble-narrow-\(Int(width))"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    @MainActor
    private func draw(_ view: some View, width: CGFloat) throws -> UIImage {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: width, height: 36.67)
        renderer.scale = 8
        return try XCTUnwrap(renderer.uiImage)
    }
}
