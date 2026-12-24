import CoreGraphics

public enum PufferfishSelectionDirection: Sendable, Equatable {
    case up, down
}

/// Something that happened to a pull-down menu, whichever platform or device it came from.
///
/// Offsets are measured from where the drag began, with down as positive. `isDirect` is false for
/// movement that nobody's fingers are causing, such as momentum.
public enum PufferfishInputEvent: Sendable, Equatable {
    case dragBegan(startedAtTop: Bool)
    case dragChanged(offset: CGFloat, isDirect: Bool)
    /// The velocity is in points per second.
    case dragEnded(offset: CGFloat, velocity: CGFloat, isDirect: Bool)
    case dragCancelled
    case indicatorTapped
    case itemTapped(id: PufferfishEntry.ID)
    case outsideTapped
    case moveSelection(direction: PufferfishSelectionDirection)
    case confirmSelection
    case dismissRequested
    case confirmAnimationFinished
    case closeAnimationFinished
}

enum PufferfishMenuFocus: Sendable, Equatable {
    case everything
    case selection(PufferfishEntryID?)

    func includes(_ id: PufferfishEntryID) -> Bool {
        switch self {
        case .everything: true
        case .selection(let selectedID): id == selectedID
        }
    }
}

public enum PufferfishMenuPhase: Sendable, Equatable {
    case idle
    /// A drag that didn't start at the top, which is ignored until it ends.
    case ignoringGesture
    case pulling(offset: CGFloat, highlightedID: PufferfishEntry.ID?)
    case openLocked(highlightedID: PufferfishEntry.ID?)
    /// The chosen item is flashing.
    case confirming(id: PufferfishEntry.ID, closesImmediately: Bool)
    case closing(fromOffset: CGFloat)
}

/// What the owner of the state has to do after an event.
enum PufferfishMenuEffect: Sendable, Equatable {
    enum Haptic: Sendable, Equatable {
        case selection, open, confirm
    }

    case haptic(Haptic)
    case performAction(PufferfishEntryID)
}

/// The behaviour of a pull-down menu, without any of its views.
struct PufferfishMenuState: Equatable, Sendable {
    private(set) var phase = PufferfishMenuPhase.idle {
        didSet { updateFocus() }
    }
    /// What's dimmed: nothing while the menu is docked, and all but the selection from a pull until it's gone.
    private(set) var focus = PufferfishMenuFocus.everything
    /// How far the menu is pulled down, before any damping.
    private(set) var offset: CGFloat = 0
    private(set) var layout: PufferfishMenuLayout
    var allowsLockOpen = true
    /// What was highlighted when an item was chosen. Tapping an item leaves that alone.
    private var highlightWhenChosen: PufferfishEntryID?

    init(entries: [PufferfishEntryDescriptor] = [], allowsLockOpen: Bool = true) {
        layout = PufferfishMenuLayout(entries: entries)
        self.allowsLockOpen = allowsLockOpen
    }

    private mutating func updateFocus() {
        switch phase {
        case .pulling(_, let id): focus = .selection(id)
        case .openLocked, .idle, .ignoringGesture: focus = .everything
        // Stays the way it was when the menu was let go.
        case .confirming, .closing: break
        }
    }

    var highlightedID: PufferfishEntryID? {
        switch phase {
        case .pulling(_, let id), .openLocked(let id): id
        case .confirming: highlightWhenChosen
        case .idle, .ignoringGesture, .closing: nil
        }
    }

    /// With a single item to choose, there's nothing to keep the menu open for.
    var locksOpen: Bool {
        allowsLockOpen && selectableEntries.count > 1
    }

    private var selectableEntries: [PufferfishEntryDescriptor] {
        layout.entries.filter(\.isSelectable)
    }

    mutating func updateEntries(_ entries: [PufferfishEntryDescriptor]) {
        guard entries != layout.entries else { return }
        layout.entries = entries
        switch phase {
        case .pulling(let offset, _):
            phase = .pulling(offset: offset, highlightedID: hit(at: offset))
        case .openLocked(let id):
            if selectableEntries.isEmpty {
                reset()
            } else {
                offset = layout.height
                phase = .openLocked(highlightedID: selectable(id)?.id)
            }
        case .idle, .ignoringGesture, .confirming, .closing:
            break
        }
    }

    /// Closes a menu that went off screen. An item that was already chosen still finishes.
    mutating func reset() {
        if case .confirming = phase { return }
        phase = .idle
        offset = 0
    }

    mutating func handle(_ event: PufferfishInputEvent) -> [PufferfishMenuEffect] {
        switch phase {
        case .idle: handleIdle(event)
        case .ignoringGesture: handleIgnoring(event)
        case .pulling(let offset, let id): handlePulling(event, offset: offset, highlightedID: id)
        case .openLocked(let id): handleOpen(event, highlightedID: id)
        case .confirming(let id, let closesImmediately):
            handleConfirming(event, id: id, closesImmediately: closesImmediately)
        case .closing: handleClosing(event)
        }
    }

    // MARK: Phases

