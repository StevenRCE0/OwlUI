import SwiftUI

/// Starting points close to Sailfish's Silica, to be tuned on devices.
enum PufferfishMetrics {
    static let itemHeight: CGFloat = 52
    static let labelHeight: CGFloat = 32

    /// Letting go before this never chooses anything.
    static let revealThreshold: CGFloat = 20
    /// How much of an entry has to be revealed before it's highlighted.
    static let highlightStartOffset: CGFloat = 36
    /// How far past the last entry to pull for the menu to stay open.
    static let openLockExtraDistance: CGFloat = 56
    /// In points per second.
    static let flickOpenVelocity: CGFloat = 900
    /// How far up to drag or scroll for an open menu to close.
    static let dismissDistance: CGFloat = 24
    /// Higher values make pulling past the last entry feel looser.
    static let dampingScale: CGFloat = 24
    /// Room for the menu to be pulled past its full height.
    static let maximumOvershoot: CGFloat = 120
    /// Leeway for a scroll view to count as being at its top.
    static let topTolerance: CGFloat = 1

    /// Of entries that aren't selected, during a pull.
    static let dimmedOpacity = 0.5
    static let indicatorFadeDistance: CGFloat = 28

    static let hintLineHeight: CGFloat = 2
    /// The line of the minimal theme.
    static let thinLineHeight: CGFloat = 1
    static let hintGlowHeight: CGFloat = 14
    static let hintHeight = hintLineHeight + hintGlowHeight
    /// How far the shadow reaches below the middle of the menu's edge.
    static let shadowHeight: CGFloat = 18

    static let confirmFlash: Duration = .milliseconds(360)
    static let reducedConfirmFlash: Duration = .milliseconds(150)
    static let close: Duration = .milliseconds(280)
    static let busyPulse: TimeInterval = 1.4
}

extension Animation {
    /// The menu locking open and springing back.
    static let pufferfishSpring = Animation.spring(response: 0.28, dampingFraction: 0.85)
    /// Catches up with a finger that took hold of the menu while it was closing.
    static let pufferfishCatchUp = Animation.interactiveSpring(response: 0.15)
    static let pufferfishHighlight = Animation.easeOut(duration: 0.12)
    /// The light moving between the menu's edge and its items.
    static let pufferfishLight = Animation.snappy(duration: 0.2)
}

/// What the state machine knows about an entry.
struct PufferfishEntryDescriptor: Identifiable, Equatable, Sendable {
    let id: PufferfishEntryID
    var height = PufferfishMetrics.itemHeight
    var isSelectable = true
    var closesImmediately = false
}

/// Where entries are, and which one a pull reaches. The first entry is at the top and is reached first.
struct PufferfishMenuLayout: Equatable, Sendable {
    var entries: [PufferfishEntryDescriptor]

    var height: CGFloat { entries.reduce(0) { $0 + $1.height } }
    var openLockThreshold: CGFloat { height + PufferfishMetrics.openLockExtraDistance }

    func range(of id: PufferfishEntryID?) -> ClosedRange<CGFloat>? {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return nil }
        let top = entries[..<index].reduce(0) { $0 + $1.height }
        return top...top + entries[index].height
    }

    /// The entry reached by a pull, or nil if it's one that can't be selected.
    func selectableID(at offset: CGFloat) -> PufferfishEntryID? {
        let position = offset - PufferfishMetrics.highlightStartOffset
        guard position >= 0 else { return nil }
        var bottom: CGFloat = 0
        let entry = entries.first {
            bottom += $0.height
            return position < bottom
        } ?? entries.last
        return entry.flatMap { $0.isSelectable ? $0.id : nil }
    }

    /// Where an indicator is during a pull, from the top of the first entry.
    ///
    /// It never jumps. It comes in along with the edge, nearly stops at each item while that's what the pull
    /// reaches, and glides over whatever can't be selected. It's halfway between two items when the selection
    /// changes. Past the last one, it stays there.
    ///
    /// - Parameters:
    ///   - anchor: Where in an item it stops, from 0 at the top to 1 at the bottom.
    func indicatorPosition(at offset: CGFloat, anchor: CGFloat) -> CGFloat {
        let edge = revealedHeight(at: offset)
        // The pulls that are in the middle of an item's reach, and where the indicator is then.
        let stops = entries.filter(\.isSelectable).compactMap { range(of: $0.id) }.map {
            (
                offset: ($0.lowerBound + $0.upperBound) / 2 + PufferfishMetrics.highlightStartOffset,
                position: $0.lowerBound + anchor * ($0.upperBound - $0.lowerBound)
            )
        }
        guard let first = stops.first, let last = stops.last else { return edge }

        if offset <= first.offset {
            // Starts at the finger's speed, or slower if it would have to turn back.
            let speed = min(1, 3 * first.position / first.offset)
            let t = max(0, offset / first.offset)
            let position = first.offset * speed * t * (1 - t) * (1 - t) + first.position * t * t * (3 - 2 * t)
            return min(edge, position)
        }
        if let next = stops.firstIndex(where: { offset < $0.offset }) {
            let from = stops[next - 1], to = stops[next]
            let t = Self.eased((offset - from.offset) / (to.offset - from.offset))
            return min(edge, from.position + (to.position - from.position) * t)
        }
        return min(edge, last.position)
    }

    /// An indicator fades out where a pull stops reaching the last item.
    func indicatorOpacity(at offset: CGFloat, locksOpen: Bool) -> CGFloat {
        guard let deselection = deselectionOffset(locksOpen: locksOpen) else { return 1 }
        let distance = PufferfishMetrics.indicatorFadeDistance
        return 1 - Self.eased((offset - deselection + distance) / distance)
    }

    /// How far to pull for the last item to lose the selection, or nil if it never does.
    private func deselectionOffset(locksOpen: Bool) -> CGFloat? {
        guard let bottom = range(of: entries.last(where: \.isSelectable)?.id)?.upperBound else { return nil }
        if bottom < height { return bottom + PufferfishMetrics.highlightStartOffset }
        return locksOpen ? openLockThreshold : nil
    }

    /// Flat at both ends, in speed as well as in acceleration.
    private static func eased(_ t: CGFloat) -> CGFloat {
        let t = min(1, max(0, t))
        return t * t * t * (t * (6 * t - 15) + 10)
    }

    /// Where the menu's edge is when this much is revealed, from the top of the screen.
    ///
    /// The first bit of a pull also gets the edge past the status bar, where there can't be any entries.
    static func edge(revealing height: CGFloat, below topInset: CGFloat) -> CGFloat {
        height + topInset * min(1, max(0, height / PufferfishMetrics.highlightStartOffset))
    }

    /// How far the menu opens for a pull. It follows the finger up to its full height, and resists after that.
    func revealedHeight(at offset: CGFloat) -> CGFloat {
        let excess = offset - height
        guard excess > 0 else { return max(0, offset) }
        let scale = PufferfishMetrics.dampingScale
        return height + scale * log(1 + excess / scale)
    }
}
