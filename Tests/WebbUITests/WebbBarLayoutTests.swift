import CoreGraphics
import Testing
@testable import WebbUI

private func standardRows(_ count: Int) -> [CGFloat] {
    Array(repeating: 0, count: count)
}

struct WebbBarLayoutTests {
    private let phone = WebbBarLayout(contentHeights: standardRows(3), bottomInset: 34, cornerRadius: 62)

    @Test func rowsAreConcentricWithTheDisplay() {
        #expect(phone.margin == WebbMetrics.margin)
        #expect(phone.rowRadius + phone.margin == phone.cornerRadius)
        #expect(phone.rowHeight == 2 * phone.rowRadius)
    }

    @Test func rowsAreConcentricInsideTighterCorners() {
        let layout = WebbBarLayout(contentHeights: standardRows(3), bottomInset: 20, cornerRadius: 44)
        #expect(layout.rowRadius + layout.margin == layout.cornerRadius)
        #expect(layout.rowHeight == WebbMetrics.rowHeight)
    }

    @Test func rowsKeepAMarginAwayFromTheCorners() {
        let landscape = WebbBarLayout(contentHeights: standardRows(3), bottomInset: 20, cornerRadius: 0)
        #expect(landscape.margin == WebbMetrics.minimumMargin)
        #expect(landscape.rowHeight == WebbMetrics.rowHeight)
    }

    @Test func largeTextMakesRowsTallerWithTheSameCorners() {
        var layout = phone
        layout.minimumRowHeight = 90
        #expect(layout.rowHeight == 90)
        #expect(layout.rowRadius == phone.rowRadius)
    }

    @Test func growsForTallCustomRowsOnly() {
        var layout = phone
        layout.contentHeights = [0, phone.rowHeight - 10, phone.rowHeight + 40]
        let expected: CGFloat = phone.expandedHeight + 40
        #expect(layout.expandedHeight == expected)
        #expect(!layout.overflows)
    }

    @Test func makesRoomForStackedCardsAndGroups() {
        var layout = phone
        layout.stackedCardCount = 3
        layout.groupGapCount = 2
        let expected: CGFloat = phone.expandedHeight + 3 * WebbMetrics.stackOffset + 2 * WebbMetrics.groupSpacing
        #expect(layout.expandedHeight == expected)
    }

    @Test func stacksCardsAboveTheirFrontRow() {
        let rows = [0, 3, 2, 1, 0].map { WebbStackLayout.Row(depth: $0, hasGapAbove: $0 == 3) }
        let frames = WebbStackLayout.frames(rows: rows, width: 300) { _, _ in 64 }
        let front = 64 + WebbMetrics.rowSpacing + WebbMetrics.groupSpacing + 2 * WebbMetrics.stackOffset
        #expect(frames.map(\.minY) == [0, front - 14, front - 14, front - 7, front])
        #expect(frames.map(\.minX) == [0, 28, 28, 14, 0])
        #expect(frames.allSatisfy { $0.midX == 150 })
        #expect(WebbStackLayout.frames(rows: [], width: 300) { _, _ in 64 }.isEmpty)
    }

    @Test func overflowsPastTheRowOrHeightLimit() {
        #expect(!WebbBarLayout(contentHeights: standardRows(5), bottomInset: 34, cornerRadius: 62).overflows)
        #expect(WebbBarLayout(contentHeights: standardRows(6), bottomInset: 34, cornerRadius: 62).overflows)
        let short = WebbBarLayout(contentHeights: standardRows(5), bottomInset: 20, cornerRadius: 0, maximumHeight: 200)
        #expect(short.overflows)
        #expect(short.expandedHeight == 200)
    }

    @Test func draggingStaysBetweenTheTwoStates() {
        let raised: CGFloat = phone.collapsedHeight + 20
        let lowered: CGFloat = phone.expandedHeight - 20
        #expect(phone.height(isExpanded: false, lift: 20) == raised)
        #expect(phone.height(isExpanded: false, lift: -20) == phone.collapsedHeight)
        #expect(phone.height(isExpanded: true, lift: -20) == lowered)
    }

    @Test func resistsBeingPulledPastTheTop() {
        let travel = phone.expandedHeight - phone.collapsedHeight
        let slightly = phone.height(isExpanded: false, lift: travel + 20) - phone.expandedHeight
        let far = phone.height(isExpanded: false, lift: travel + 2000) - phone.expandedHeight
        #expect(slightly > 0 && slightly < 20)
        #expect(far > slightly && far < WebbMetrics.maximumOvershoot)
        #expect(phone.height(isExpanded: true, lift: 20) - phone.expandedHeight == slightly)
    }

    @Test func settlesInTheNearerState() {
        let travel = phone.expandedHeight - phone.collapsedHeight
        #expect(!phone.settlesExpanded(isExpanded: false, projectedLift: travel * 0.4))
        #expect(phone.settlesExpanded(isExpanded: false, projectedLift: travel * 0.6))
        #expect(phone.settlesExpanded(isExpanded: true, projectedLift: -travel * 0.4))
        #expect(!phone.settlesExpanded(isExpanded: true, projectedLift: -travel * 0.6))
    }

    @Test func aCancelledDragChangesNothing() {
        #expect(!phone.settlesExpanded(isExpanded: false, projectedLift: 0))
        #expect(phone.settlesExpanded(isExpanded: true, projectedLift: 0))
    }
}