    private mutating func handleIdle(_ event: PufferfishInputEvent) -> [PufferfishMenuEffect] {
        switch event {
        case .dragBegan(let startedAtTop):
            begin(startedAtTop: startedAtTop)
            return []
        case .indicatorTapped where !selectableEntries.isEmpty:
            return open()
        default:
            return []
        }
    }

    private mutating func handleIgnoring(_ event: PufferfishInputEvent) -> [PufferfishMenuEffect] {
        switch event {
        case .dragBegan(let startedAtTop): begin(startedAtTop: startedAtTop)
        case .dragEnded, .dragCancelled: phase = .idle
        default: break
        }
        return []
    }

    private mutating func handlePulling(
        _ event: PufferfishInputEvent, offset: CGFloat, highlightedID: PufferfishEntryID?
    ) -> [PufferfishMenuEffect] {
        switch event {
        case .dragBegan(let startedAtTop):
            begin(startedAtTop: startedAtTop)
            return []
        case .dragChanged(let newOffset, isDirect: true):
            self.offset = max(0, newOffset)
            let id = hit(at: self.offset)
            phase = .pulling(offset: self.offset, highlightedID: id)
            // Letting go would now keep the menu open.
            if locksOpen, offset < layout.openLockThreshold, self.offset >= layout.openLockThreshold {
                return [.haptic(.open)]
            }
            return id != nil && id != highlightedID ? [.haptic(.selection)] : []
        case .dragEnded(let endOffset, let velocity, isDirect: true):
            self.offset = max(0, endOffset)
            if self.offset < PufferfishMetrics.revealThreshold {
                close()
            } else if locksOpen, self.offset >= layout.openLockThreshold
                || velocity >= PufferfishMetrics.flickOpenVelocity {
                return open()
            } else if let entry = selectable(hit(at: self.offset)) {
                return confirm(entry, highlightedID: entry.id)
            } else {
                close()
            }
            return []
        case .dragCancelled:
            close()
            return []
        default:
            return []
        }
    }

    private mutating func handleOpen(
        _ event: PufferfishInputEvent, highlightedID: PufferfishEntryID?
    ) -> [PufferfishMenuEffect] {
        switch event {
        case .itemTapped(let id):
            return selectable(id).map { confirm($0, highlightedID: highlightedID) } ?? []
        case .confirmSelection:
            return selectable(highlightedID).map { confirm($0, highlightedID: $0.id) } ?? []
        case .moveSelection(let direction):
            let id = neighbour(of: highlightedID, direction: direction)
            phase = .openLocked(highlightedID: id)
            return id != highlightedID ? [.haptic(.selection)] : []
        case .outsideTapped, .dismissRequested:
            close()
            return []
        case .dragChanged(let offset, isDirect: true) where offset <= -PufferfishMetrics.dismissDistance:
            close()
            return []
        default:
            return []
        }
    }

    private mutating func handleConfirming(
        _ event: PufferfishInputEvent, id: PufferfishEntryID, closesImmediately: Bool
    ) -> [PufferfishMenuEffect] {
        guard event == .confirmAnimationFinished else { return [] }
        if closesImmediately {
            phase = .idle
            offset = 0
        } else {
            close()
        }
        return [.performAction(id)]
    }

    private mutating func handleClosing(_ event: PufferfishInputEvent) -> [PufferfishMenuEffect] {
        switch event {
        case .dragBegan(startedAtTop: true): begin(startedAtTop: true)
        case .closeAnimationFinished: phase = .idle
        default: break
        }
        return []
    }

    // MARK: Transitions

    private mutating func begin(startedAtTop: Bool) {
        offset = 0
        phase = startedAtTop ? .pulling(offset: 0, highlightedID: nil) : .ignoringGesture
    }

    private mutating func open() -> [PufferfishMenuEffect] {
        offset = layout.height
        phase = .openLocked(highlightedID: nil)
        return [.haptic(.open)]
    }

    private mutating func confirm(
        _ entry: PufferfishEntryDescriptor, highlightedID: PufferfishEntryID?
    ) -> [PufferfishMenuEffect] {
        highlightWhenChosen = highlightedID
        phase = .confirming(id: entry.id, closesImmediately: entry.closesImmediately)
        return [.haptic(.confirm)]
    }

    private mutating func close() {
        phase = .closing(fromOffset: offset)
        offset = 0
    }

    // MARK: Entries

    /// Nothing is highlighted once letting go would keep the menu open instead.
    private func hit(at offset: CGFloat) -> PufferfishEntryID? {
        if locksOpen, offset >= layout.openLockThreshold { return nil }
        return layout.selectableID(at: offset)
    }

    private func selectable(_ id: PufferfishEntryID?) -> PufferfishEntryDescriptor? {
        layout.entries.first { $0.id == id && $0.isSelectable }
    }

    /// Stops at either end.
    private func neighbour(
        of id: PufferfishEntryID?, direction: PufferfishSelectionDirection
    ) -> PufferfishEntryID? {
        let ids = selectableEntries.map(\.id)
        guard let id, let index = ids.firstIndex(of: id) else {
            return direction == .down ? ids.first : ids.last
        }
        let next = direction == .down ? index + 1 : index - 1
        return ids.indices.contains(next) ? ids[next] : id
    }
}
