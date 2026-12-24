import SwiftUI

enum ProjectColor: String, CaseIterable {
    case red, orange, yellow, green, mint, teal, blue, indigo, purple, pink, brown, gray

    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .mint: .mint
        case .teal: .teal
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        case .brown: .brown
        case .gray: .gray
        }
    }
}

extension Project {
    var color: Color { (colorName.flatMap(ProjectColor.init) ?? .gray).color }
}

extension Priority {
    var name: String { "Priority \(rawValue)" }

    var color: Color {
        switch self {
        case .first: .red
        case .second: .orange
        case .third: .blue
        }
    }
}

struct ProjectIcon: View {
    /// Nil for the inbox.
    let project: Project?

    var body: some View {
        if let project {
            Image(systemName: "circle.fill")
                .imageScale(.small)
                .foregroundStyle(project.color)
        } else {
            Image(systemName: "tray")
                .foregroundStyle(.secondary)
        }
    }
}

/// The small project name on a task.
struct ProjectTag: View {
    let project: Project
    let section: ProjectSection?

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(project.color)
                .frame(width: 7, height: 7)
            Text(section.map { "\(project.name) / \($0.name)" } ?? project.name)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
