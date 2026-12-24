import CoreGraphics
import Testing
@testable import PufferfishUI

/// Reached at 36, 88 (a label), 120 (disabled), 172 and 224. Locks open at 296.
private let entries: [PufferfishEntryDescriptor] = [
    .init(id: "refresh"),
    .init(id: "label", height: PufferfishMetrics.labelHeight, isSelectable: false),
    .init(id: "disabled", isSelectable: false),
    .init(id: "new"),
    .init(id: "clear", closesImmediately: true),
]

struct PufferfishMenuStateTests {
    private var state = PufferfishMenuState(entries: entries)

    @discardableResult
    private mutating func send(_ events: PufferfishInputEvent...) -> [PufferfishMenuEffect] {
        events.flatMap { state.handle($0) }
    }

    @discardableResult
    private mutating func pull(to offset: CGFloat) -> [PufferfishMenuEffect] {
        send(.dragBegan(startedAtTop: true), .dragChanged(offset: offset, isDirect: true))
    }

    @discardableResult
    private mutating func release(at offset: CGFloat, velocity: CGFloat = 0) -> [PufferfishMenuEffect] {
        send(.dragEnded(offset: offset, velocity: velocity, isDirect: true))
    }

    // MARK: Accidental input

    @Test(arguments: [false, true])
    mutating func momentumChangesNothing(whilePulling: Bool) {
        if whilePulling { pull(to: 60) }
        let before = state
        let effects = send(
            .dragChanged(offset: 200, isDirect: false),
            .dragEnded(offset: 400, velocity: 2000, isDirect: false)
        )
        #expect(state == before)
        #expect(effects.isEmpty)
    }

    @Test(arguments: [PufferfishInputEvent.dragCancelled, .dragEnded(offset: 400, velocity: 2000, isDirect: true)])
    mutating func dragsFromBelowTheTopAreIgnoredUntilTheyEnd(end: PufferfishInputEvent) {
        send(.dragBegan(startedAtTop: false))
        for offset in stride(from: 0, through: 400, by: 20) {
            #expect(send(.dragChanged(offset: CGFloat(offset), isDirect: true)).isEmpty)
            #expect(state.phase == .ignoringGesture)
        }
        #expect(send(end).isEmpty)
        #expect(state.phase == .idle)
    }

    // MARK: Highlighting

    @Test mutating func highlightsOnlySelectableEntriesWithOneTickEach() {
        send(.dragBegan(startedAtTop: true))
        var ticks = 0
        var highlighted: [PufferfishEntryID] = []
        for offset in 0...290 {
            ticks += send(.dragChanged(offset: CGFloat(offset), isDirect: true)).count
            if let id = state.highlightedID, highlighted.last != id { highlighted.append(id) }
        }
        #expect(highlighted == ["refresh", "new", "clear"])
        #expect(ticks == 3)
    }

    @Test(arguments: [(35, nil), (36, "refresh"), (88, nil), (120, nil), (172, "new"), (295, "clear"), (296, nil)]
        as [(CGFloat, PufferfishEntryID?)])
    mutating func highlightsWhatThePullReaches(offset: CGFloat, id: PufferfishEntryID?) {
        pull(to: offset)
        #expect(state.phase == .pulling(offset: offset, highlightedID: id))
    }

    @Test mutating func pullingBackPastTheStartStaysAtZero() {
        pull(to: 60)
        send(.dragChanged(offset: -40, isDirect: true))
        #expect(state.phase == .pulling(offset: 0, highlightedID: nil))
    }

    @Test mutating func pullingFarEnoughToLockOpenIsFeltOncePerPass() {
        pull(to: 295)
        #expect(send(.dragChanged(offset: 296, isDirect: true)) == [.haptic(.open)])
        #expect(send(.dragChanged(offset: 330, isDirect: true)).isEmpty)
        #expect(send(.dragChanged(offset: 280, isDirect: true)) == [.haptic(.selection)])
        #expect(send(.dragChanged(offset: 300, isDirect: true)) == [.haptic(.open)])
        #expect(release(at: 300) == [.haptic(.open)])
    }

