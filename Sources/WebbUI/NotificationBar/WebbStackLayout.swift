import SwiftUI

/// A column of rows in which folded groups are stacked up behind their front rows.
///
/// Every card is a row of its own, whether or not it's stacked, so folding and unfolding only
/// moves them. A group's front row is its last, and is drawn on top.
struct WebbStackLayout: Layout {
    struct Row {
        /// How many cards are in front of it in its stack.
        var depth = 0
        var hasGapAbove = false
    }

    struct RowKey: LayoutValueKey {
        static let defaultValue = Row()
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: frames(for: subviews, width: width).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: nil)
            )
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        Self.frames(rows: subviews.map { $0[RowKey.self] }, width: width) { index, width in
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
    }

    static func frames(rows: [Row], width: CGFloat, height: (_ index: Int, _ width: CGFloat) -> CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var top: CGFloat = 0
        while frames.count < rows.count {
            // The cards behind a front row come right before it.
            let back = frames.count
            let front = rows[back...].firstIndex { $0.depth == 0 } ?? rows.count - 1
            if rows[back].hasGapAbove { top += WebbMetrics.groupSpacing }
            let frontTop = top + CGFloat(min(front - back, WebbMetrics.maximumStackDepth)) * WebbMetrics.stackOffset
            for index in back...front {
                let depth = CGFloat(min(rows[index].depth, WebbMetrics.maximumStackDepth))
                let inset = depth * WebbMetrics.stackInset
                let rowWidth = max(0, width - 2 * inset)
                frames.append(CGRect(
                    x: inset, y: frontTop - depth * WebbMetrics.stackOffset, width: rowWidth, height: height(index, rowWidth)
                ))
            }
            top = frames[front].maxY + WebbMetrics.rowSpacing
        }
        return frames
    }
}
