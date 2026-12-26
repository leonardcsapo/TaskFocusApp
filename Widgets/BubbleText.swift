import SwiftUI

/// The start of the task's name in two small lines. iOS makes the island's bubble at most
/// 45 points wide. In landscape it can be too narrow for text, so a circle takes its place.
struct BubbleText: View {
    let label: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            VStack(spacing: -1) {
                // Lines of their own keep iOS from breaking a long word in the middle.
                ForEach(Array(Self.lines(of: label).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .font(.system(size: 10.5, weight: .semibold))
            .frame(width: 39) // Clear of the bubble's round ends.
            Image(systemName: "circle")
        }
        .foregroundStyle(.orange)
    }

    /// The first line takes as many whole words as fit, about eight letters. The rest goes
    /// on the second, where iOS cuts it off.
    static func lines(of label: String) -> [String] {
        let words = label.split(whereSeparator: \.isWhitespace)
        guard var first = words.first.map(String.init) else { return [] }
        var used = 1
        while used < words.count, first.count + 1 + words[used].count <= 8 {
            first += " " + words[used]
            used += 1
        }
        let rest = words.dropFirst(used).joined(separator: " ")
        return rest.isEmpty ? [first] : [first, rest]
    }
}
