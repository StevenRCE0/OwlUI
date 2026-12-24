#if os(iOS)
import SwiftUI

/// A vertical pan that takes over from scroll views, if it started while they were at their top.
///
/// It only ever follows a finger, so there's no momentum to report.
struct PufferfishPullGesture: UIGestureRecognizerRepresentable {
    let container: PufferfishContainerMode
    let isEnabled: Bool
    let isOpen: Bool
    let send: (PufferfishInputEvent) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(container: container)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recogniser = UIPanGestureRecognizer()
        recogniser.maximumNumberOfTouches = 1
        recogniser.delegate = context.coordinator
        return recogniser
    }

    func updateUIGestureRecognizer(_ recogniser: UIPanGestureRecognizer, context: Context) {
        context.coordinator.container = container
        context.coordinator.isOpen = isOpen
        // Not while the pan is active, which would cancel it.
        if recogniser.isEnabled != isEnabled { recogniser.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ recogniser: UIPanGestureRecognizer, context: Context) {
        switch recogniser.state {
        case .began:
            // Leaves out what it took to recognise the pan, so the menu doesn't jump.
            recogniser.setTranslation(.zero, in: recogniser.view)
            send(.dragBegan(startedAtTop: context.coordinator.startedAtTop))
        case .changed:
            send(.dragChanged(offset: recogniser.translation(in: recogniser.view).y, isDirect: true))
        case .ended:
            send(.dragEnded(
                offset: recogniser.translation(in: recogniser.view).y,
                velocity: recogniser.velocity(in: recogniser.view).y,
                isDirect: true
            ))
        case .cancelled, .failed:
            send(.dragCancelled)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var container: PufferfishContainerMode
        var isOpen = false
        /// Settled when the finger comes down, so a list that arrives at its top later doesn't count.
        private(set) var startedAtTop = false

        init(container: PufferfishContainerMode) {
            self.container = container
        }

        func gestureRecognizer(_ recogniser: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            startedAtTop = isOpen || isAtTop(from: touch.view, to: recogniser.view)
            return startedAtTop
        }

        func gestureRecognizerShouldBegin(_ recogniser: UIGestureRecognizer) -> Bool {
            guard let pan = recogniser as? UIPanGestureRecognizer else { return true }
            // The velocity can be zero for touches that the system held back and then delivered together.
            var motion = pan.velocity(in: pan.view)
            if motion == .zero { motion = pan.translation(in: pan.view) }
            return (isOpen ? abs(motion.y) : motion.y) > abs(motion.x)
        }

        /// Gives this pan the first refusal of drags that would scroll the content, or move what it's in, like a sheet.
        func gestureRecognizer(
            _ recogniser: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            guard other is UIPanGestureRecognizer, let otherView = other.view else { return false }
            return otherView is UIScrollView || recogniser.view?.isDescendant(of: otherView) == true
        }

        /// Whether every scroll view around the touch is at its top.
        private func isAtTop(from touched: UIView?, to host: UIView?) -> Bool {
            if container == .static { return true }
            var scrollViews: [UIScrollView] = []
            var view = touched
            while let current = view {
                if let scrollView = current as? UIScrollView { scrollViews.append(scrollView) }
                view = current == host ? nil : current.superview
            }
            if scrollViews.isEmpty { return container == .automatic }
            return scrollViews.allSatisfy {
                $0.contentOffset.y <= -$0.adjustedContentInset.top + PufferfishMetrics.topTolerance
            }
        }
    }
}
#endif
