import CoreGraphics

/// The bar's measurements in both states, and in between while it's being dragged.
struct WebbBarLayout {
    /// The height of each row's custom content, or zero for a standard row.
    var contentHeights: [CGFloat]
    /// The number of cards that show behind all rows together.
    var stackedCardCount = 0
    /// The number of places with extra space around a group.
    var groupGapCount = 0
    /// The height that a row's text needs. Rows are taller where being concentric calls for it.
    var minimumRowHeight = WebbMetrics.rowHeight
    var barHeight = WebbMetrics.barHeight
    /// The home indicator's inset, or zero without one.
    var bottomInset: CGFloat
    /// The radius that makes the bar's own bottom corners concentric with the container's.
    var cornerRadius: CGFloat
    /// The most the dashboard can cover.
    var maximumHeight = CGFloat.infinity

    // MARK: Rows

    /// What's left of the container's radius inside the margin, so that a row's corners share
    /// their centre with the container's. A container with tighter corners gets round-ended rows.
    var rowRadius: CGFloat {
        max(WebbMetrics.rowHeight / 2, cornerRadius - WebbMetrics.margin)
    }

    /// The gap around the rows. The same on every side, which is the other half of being concentric.
    var margin: CGFloat {
        max(WebbMetrics.minimumMargin, cornerRadius - rowRadius)
    }

    /// Tall enough for the full radius at every corner.
    var rowHeight: CGFloat {
        max(minimumRowHeight, 2 * rowRadius)
    }

    // MARK: States

    var collapsedHeight: CGFloat {
        barHeight + (bottomInset > 0 ? WebbMetrics.homeIndicatorClearance : 0)
    }

    var expandedHeight: CGFloat {
        let visibleRows = WebbMetrics.maximumVisibleRows
        // A row that's cut off runs under the app's edge, so there's no margin above it.
        let limit = visibleRows * rowHeight + visibleRows.rounded(.down) * WebbMetrics.rowSpacing + margin
        return max(collapsedHeight, min(contentHeight, limit, maximumHeight))
    }

    var overflows: Bool { contentHeight > expandedHeight }

    private var contentHeight: CGFloat {
        let rows = contentHeights.reduce(0) { $0 + max(rowHeight, $1) }
        let stacks = CGFloat(stackedCardCount) * WebbMetrics.stackOffset
        let gaps = CGFloat(groupGapCount) * WebbMetrics.groupSpacing
        return rows + stacks + gaps + CGFloat(max(0, contentHeights.count - 1)) * WebbMetrics.rowSpacing + 2 * margin
    }

    // MARK: Dragging

    /// The bar's height once it has been dragged up by `lift` from one of its states.
    /// Past the expanded height it follows less and less, like a scroll view past its end.
    func height(isExpanded: Bool, lift: CGFloat) -> CGFloat {
        let start = isExpanded ? expandedHeight : collapsedHeight
        let height = max(start + lift, collapsedHeight)
        guard height > expandedHeight else { return height }
        let limit = WebbMetrics.maximumOvershoot
        return expandedHeight + limit * (1 - 1 / ((height - expandedHeight) * 0.55 / limit + 1))
    }

    /// Whether the bar should end up expanded when it's let go.
    func settlesExpanded(isExpanded: Bool, projectedLift: CGFloat) -> Bool {
        height(isExpanded: isExpanded, lift: projectedLift) > (collapsedHeight + expandedHeight) / 2
    }
}
