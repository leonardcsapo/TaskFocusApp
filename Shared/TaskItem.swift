import Foundation

/// Tasks are saved as JSON. Give any property added later an optional type, so
/// that lists saved by earlier versions still load.
struct TaskItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    /// Replaces the title in the compact island, where little text fits.
    var islandLabel: String?
    var notes: String?
    var completedAt: Date?

    var isOpen: Bool { completedAt == nil }
}
