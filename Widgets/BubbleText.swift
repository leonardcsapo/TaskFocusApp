import SwiftUI

/// The start of the task's name in two small lines. iOS makes the island's bubble at most
/// 45 points wide.
struct BubbleText: View {
    let label: String

    var body: some View {
        VStack(spacing: -1) {
            // Lines of their own keep iOS from breaking a long word in the middle.
            ForEach(Array(Self.lines(of: label).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .lineLimit(1)
                    .allowsTightening(true)
                    .minimumScaleFactor(0.65)
            }
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(.orange)
        // Takes less when iOS offers less. A fixed width with a circle in its place for a
        // narrow bubble showed only the circle on an iPhone 17.
        .frame(minWidth: 0, idealWidth: 39, maxWidth: 39)
    }

    /// The first line takes as many whole words as fit, about eight letters. The rest goes
    /// on the second, where iOS cuts it off. A name that fits on one line gets two, so that
    /// its letters are larger.
    static func lines(of label: String) -> [String] {
        let words = label.split(whereSeparator: \.isWhitespace)
        guard var first = words.first.map(String.init) else { return [] }
        var used = 1
        while used < words.count - 1, first.count + 1 + words[used].count <= 8 {
            first += " " + words[used]
            used += 1
        }
        let rest = words.dropFirst(used).joined(separator: " ")
        return rest.isEmpty ? [first] : [first, rest]
    }
}
