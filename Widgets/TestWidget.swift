import SwiftUI
import WidgetKit

/// Shows fixed text, only to find out whether Home Screen widgets work when the
/// app is sideloaded. Showing the real task would need an App Group.
struct TestWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TestWidget", provider: TestProvider()) { _ in
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.orange)
                Text("Widgets work")
                    .font(.headline)
            }
            .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Island Test")
        .description("Checks that widgets work on this iPhone.")
        .supportedFamilies([.systemSmall])
    }
}

struct TestEntry: TimelineEntry {
    let date: Date
}

struct TestProvider: TimelineProvider {
    func placeholder(in context: Context) -> TestEntry {
        TestEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (TestEntry) -> Void) {
        completion(TestEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TestEntry>) -> Void) {
        completion(Timeline(entries: [TestEntry(date: .now)], policy: .never))
    }
}
