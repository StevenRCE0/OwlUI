#if os(macOS)
import AppKit
import Testing
@testable import PufferfishUI

struct PufferfishScrollTrackerTests {
    private typealias Sample = PufferfishScrollTracker.Sample
    private var tracker = PufferfishScrollTracker()

    private mutating func track(
        _ sample: Sample, isOpen: Bool = false, isAtTop: Bool = true
    ) -> (events: [PufferfishInputEvent], disposition: PufferfishScrollTracker.Disposition) {
        tracker.track(sample, isOpen: isOpen) { isAtTop }
    }

    @Test mutating func pullsAreTakenWithTheirMomentum() {
        #expect(track(Sample(phase: .mayBegin)).disposition == .take)
        var result = track(Sample(phase: .began, deltaY: 4, timestamp: 1))
        #expect(result.events == [.dragBegan(startedAtTop: true), .dragChanged(offset: 4, isDirect: true)])
        #expect(result.disposition == .take)
        // Still a pull after the scroll view would have left its top.
        result = track(Sample(phase: .changed, deltaY: 40, timestamp: 1.05), isAtTop: false)
        #expect(result.events == [.dragChanged(offset: 44, isDirect: true)])
        result = track(Sample(phase: .ended, timestamp: 1.12))
        #expect(result.events == [.dragEnded(offset: 44, velocity: 400, isDirect: true)])
        for phase in [.began, .changed, .ended] as [NSEvent.Phase] {
            result = track(Sample(momentumPhase: phase, deltaY: 50))
            #expect(result.events.isEmpty)
            #expect(result.disposition == .take)
        }
    }

    @Test mutating func scrollsFromBelowTheTopArePassedOnToTheirEnd() {
        for sample in [
            Sample(phase: .mayBegin), Sample(phase: .began, deltaY: 10), Sample(phase: .changed, deltaY: 300),
            Sample(phase: .ended), Sample(momentumPhase: .began, deltaY: 80), Sample(momentumPhase: .ended),
        ] {
            let result = track(sample, isAtTop: sample.phase == .changed)
            #expect(result.events.isEmpty)
            #expect(result.disposition == .pass)
        }
    }

    @Test(arguments: [(0, -5), (9, 5)] as [(CGFloat, CGFloat)])
    mutating func otherDirectionsArePassedOn(deltaX: CGFloat, deltaY: CGFloat) {
        #expect(track(Sample(phase: .began, deltaX: deltaX, deltaY: deltaY)).disposition == .pass)
        #expect(track(Sample(phase: .changed, deltaY: 50)).events.isEmpty)
    }

    @Test mutating func waitsForAGestureToMove() {
        #expect(track(Sample(phase: .began)).disposition == .hold)
        #expect(track(Sample(phase: .changed, deltaY: -3)).disposition == .release)
        #expect(track(Sample(phase: .changed, deltaY: 50)).disposition == .pass)

        #expect(track(Sample(phase: .began)).disposition == .hold)
        let events = track(Sample(phase: .changed, deltaY: 3)).events
        #expect(events == [.dragBegan(startedAtTop: true), .dragChanged(offset: 3, isDirect: true)])
        #expect(track(Sample(phase: .cancelled)).events == [.dragCancelled])
    }

    @Test mutating func aWheelOnlyClosesTheMenu() {
        #expect(track(Sample(deltaY: 10, isPrecise: false)).disposition == .pass)
        #expect(track(Sample(deltaY: 10, isPrecise: false), isOpen: true).events.isEmpty)
        let result = track(Sample(deltaY: -1, isPrecise: false), isOpen: true)
        #expect(result.events == [.dismissRequested])
        #expect(result.disposition == .take)
    }

    @Test mutating func anOpenMenuTakesEveryScroll() {
        let result = track(Sample(phase: .began, deltaY: -30), isOpen: true, isAtTop: false)
        #expect(result.events == [.dragBegan(startedAtTop: true), .dragChanged(offset: -30, isDirect: true)])
    }
}
#endif
