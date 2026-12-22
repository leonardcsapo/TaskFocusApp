import SwiftUI

struct UndoOffer: Identifiable {
    let id = UUID()
    let message: String
    let action: () -> Void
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
                    Button("Undo") {
                        offer.action()
                        actions.undo = nil
                    }
                    .fontWeight(.semibold)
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
