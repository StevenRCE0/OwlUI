import SwiftUI

/// What goes from the top of the menu to its selected item. It's behind the items' text.
struct PufferfishIndicator: View {
    let theme: PufferfishMenuTheme
    let style: AnyShapeStyle
    let isSelecting: Bool

    var body: some View {
        switch theme {
        case .edgeLight: PufferfishEdgeLight(style: style, isSelecting: isSelecting)
        case .centreLight: PufferfishCentreLight(style: style, isSelecting: isSelecting)
        case .block: EmptyView()
        case .minimal: PufferfishThinLine()
        }
    }
}

extension PufferfishMenuTheme {
    /// Where in an item the indicator stops, from 0 at the top to 1 at the bottom.
    /// Nil without one, since blocks don't move.
    var indicatorAnchor: CGFloat? {
        switch self {
        case .edgeLight: 1
        case .centreLight, .minimal: 0.5
        case .block: nil
        }
    }
}

/// Puts an indicator at its target, or at the menu's edge while that hasn't got there.
///
/// Only the target is animated here. The edge moves by itself, with the finger or a spring.
struct PufferfishIndicatorPosition: ViewModifier, Animatable {
    var target: CGFloat
    let edge: CGFloat

    nonisolated var animatableData: CGFloat {
        get { target }
        set { target = newValue }
    }

    func body(content: Content) -> some View {
        content
            // Or else a light that's fading in or out would trail behind its mask, and be gone for a moment.
            .geometryGroup()
            .offset(y: min(target, edge))
    }
}

/// A line with a glow above it while there's a selection.
private struct PufferfishEdgeLight: View {
    let style: AnyShapeStyle
    let isSelecting: Bool
    @ScaledMetric(relativeTo: .title3) private var glowHeight = PufferfishMetrics.itemHeight

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(style)
                .mask { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom) }
                .opacity(isSelecting ? 0.4 : 0)
                .animation(.pufferfishHighlight, value: isSelecting)
                .frame(height: glowHeight)
            Rectangle()
                .fill(style)
                .frame(height: PufferfishMetrics.hintLineHeight)
        }
        .mask { PufferfishSideFade() }
        // Hangs from its bottom, which is what gets positioned.
        .frame(height: 0, alignment: .bottom)
    }
}

/// A line with a glow on both sides of it while there's a selection.
private struct PufferfishCentreLight: View {
    let style: AnyShapeStyle
    let isSelecting: Bool
    @ScaledMetric(relativeTo: .title3) private var glowHeight = PufferfishMetrics.itemHeight

    var body: some View {
        Rectangle()
            .fill(style)
            .frame(height: PufferfishMetrics.hintLineHeight)
            // Softer behind text, which it would cross out otherwise.
            .opacity(isSelecting ? 0.5 : 1)
            .animation(.pufferfishHighlight, value: isSelecting)
            .background {
                Rectangle()
                    .fill(style)
                    .mask {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0), .init(color: .black.opacity(0.35), location: 0.3),
                                .init(color: .black, location: 0.5),
                                .init(color: .black.opacity(0.35), location: 0.7), .init(color: .clear, location: 1),
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                    }
                    .opacity(isSelecting ? 0.7 : 0)
                    .animation(.pufferfishHighlight, value: isSelecting)
                    .frame(height: glowHeight)
            }
            .mask { PufferfishSideFade().frame(height: glowHeight) }
            .frame(height: 0, alignment: .bottom)
    }
}

private struct PufferfishThinLine: View {
    var body: some View {
        Rectangle()
            .fill(.red)
            .frame(height: PufferfishMetrics.thinLineHeight)
            .frame(height: 0, alignment: .bottom)
    }
}

/// The block behind an item. It fades in place.
struct PufferfishBlock: View {
    let shape: PufferfishSelectionShape
    let style: AnyShapeStyle
    let isVisible: Bool

    var body: some View {
        block
            .opacity(isVisible ? 0.3 : 0)
            .animation(.pufferfishHighlight, value: isVisible)
    }

    @ViewBuilder private var block: some View {
        switch shape {
        case .capsule(let horizontalPadding, let verticalPadding):
            Capsule().fill(style)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
        case .roundedRectangle(let cornerRadius, let horizontalPadding, let verticalPadding):
            RoundedRectangle(cornerRadius: cornerRadius).fill(style)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
        }
    }
}

/// Light is brightest in the middle, and gone before the rounded corners of a screen.
struct PufferfishSideFade: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.25),
                .init(color: .black, location: 0.75), .init(color: .clear, location: 1),
            ],
            startPoint: .leading, endPoint: .trailing
        )
    }
}

/// Blinks what was chosen.
struct PufferfishFlash: ViewModifier {
    let isFlashing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.keyframeAnimator(
            initialValue: 1.0, trigger: isFlashing
        ) { [isSteady = reduceMotion || !isFlashing] content, brightness in
            content.opacity(isSteady ? 1 : brightness)
        } keyframes: { _ in
            let step = PufferfishMetrics.confirmFlash / .seconds(1) / 4
            CubicKeyframe(0.15, duration: step)
            CubicKeyframe(1, duration: step)
            CubicKeyframe(0.15, duration: step)
            CubicKeyframe(1, duration: step)
        }
    }
}
