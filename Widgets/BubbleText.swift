import SwiftUI

/// The start of the task's name in two small lines. iOS makes the island's bubble at most
/// 45 points wide. In landscape it can be too narrow for text, so a circle takes its place.
struct BubbleText: View {
    let label: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .frame(width: 42)
            Image(systemName: "circle")
        }
        .foregroundStyle(.orange)
    }
}