    @Test mutating func withoutLockingALongPullIsNotFelt() {
        state.allowsLockOpen = false
        pull(to: 295)
        #expect(send(.dragChanged(offset: 400, isDirect: true)).isEmpty)
    }

    // MARK: Letting go

    @Test(arguments: [10, 30, 100, 130] as [CGFloat])
    mutating func lettingGoOfNothingCloses(offset: CGFloat) {
        pull(to: offset)
        #expect(release(at: offset).isEmpty)
        #expect(state.phase == .closing(fromOffset: offset))
        #expect(send(.closeAnimationFinished).isEmpty)
        #expect(state.phase == .idle)
    }

    @Test mutating func aFlickBelowTheThresholdCloses() {
        pull(to: 10)
        release(at: 10, velocity: 3000)
        #expect(state.phase == .closing(fromOffset: 10))
    }

    @Test mutating func cancellingCloses() {
        pull(to: 60)
        #expect(send(.dragCancelled).isEmpty)
        #expect(state.phase == .closing(fromOffset: 60))
    }

    @Test(arguments: [(296, 0), (60, 900)] as [(CGFloat, CGFloat)])
    mutating func aLongPullOrAFlickLocksOpen(offset: CGFloat, velocity: CGFloat) {
        pull(to: offset)
        #expect(release(at: offset, velocity: velocity) == [.haptic(.open)])
        #expect(state.phase == .openLocked(highlightedID: nil))
        #expect(state.offset == state.layout.height)
    }

    @Test mutating func withoutLockingALongPullChoosesTheLastItem() {
        state.allowsLockOpen = false
        pull(to: 400)
        #expect(release(at: 400, velocity: 2000) == [.haptic(.confirm)])
        #expect(state.phase == .confirming(id: "clear", closesImmediately: true))
    }

    @Test mutating func aSingleItemIsChosenWithoutLocking() {
        state.updateEntries(Array(entries.prefix(3)))
        pull(to: 60)
        release(at: 60, velocity: 2000)
        #expect(state.phase == .confirming(id: "refresh", closesImmediately: false))
    }

    // MARK: Dimming

    @Test mutating func aPullDimsAllButTheSelectionUntilTheMenuIsGone() {
        #expect(state.focus == .everything)
        pull(to: 10)
        #expect(state.focus == .selection(nil))
        send(.dragChanged(offset: 60, isDirect: true))
        #expect(state.focus == .selection("refresh"))
        release(at: 60)
        #expect(state.focus == .selection("refresh"))
        send(.confirmAnimationFinished)
        #expect(state.focus == .selection("refresh"))
        send(.closeAnimationFinished)
        #expect(state.focus == .everything)
    }

    @Test mutating func nothingIsDimmedInADockedMenu() {
        pull(to: 400)
        release(at: 400)
        #expect(state.focus == .everything)
        send(.moveSelection(direction: .down))
        #expect(state.focus == .everything)
        send(.confirmSelection)
        #expect(state.focus == .everything)
        send(.confirmAnimationFinished)
        #expect(state.focus == .everything)
    }

    // MARK: Confirming

    @Test mutating func runsTheActionOnceAfterTheFlash() {
        pull(to: 60)
        #expect(release(at: 60) == [.haptic(.confirm)])
        let confirming = state
        let ignored = send(
            .itemTapped(id: "new"), .confirmSelection, .indicatorTapped, .dismissRequested, .outsideTapped,
            .dragBegan(startedAtTop: true), .dragChanged(offset: 200, isDirect: true),
            .dragEnded(offset: 200, velocity: 0, isDirect: true)
        )
        #expect(ignored.isEmpty)
        #expect(state == confirming)
        #expect(send(.confirmAnimationFinished, .confirmAnimationFinished) == [.performAction("refresh")])
        #expect(state.phase == .closing(fromOffset: 60))
    }

    @Test mutating func closingImmediatelySkipsTheSpring() {
        send(.indicatorTapped, .itemTapped(id: "clear"))
        #expect(send(.confirmAnimationFinished) == [.performAction("clear")])
        #expect(state.phase == .idle)
        #expect(state.offset == 0)
    }

    // MARK: Closing

