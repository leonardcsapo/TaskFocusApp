import SwiftUI
import UIKit

/// When iOS is very busy during a move, SwiftUI's list can lose track of it: the row
/// stays lifted, or an empty space stays between the rows, until the app is restarted.
/// This looks for that after each touch, so that the list can be built again.
@MainActor
final class ListRepair {
    var onBroken: () -> Void = {}
    private var check: Task<Void, Never>?

    func touchBegan() { check?.cancel() }

    func touchEnded(in view: UIView?) {
        check?.cancel()
        check = Task { [weak self, weak view] in
            var brokenSeconds = 0
            // A move by holding goes on after iOS cancels the touch, so keep looking for a while.
            for _ in 0..<20 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let view, let list = Self.list(near: view) else { return }
                brokenSeconds = Self.isMoving(list) || Self.isWhole(list) ? 0 : brokenSeconds + 1
                // One second could be an animation.
                if brokenSeconds == 2 {
                    self?.onBroken()
                    return
                }
            }
        }
    }

    /// Whether the rows of each section follow each other without space or overlap.
    private static func isWhole(_ list: UICollectionView) -> Bool {
        let sections = Dictionary(grouping: list.indexPathsForVisibleItems, by: \.section)
        return sections.values.allSatisfy { paths in
            let frames = paths.sorted().compactMap { list.cellForItem(at: $0)?.frame }
            return zip(frames, frames.dropFirst()).allSatisfy { abs($1.minY - $0.maxY) < 20 }
        }
    }

    private static func isMoving(_ list: UICollectionView) -> Bool {
        list.hasActiveDrag || list.hasActiveDrop || list.isTracking || list.isDecelerating
    }

    /// SwiftUI doesn't say which view it adds the recognizer to, so look inside and around it.
    private static func list(near view: UIView) -> UICollectionView? {
        var place: UIView? = view
        while let current = place {
            if let found = list(in: current) { return found }
            place = current.superview
        }
        return nil
    }

    private static func list(in view: UIView) -> UICollectionView? {
        if let list = view as? UICollectionView { return list }
        for subview in view.subviews {
            if let found = list(in: subview) { return found }
        }
        return nil
    }
}
