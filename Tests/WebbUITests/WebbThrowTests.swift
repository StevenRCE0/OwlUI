import CoreGraphics
import Testing
@testable import WebbUI

struct WebbThrowTests {
    @Test(arguments: [1, -1] as [CGFloat]) func passesTheThresholdOnceOnEitherSide(side: CGFloat) {
        var row = WebbThrow()
        row.drag(to: 24 * side, width: 100)
        #expect(row.passes == 0)
        for offset in [26, 60, 26, 24, 26] as [CGFloat] { row.drag(to: offset * side, width: 100) }
        #expect(row.passes == 1)
        row.release(isThrown: true)
        #expect(row.passes == 1)
    }

    @Test func passesAgainAfterGoingBack() {
        var row = WebbThrow()
        for offset in [30, 10, 30] as [CGFloat] { row.drag(to: offset, width: 100) }
        #expect(row.passes == 2)
    }

    @Test func aFlickPassesAsItsLetGo() {
        var row = WebbThrow()
        row.drag(to: 10, width: 100)
        row.release(isThrown: true)
        #expect(row.passes == 1)
    }

    @Test func fallingBackIsSilentAndStartsOver() {
        var row = WebbThrow()
        row.drag(to: 10, width: 100)
        row.release(isThrown: false)
        #expect(row.passes == 0)
        row.drag(to: 30, width: 100)
        row.release(isThrown: false)
        row.drag(to: 30, width: 100)
        #expect(row.passes == 2)
    }

    @Test func aRowWithoutAWidthYetIsIgnored() {
        var row = WebbThrow()
        row.drag(to: 30, width: 0)
        #expect(row.passes == 0)
    }
}
