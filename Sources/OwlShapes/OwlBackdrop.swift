import SwiftUI

/// A rectangle along one edge of a screen, which reaches past its inner edge around two rounded corners,
/// so that what's left of the app has the same corners there as the container.
///
/// It's a single shape because separate ones show a seam when their edges fall between pixels.
package struct OwlBackdrop: Shape {
    private let edge: VerticalEdge
    private let cornerRadius: CGFloat

    /// - Parameter edge: The edge of the screen that the rectangle is on.
    package init(edge: VerticalEdge, cornerRadius: CGFloat) {
        self.edge = edge
        self.cornerRadius = cornerRadius
    }

    package nonisolated func path(in rect: CGRect) -> Path {
        let size = CGSize(width: rect.width, height: 2 * cornerRadius)
        let app: CGRect
        let corners: UnevenRoundedRectangle
        switch edge {
        case .top:
            app = CGRect(origin: CGPoint(x: rect.minX, y: rect.maxY), size: size)
            corners = UnevenRoundedRectangle(topLeadingRadius: cornerRadius, topTrailingRadius: cornerRadius)
        case .bottom:
            app = CGRect(origin: CGPoint(x: rect.minX, y: rect.minY - size.height), size: size)
            corners = UnevenRoundedRectangle(bottomLeadingRadius: cornerRadius, bottomTrailingRadius: cornerRadius)
        }
        return Path(rect.union(app)).subtracting(corners.path(in: app))
    }
}
