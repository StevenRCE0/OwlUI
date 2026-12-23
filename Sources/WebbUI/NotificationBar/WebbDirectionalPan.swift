#if os(iOS)
import SwiftUI

/// A pan that only begins when a finger moves mostly in one direction or along one axis, which leaves other
/// drags to the views around it. SwiftUI's `DragGesture` would block their scrolling.
struct WebbDirectionalPan: UIGestureRecognizerRepresentable {
    enum Direction {
        case up, down
        /// Up or down, with up as the positive direction.
        case vertical
        /// Left or right, with right as the positive direction.
        case horizontal
    }

    let direction: Direction
    var isEnabled = true
    /// Receives the distance moved in the direction, which is negative after moving back past the start.
    let onChanged: (_ translation: CGFloat) -> Void
    /// Receives where the drag would come to rest, or zero if it was cancelled.
    let onEnded: (_ projectedTranslation: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(direction: direction)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recogniser = UIPanGestureRecognizer()
        recogniser.maximumNumberOfTouches = 1
        recogniser.delegate = context.coordinator
        return recogniser
    }

    func updateUIGestureRecognizer(_ recogniser: UIPanGestureRecognizer, context: Context) {
        context.coordinator.direction = direction
        context.coordinator.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recogniser: UIPanGestureRecognizer, context: Context) {
        let translation = direction.distance(recogniser.translation(in: recogniser.view))
        switch recogniser.state {
        case .began, .changed: onChanged(translation)
        case .ended: onEnded(translation + direction.distance(recogniser.velocity(in: recogniser.view)) * 0.2)
        case .cancelled, .failed: onEnded(0)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var direction: Direction
        var isEnabled = true

        init(direction: Direction) {
            self.direction = direction
        }

        func gestureRecognizerShouldBegin(_ recogniser: UIGestureRecognizer) -> Bool {
            guard let pan = recogniser as? UIPanGestureRecognizer else { return true }
            // The translation is often still zero here. The velocity could be too, for touches that
            // the system held back near the display's edge and then delivered together.
            var motion = pan.velocity(in: pan.view)
            if motion == .zero { motion = pan.translation(in: pan.view) }
            let distance = direction.distance(motion)
            return switch direction {
            case .up, .down: isEnabled && distance > abs(motion.x)
            case .vertical: isEnabled && abs(distance) > abs(motion.x)
            case .horizontal: isEnabled && abs(distance) > abs(motion.y)
            }
        }

        /// Gives a vertical pan the first refusal of drags that a scroll view would also take.
        func gestureRecognizer(
            _ recogniser: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            direction != .horizontal && other is UIPanGestureRecognizer && other.view is UIScrollView
        }
    }
}

private extension WebbDirectionalPan.Direction {
    func distance(_ point: CGPoint) -> CGFloat {
        switch self {
        case .up, .vertical: -point.y
        case .down: point.y
        case .horizontal: point.x
        }
    }
}
#endif