    @Test mutating func closingIgnoresEverythingButANewDragFromTheTop() {
        pull(to: 60)
        send(.dragCancelled)
        let closing = state
        send(
            .dragChanged(offset: 200, isDirect: false), .dragChanged(offset: 200, isDirect: true),
            .dragBegan(startedAtTop: false)
        )
        #expect(state == closing)
        pull(to: 40)
        #expect(state.phase == .pulling(offset: 40, highlightedID: "refresh"))
        // Left over from the animation that was interrupted.
        send(.closeAnimationFinished)
        #expect(state.phase == .pulling(offset: 40, highlightedID: "refresh"))
    }

    // MARK: Open

    @Test mutating func arrowKeysSkipWhatCannotBeChosenAndStopAtTheEnds() {
        send(.indicatorTapped)
        var visited: [PufferfishEntryID?] = []
        for direction in [.down, .down, .down, .down, .up, .up, .up] as [PufferfishSelectionDirection] {
            send(.moveSelection(direction: direction))
            visited.append(state.highlightedID)
        }
        #expect(visited == ["refresh", "new", "clear", "clear", "new", "refresh", "refresh"])
    }

    @Test mutating func returnConfirmsAndEscapeCloses() {
        send(.indicatorTapped)
        #expect(send(.confirmSelection).isEmpty)
        send(.dismissRequested)
        #expect(state.phase == .closing(fromOffset: state.layout.height))
        send(.closeAnimationFinished, .indicatorTapped, .moveSelection(direction: .up), .confirmSelection)
        #expect(state.phase == .confirming(id: "clear", closesImmediately: true))
    }

    @Test mutating func tappingLeavesTheHighlightAlone() {
        send(.indicatorTapped)
        #expect(send(.itemTapped(id: "new")) == [.haptic(.confirm)])
        #expect(state.phase == .confirming(id: "new", closesImmediately: false))
        #expect(state.highlightedID == nil)
    }

    @Test mutating func pullsAndKeysKeepTheHighlightOnWhatTheyChose() {
        pull(to: 60)
        release(at: 60)
        #expect(state.highlightedID == "refresh")
        send(.confirmAnimationFinished, .closeAnimationFinished)
        send(.indicatorTapped, .moveSelection(direction: .up), .confirmSelection)
        #expect(state.highlightedID == "clear")
    }

    @Test mutating func tappingWhatCannotBeChosenDoesNothing() {
        send(.indicatorTapped)
        #expect(send(.itemTapped(id: "disabled"), .itemTapped(id: "label")).isEmpty)
        #expect(state.phase == .openLocked(highlightedID: nil))
    }

    @Test mutating func draggingUpClosesAndMomentumDoesNot() {
        send(.indicatorTapped, .dragBegan(startedAtTop: true))
        send(.dragChanged(offset: -100, isDirect: false), .dragChanged(offset: -10, isDirect: true))
        #expect(state.phase == .openLocked(highlightedID: nil))
        send(.dragChanged(offset: -PufferfishMetrics.dismissDistance, isDirect: true))
        #expect(state.phase == .closing(fromOffset: state.layout.height))
    }

    @Test mutating func theIndicatorNeedsSomethingToChoose() {
        state.updateEntries([entries[1], entries[2]])
        #expect(send(.indicatorTapped).isEmpty)
        #expect(state.phase == .idle)
    }

    // MARK: Changing entries

    @Test mutating func entriesCanChangeWhileInUse() {
        pull(to: 60)
        state.updateEntries(Array(entries.dropFirst(3)))
        #expect(state.highlightedID == "new")
        send(.dragCancelled, .closeAnimationFinished, .indicatorTapped, .moveSelection(direction: .down))
        state.updateEntries([entries[0], entries[4]])
        #expect(state.phase == .openLocked(highlightedID: nil))
        state.updateEntries([])
        #expect(state.phase == .idle)
    }

    // MARK: Layout

    @Test func rangesAreWhereEntriesAre() {
        #expect(state.layout.range(of: "refresh") == 0...52)
        #expect(state.layout.range(of: "disabled") == 84...136)
        #expect(state.layout.range(of: nil) == nil)
    }

