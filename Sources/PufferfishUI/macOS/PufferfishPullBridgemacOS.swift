#if os(macOS)
import SwiftUI

/// Turns scroll events and key presses over a view into menu events.
struct PufferfishPullBridge: NSViewRepresentable {
    let container: PufferfishContainerMode
    let isEnabled: Bool
    let isOpen: Bool
    let send: (PufferfishInputEvent) -> Void

    func makeNSView(context: Context) -> PufferfishPullBridgeView { PufferfishPullBridgeView() }

    func updateNSView(_ view: PufferfishPullBridgeView, context: Context) {
        view.container = container
        view.isEnabled = isEnabled
        view.isOpen = isOpen
        view.send = send
    }

    static func dismantleNSView(_ view: PufferfishPullBridgeView, coordinator: ()) {
        view.stopMonitoring()
    }
}

/// Watches events before they're delivered. A scroll view handles a whole gesture by itself once it has
/// seen the start of it, so that has to be kept from it.
final class PufferfishPullBridgeView: NSView {
    var container = PufferfishContainerMode.automatic
    var isEnabled = true
    var isOpen = false
    var send: (PufferfishInputEvent) -> Void = { _ in }

    private var monitor: Any?
    private var tracker = PufferfishScrollTracker()
    /// The start of a gesture that hasn't moved yet, in case it turns out to be the scroll view's.
    private var heldEvent: NSEvent?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopMonitoring()
        guard window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .keyDown]) { [weak self] event in
            self?.handles(event) == true ? nil : event
        }
    }

    func stopMonitoring() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    private func handles(_ event: NSEvent) -> Bool {
        guard isEnabled, event.window == window, !isHiddenOrHasHiddenAncestor else { return false }
        return event.type == .keyDown ? handlesKey(event) : handlesScroll(event)
    }

    // MARK: Keys

    private func handlesKey(_ event: NSEvent) -> Bool {
        guard isOpen, event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return false }
        switch event.specialKey {
        case .upArrow: send(.moveSelection(direction: .up))
        case .downArrow: send(.moveSelection(direction: .down))
        case .carriageReturn, .enter: send(.confirmSelection)
        default:
            switch event.charactersIgnoringModifiers {
            case " ": send(.confirmSelection)
            case "\u{1B}": send(.dismissRequested)
            default: return false
            }
        }
        return true
    }

    // MARK: Scrolling

    private func handlesScroll(_ event: NSEvent) -> Bool {
        if !bounds.contains(convert(event.locationInWindow, from: nil)) {
            // A gesture stays with the view it started in, even if the pointer leaves it.
            let isNew = !event.phase.isDisjoint(with: [.mayBegin, .began]) || !event.hasPreciseScrollingDeltas
            guard tracker.isTracking, !isNew else { return false }
        }
        let result = tracker.track(PufferfishScrollTracker.Sample(event), isOpen: isOpen) { isAtTop(under: event) }
        result.events.forEach(send)
        switch result.disposition {
        case .pass:
            heldEvent = nil
            return false
        case .hold:
            // Only the first one matters to the scroll view.
            heldEvent = heldEvent ?? event
            return true
        case .take:
            heldEvent = nil
            return true
        case .release:
            if let heldEvent { view(under: heldEvent)?.scrollWheel(with: heldEvent) }
            heldEvent = nil
            return false
        }
    }

    private func isAtTop(under event: NSEvent) -> Bool {
        if container == .static { return true }
        var scrollViews: [NSScrollView] = []
        var view = view(under: event)
        while let current = view {
            if let scrollView = current as? NSScrollView { scrollViews.append(scrollView) }
            view = current.superview
        }
        if scrollViews.isEmpty { return container == .automatic }
        return scrollViews.allSatisfy(\.isAtTop)
    }

    private func view(under event: NSEvent) -> NSView? {
        guard let content = window?.contentView else { return nil }
        return content.hitTest(content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow)
    }
}

private extension NSScrollView {
    var isAtTop: Bool {
        guard let documentView else { return true }
        let tolerance = PufferfishMetrics.topTolerance
        return documentView.isFlipped
            ? contentView.bounds.minY <= -contentInsets.top + tolerance
            : contentView.bounds.maxY >= documentView.frame.maxY + contentInsets.top - tolerance
    }
}

