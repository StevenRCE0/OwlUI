#if os(iOS)
import SwiftUI

extension GeometryProxy {
    /// The radius that makes this view's corners concentric with its container's, on one edge.
    ///
    /// `ConcentricRectangle` and `concentricCornerRadii` both limit a corner to half the view's
    /// height, which is less than a display's radius for anything as short as a bar or a row.
    /// Measuring a frame that reaches past the view gives the full radius.
    package func concentricRadius(_ edge: VerticalEdge) -> CGFloat {
        let y = edge == .top ? 0 : size.height - size.width
        guard let radii = concentricCornerRadii(in: CGRect(x: 0, y: y, width: size.width, height: size.width)) else {
            return 0
        }
        return switch edge {
        case .top: max(radii.topLeading, radii.topTrailing)
        case .bottom: max(radii.bottomLeading, radii.bottomTrailing)
        }
    }
}
#endif
