import CoreGraphics

/// Follows a row being dragged sideways, to tell when letting go would throw it away.
struct WebbThrow: Equatable {
    /// Goes up once each time a row passes the threshold.
    private(set) var passes = 0
    private var isPast = false

    mutating func drag(to offset: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        let threshold = width * WebbMetrics.throwThreshold
        if abs(offset) > threshold {
            if !isPast { passes += 1 }
            isPast = true
        } else if abs(offset) < threshold * WebbMetrics.throwRearm {
            isPast = false
        }
    }

    /// A flick is let go of before the threshold, and passes it on its way out.
    mutating func release(isThrown: Bool) {
        if isThrown, !isPast { passes += 1 }
        isPast = false
    }
}
