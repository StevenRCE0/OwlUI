import SwiftUI

/// What's above the content that a menu gets drawn over, from the top of the screen.
struct PufferfishCoveredArea: Equatable, Sendable {
    /// Kept clear of entries, for the status bar.
    var topInset: CGFloat = 0
    /// The distance to the content.
    var height: CGFloat = 0
    /// Whether there's a toolbar in between, which only a view outside of its stack can cover.
    var hasToolbar = false
}

/// Runs the state machine for a view: animates its changes, times its phases, and carries out its effects.
@MainActor @Observable
final class PufferfishMenuModel {
    private(set) var state = PufferfishMenuState()
    #if os(iOS)
    /// Nil until the content is on screen.
    var covered: PufferfishCoveredArea?
    #else
    let covered: PufferfishCoveredArea? = PufferfishCoveredArea()
    #endif
    @ObservationIgnored var reducesMotion = false

    /// Taken when the item was chosen, as it could be gone once it has flashed.
    @ObservationIgnored private var chosenItem: PufferfishMenuItem?
    /// Ends the current phase, if that happens on its own.
    @ObservationIgnored private var timer: Task<Void, Never>?
    /// Whether the current drag interrupted the menu as it was closing.
    @ObservationIgnored private var isCatchingUp = false

    var revealedHeight: CGFloat { state.layout.revealedHeight(at: state.offset) }

    /// How far the menu is being pulled, or nil if it isn't.
    var pullOffset: CGFloat? {
        if case .pulling(let offset, _) = state.phase { offset } else { nil }
    }

    var topInset: CGFloat { covered?.topInset ?? 0 }

    var isVisible: Bool {
        switch state.phase {
        case .idle, .ignoringGesture: false
        case .pulling, .openLocked, .confirming, .closing: true
        }
    }

    var isOpen: Bool {
        if case .openLocked = state.phase { true } else { false }
    }

    /// The item that was chosen, while it flashes.
    var confirmingID: PufferfishEntryID? {
        if case .confirming(let id, _) = state.phase { id } else { nil }
    }

    func update(_ entries: [PufferfishEntryDescriptor], allowsLockOpen: Bool) {
        state.allowsLockOpen = allowsLockOpen
        state.updateEntries(entries)
    }

    func reset() {
        state.reset()
        if state.phase == .idle { timer?.cancel() }
    }

    func send(_ event: PufferfishInputEvent, entries: [PufferfishEntry]) {
        var next = state
        let effects = next.handle(event)
        let previous = state.phase
        if next != state {
            withAnimation(animation(from: previous, to: next.phase)) { state = next }
        }
        if next.phase != previous { startTimer(for: next.phase, entries: entries) }

        for effect in effects {
            switch effect {
            case .haptic(let haptic):
                PufferfishHaptics.play(haptic)
            case .performAction:
                let item = chosenItem
                chosenItem = nil
                item?.action()
            }
        }
    }

    private func startTimer(for phase: PufferfishMenuPhase, entries: [PufferfishEntry]) {
        timer?.cancel()
        let end: PufferfishInputEvent
        let duration: Duration
        switch phase {
        case .confirming(let id, _):
            chosenItem = entries.lazy.compactMap(\.item).first { $0.id == id }
            end = .confirmAnimationFinished
            duration = reducesMotion ? PufferfishMetrics.reducedConfirmFlash : PufferfishMetrics.confirmFlash
        case .closing:
            end = .closeAnimationFinished
            duration = reducesMotion ? .zero : PufferfishMetrics.close
        case .idle, .ignoringGesture, .pulling, .openLocked:
            return
        }
        timer = Task {
            try? await Task.sleep(for: duration)
            if !Task.isCancelled { send(end, entries: entries) }
        }
    }

    private func animation(from previous: PufferfishMenuPhase, to next: PufferfishMenuPhase) -> Animation? {
        if reducesMotion { return nil }
        switch (previous, next) {
        case (.closing, .pulling):
            isCatchingUp = true
            return .pufferfishCatchUp
        case (.pulling, .pulling):
            return isCatchingUp ? .pufferfishCatchUp : nil
        case (_, .pulling):
            isCatchingUp = false
            return nil
        case (_, .openLocked), (_, .closing):
            return .pufferfishSpring
        default:
            return nil
        }
    }
}
