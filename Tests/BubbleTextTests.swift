import SwiftUI
import XCTest

/// The simulator never shows two Live Activities of one app, so the real bubble can't be tested
/// there. This draws its text at the sizes that Apple gives for the bubble.
final class BubbleTextTests: XCTestCase {
    @MainActor
    func testNamesFitTheBubble() throws {
        for label in ["Gym", "Call mum", "Groceries", "Water the plants", "Call the dentist"] {
            let image = try draw(label, width: 45)
            XCTAssertEqual(image.size.width, 42, accuracy: 1, label)
            XCTAssertLessThanOrEqual(image.size.height, 36.67, label)
        }
    }

    @MainActor
    func testNarrowBubbleShowsTheCircle() throws {
        XCTAssertLessThanOrEqual(try draw("Water the plants", width: 28).size.width, 28)
    }

    @MainActor
    private func draw(_ label: String, width: CGFloat) throws -> UIImage {
        let renderer = ImageRenderer(content: BubbleText(label: label).background(.black))
        renderer.proposedSize = ProposedViewSize(width: width, height: 36.67)
        renderer.scale = 8
        let image = try XCTUnwrap(renderer.uiImage)
        let attachment = XCTAttachment(image: image)
        attachment.name = "bubble-\(Int(width))-\(label)"
        attachment.lifetime = .keepAlways
        add(attachment)
        return image
    }
}