/// Picks the pulls out of a stream of scroll events.
struct PufferfishScrollTracker {
    struct Sample {
        var phase: NSEvent.Phase = []
        var momentumPhase: NSEvent.Phase = []
        var deltaX: CGFloat = 0
        /// Positive when the content would move down.
        var deltaY: CGFloat = 0
        /// False for a mouse's wheel.
        var isPrecise = true
        var timestamp: TimeInterval = 0
    }

    /// What becomes of the scroll event itself.
    enum Disposition {
        case pass
        /// Keep it, but be ready to release it.
        case hold
        case take
        /// Pass it on, after the one being held.
        case release
    }

    private enum Gesture {
        case none
        /// Started at the top, but hasn't moved.
        case undecided
        case pull
        /// The momentum of a pull may still be coming.
        case finishedPull
        /// Left to the scroll view.
        case scroll
    }

    /// How long before the end of a pull its velocity is measured.
    private static let velocityWindow: TimeInterval = 0.1

    private var gesture = Gesture.none
    private var offset: CGFloat = 0
    private var recent: [(time: TimeInterval, delta: CGFloat)] = []

    var isTracking: Bool {
        switch gesture {
        case .undecided, .pull, .finishedPull: true
        case .none, .scroll: false
        }
    }

    /// Drags left to the scroll view aren't reported as ignored, because it may not let us see their end.
    mutating func track(
        _ sample: Sample, isOpen: Bool, isAtTop: () -> Bool
    ) -> (events: [PufferfishInputEvent], disposition: Disposition) {
        guard sample.isPrecise else {
            // A wheel can't pull, but it can close the menu.
            return isOpen ? (sample.deltaY < 0 ? [.dismissRequested] : [], .take) : ([], .pass)
        }
        guard sample.momentumPhase.isEmpty else {
            let isOurs = gesture == .finishedPull
            if sample.momentumPhase.contains(.ended) || sample.momentumPhase.contains(.cancelled) { gesture = .none }
            return ([], isOurs || isOpen ? .take : .pass)
        }

        if sample.phase.contains(.mayBegin) {
            gesture = .none
            return ([], isOpen || isAtTop() ? .take : .pass)
        }
        if sample.phase.contains(.began) {
            gesture = .none
            offset = 0
            recent = []
            if isOpen { return begin(with: sample) }
            guard isAtTop() else {
                gesture = .scroll
                return ([], .pass)
            }
            return decide(sample)
        }

        switch gesture {
        case .undecided:
            if sample.phase.contains(.ended) || sample.phase.contains(.cancelled) {
                gesture = .none
                return ([], .take)
            }
            return decide(sample)
        case .pull:
            if sample.phase.contains(.cancelled) {
                gesture = .finishedPull
                return ([.dragCancelled], .take)
            }
            add(sample)
            if sample.phase.contains(.ended) {
                gesture = .finishedPull
                return ([.dragEnded(offset: offset, velocity: velocity, isDirect: true)], .take)
            }
            return ([.dragChanged(offset: offset, isDirect: true)], .take)
        case .none, .finishedPull, .scroll:
            return ([], isOpen ? .take : .pass)
        }
    }

    private mutating func decide(_ sample: Sample) -> (events: [PufferfishInputEvent], disposition: Disposition) {
        if sample.deltaX == 0, sample.deltaY == 0 {
            gesture = .undecided
            return ([], .hold)
        }
        if sample.deltaY > abs(sample.deltaX) { return begin(with: sample) }
        defer { gesture = .scroll }
        return ([], gesture == .undecided ? .release : .pass)
    }

    private mutating func begin(with sample: Sample) -> (events: [PufferfishInputEvent], disposition: Disposition) {
        gesture = .pull
        add(sample)
        return ([.dragBegan(startedAtTop: true), .dragChanged(offset: offset, isDirect: true)], .take)
    }

    private mutating func add(_ sample: Sample) {
        offset += sample.deltaY
        recent.append((sample.timestamp, sample.deltaY))
        recent.removeAll { $0.time < sample.timestamp - Self.velocityWindow }
    }

    private var velocity: CGFloat {
        recent.reduce(0) { $0 + $1.delta } / Self.velocityWindow
    }
}

private extension PufferfishScrollTracker.Sample {
    init(_ event: NSEvent) {
        self.init(
            phase: event.phase, momentumPhase: event.momentumPhase,
            deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY,
            isPrecise: event.hasPreciseScrollingDeltas, timestamp: event.timestamp
        )
    }
}
#endif
