import SwiftUI

/// Taken from Open webOS's `luna-sysmgr`, except where noted.
enum WebbMetrics {
    static let rowHeight: CGFloat = 48
    static let maximumVisibleRows: CGFloat = 5.5
    /// Share of a row's width it must be dragged before letting go throws it away.
    static let throwThreshold: CGFloat = 0.25
    /// Not in webOS. Share of the threshold a row must return to before passing it counts again.
    static let throwRearm: CGFloat = 0.8

    /// Not in webOS, whose rows touched the display's edge and were 4 apart.
    static let margin: CGFloat = 30
    static let minimumMargin: CGFloat = 16
    static let rowSpacing: CGFloat = 8
    /// Not in webOS, which didn't group. Added to the row spacing around an unfolded group.
    static let groupSpacing: CGFloat = 12
    /// Not in webOS. How far each card of a stack reaches above the one in front, and is inset from it.
    static let stackOffset: CGFloat = 7
    static let stackInset: CGFloat = 14
    static let maximumStackDepth = 2
    /// Not in webOS. How much of the app stays in view above the dashboard.
    static let minimumContentHeight: CGFloat = 60
    /// Not in webOS. How far the bar can be pulled beyond its expanded height.
    static let maximumOvershoot: CGFloat = minimumContentHeight
    /// Not in webOS, where each app drew its own row.
    static let rowInset: CGFloat = 18
    static let rowIconSize: CGFloat = 28
    static let actionSize: CGFloat = 44
    static let minimumActionInset: CGFloat = 6
    static let actionSpacing: CGFloat = 8
    /// webOS used 24, with the icons at the same size.
    static let barHeight: CGFloat = 32
    static let barIconSize: CGFloat = 18
    /// Not in webOS. The gap between the bar's contents and the container's edge.
    static let barInset: CGFloat = 18
    /// Not in webOS. Makes the bar tall enough for its centred contents to clear the home indicator.
    static let homeIndicatorClearance: CGFloat = 16
    /// Not in webOS. How far up the bar goes before the collapsed state is gone. The dashboard takes all the way to appear.
    static let fadeDistance: CGFloat = 24

    /// How long a banner stays when another is waiting. webOS used 2 seconds.
    static let shortBanner: Duration = .seconds(1)
    static let longBanner: Duration = .seconds(5)
    /// Not in webOS. How long after a tap expands the bar a second one counts as a double tap.
    static let doubleTap: Duration = .milliseconds(500)
}

extension Animation {
    private static func easeOutCubic(_ duration: TimeInterval) -> Animation {
        .timingCurve(0.215, 0.61, 0.355, 1, duration: duration)
    }

    /// The bar arriving and leaving, expanding and collapsing.
    static let webbSpace = easeOutCubic(0.4)
    /// The bar expanding when it's let go of.
    static let webbSpring = Animation.spring(duration: 0.45, bounce: 0.45)
    static let webbFade = easeOutCubic(0.15)
    /// webOS took a second.
    static let webbBanner = Animation.snappy(duration: 0.3)
    static let webbSnap = easeOutCubic(0.2)
    static let webbReplace = Animation.smooth(duration: 0.35)
    static let webbThrow = Animation.linear(duration: 0.2)
}
