import SwiftUI

struct UndoOffer: Identifiable {
    let id = UUID()
    let message: String
    let action: () -> Void
}

struct UndoToast: View {
    let offer: UndoOffer
    let onClose: () -> Void

    var body: some View {
        HStack {
            Text(offer.message)
                .lineLimit(1)
            Spacer()
            Button("Undo") {
                offer.action()
                onClose()
            }
            .fontWeight(.semibold)
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: .capsule)
        .padding(.horizontal)
    }
}
