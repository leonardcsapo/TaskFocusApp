import SwiftUI

struct UndoOffer: Identifiable {
    /// The UI test sets a longer time at launch, because GitHub's simulators are slow.
    static let seconds = UserDefaults.standard.object(forKey: "undoSeconds") == nil
        ? 5 : UserDefaults.standard.double(forKey: "undoSeconds")

    let id = UUID()
    let message: String
    /// Nil for a message that has nothing to undo.
    var action: (() -> Void)?
}

struct UndoToast: View {
    let actions: TaskActions

    var body: some View {
        ZStack {
            if let offer = actions.undo {
                HStack {
                    Text(offer.message)
                        .lineLimit(1)
                    Spacer()
                    if let action = offer.action {
                        Button("Undo") {
                            action()
                            actions.undo = nil
                        }
                        .fontWeight(.semibold)
                    }
                }
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(.secondarySystemGroupedBackground), in: .capsule)
                .shadow(color: .black.opacity(0.1), radius: 10, y: 2)
                .padding(.horizontal)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.default, value: actions.undo?.id)
    }
}
