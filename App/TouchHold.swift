import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Knows whether a finger is on the task list. Redrawing the list while a task is
/// being moved leaves its row hanging, so the clock waits for that to be over.
@MainActor
final class TouchHold {
    private var heldUntil = Date.distantPast

    func waitUntilFree() async {
        while heldUntil > .now, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(0.5))
        }
    }

    /// The limits keep the clock from stopping if iOS never reports the end.
    fileprivate func began() { heldUntil = .now + 60 }
    /// Leaves time for the row to settle.
    fileprivate func ended() { heldUntil = .now + 1 }
    /// iOS also cancels a touch when it turns into a drag, and then doesn't say when that ends.
    fileprivate func cancelled() { heldUntil = .now + 10 }
}

struct TouchWatcher: UIGestureRecognizerRepresentable {
    let hold: TouchHold
    let repair: ListRepair

    func makeUIGestureRecognizer(context: Context) -> Recognizer { Recognizer(hold: hold, repair: repair) }

    /// Only watches touches. It never recognizes anything, so it can't get in the way
    /// of scrolling, swiping or moving.
    final class Recognizer: UIGestureRecognizer {
        private let hold: TouchHold
        private let repair: ListRepair

        init(hold: TouchHold, repair: ListRepair) {
            self.hold = hold
            self.repair = repair
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            hold.began()
            repair.touchBegan()
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            hold.ended()
            repair.touchEnded(in: view)
            state = .failed
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            hold.cancelled()
            repair.touchEnded(in: view)
            state = .failed
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }
}
