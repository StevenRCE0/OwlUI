#if os(iOS)
import SwiftUI

extension GeometryProxy {
    /// The radius that makes this view's bottom corners concentric with its container's.
    ///
    /// `ConcentricRectangle` and `concentricCornerRadii` both limit a corner to half the view's
    /// height, which is less than a display's radius for anything as short as the bar or a row.
    /// Measuring a frame that reaches up past the view gives the full radius.
    var concentricBottomRadius: CGFloat {
        let frame = CGRect(x: 0, y: size.height - size.width, width: size.width, height: size.width)
        guard let radii = concentricCornerRadii(in: frame) else { return 0 }
        return max(radii.bottomLeading, radii.bottomTrailing)
    }
}
#endif
