import SwiftUI

/// What the notification bar feels like. Leave one out by setting it to `nil`.
public struct WebbNotificationHaptics: Sendable, Equatable {
    /// When a finger comes down on the bar, whether it goes on to tap, hold or drag.
    public var press: SensoryFeedback?
    /// When the finger lets go and the bar opens. A drag that falls back is silent.
    public var release: SensoryFeedback?
    /// When a row has been dragged far enough to be dismissed, or is flicked away before that.
    public var dismiss: SensoryFeedback?

    public init(
        press: SensoryFeedback? = .impact(flexibility: .soft, intensity: 0.7),
        release: SensoryFeedback? = .impact(weight: .light),
        dismiss: SensoryFeedback? = .impact(flexibility: .rigid)
    ) {
        self.press = press
        self.release = release
        self.dismiss = dismiss
    }

    public static let standard = Self()
    public static let none = Self(press: nil, release: nil, dismiss: nil)
}