    @Test(arguments: [0.5, 1] as [CGFloat])
    func theIndicatorNeverJumpsOrTurnsBack(anchor: CGFloat) {
        let step: CGFloat = 0.5
        let positions = stride(from: 0, through: 400, by: step).map {
            state.layout.indicatorPosition(at: $0, anchor: anchor)
        }
        #expect(positions.first == 0)
        for (offset, (position, next)) in zip(positions, positions.dropFirst()).enumerated() {
            #expect(next >= position - 0.001, "at \(CGFloat(offset) * step)")
            #expect(next - position < 5 * step, "at \(CGFloat(offset) * step)")
        }
    }

    @Test(arguments: [("refresh", 62), ("new", 198), ("clear", 250)] as [(PufferfishEntryID, CGFloat)])
    func theIndicatorNearlyStopsAtItems(id: PufferfishEntryID, offset: CGFloat) throws {
        let item = try #require(state.layout.range(of: id))
        let middle = (item.lowerBound + item.upperBound) / 2
        for offset in [offset - 4, offset, offset + 4] {
            #expect(state.layout.selectableID(at: offset) == id)
            #expect(abs(state.layout.indicatorPosition(at: offset, anchor: 0.5) - middle) < 1)
        }
    }

    @Test func theIndicatorIsHalfwayWhenTheSelectionChanges() {
        #expect(abs(state.layout.indicatorPosition(at: 224, anchor: 0.5) - 188) < 0.001)
    }

    @Test func theIndicatorFadesOutBelowTheLastItem() {
        let layout = state.layout
        let last = layout.height - PufferfishMetrics.itemHeight / 2
        #expect(layout.indicatorPosition(at: 400, anchor: 0.5) == last)
        #expect(layout.indicatorOpacity(at: 250, locksOpen: true) == 1)
        #expect(layout.indicatorOpacity(at: layout.openLockThreshold, locksOpen: true) == 0)
        #expect(layout.indicatorOpacity(at: 400, locksOpen: false) == 1)
    }

    @Test func theIndicatorFadesOutOverALabelAtTheEnd() {
        let layout = PufferfishMenuLayout(entries: Array(entries.prefix(2)))
        #expect(layout.indicatorOpacity(at: 60, locksOpen: false) == 1)
        #expect(layout.indicatorOpacity(at: 88, locksOpen: false) == 0)
    }

    @Test func theEdgeGetsPastTheStatusBarBeforeTheFirstItemIsReached() {
        #expect(PufferfishMenuLayout.edge(revealing: 0, below: 62) == 0)
        #expect(PufferfishMenuLayout.edge(revealing: PufferfishMetrics.highlightStartOffset, below: 62) == 98)
        #expect(PufferfishMenuLayout.edge(revealing: 200, below: 62) == 262)
    }

    @Test func pullingFollowsTheFingerThenResists() {
        let layout = state.layout
        #expect(layout.revealedHeight(at: 100) == 100)
        #expect(layout.revealedHeight(at: layout.height) == layout.height)
        let beyond = layout.revealedHeight(at: layout.openLockThreshold) - layout.height
        #expect(beyond > 0 && beyond < PufferfishMetrics.openLockExtraDistance)
    }
}

@MainActor
struct PufferfishMenuBuilderTests {
    @PufferfishMenuBuilder private func menu(showsLabel: Bool) -> [PufferfishEntry] {
        PufferfishMenuItem("One") {}
        if showsLabel { PufferfishMenuLabel("Label") }
        for index in 0..<2 {
            PufferfishMenuItem("Item", systemImage: "star", id: .init(index)) {}.disabled(index == 1)
        }
        PufferfishMenuItem("Last") {}
    }

    @Test func idsAreUniqueAndStayTheSameBetweenUpdates() {
        let ids = menu(showsLabel: true).map(\.id)
        #expect(Set(ids).count == 5)
        #expect(ids == menu(showsLabel: true).map(\.id))
    }

    @Test func ownIDsSurviveChangesBeforeThem() {
        #expect(menu(showsLabel: false)[1].id == menu(showsLabel: true)[2].id)
    }

    @Test func disabling() {
        #expect(menu(showsLabel: false).map { $0.item?.isEnabled } == [true, true, false, true])
        #expect(PufferfishMenuItem("") {}.disabled(true).disabled(false).isEnabled == false)
    }
}
