import SwiftUI

/// What's at the top of the screen while a pull-down menu is closed.
///
/// People can tap it to open the menu, except where it's behind the status bar. The menu covers it on its way down.
public struct PufferfishMenuIndicator {
    enum Kind {
        case automatic
        case glow(thickness: CGFloat, spread: CGFloat)
        case line(thickness: CGFloat)
        case hidden
        case custom(@MainActor () -> AnyView)
    }

    let kind: Kind

    /// A line in the minimal theme, and a glow in the others.
    public static var automatic: Self { Self(kind: .automatic) }

    /// A line with light below it, which fades towards the sides.
    public static func glow(thickness: CGFloat = 2, spread: CGFloat = 14) -> Self {
        Self(kind: .glow(thickness: thickness, spread: spread))
    }

    /// A line across the whole width.
    public static func line(thickness: CGFloat = 1) -> Self {
        Self(kind: .line(thickness: thickness))
    }

    /// Nothing to see. The menu can still be pulled, and opened with VoiceOver.
    public static var hidden: Self { Self(kind: .hidden) }

    /// Your own view, at the very top of the screen. On an iPhone, the middle of that can be behind the camera.
    public static func custom(@ViewBuilder _ content: @escaping @MainActor () -> some View) -> Self {
        Self(kind: .custom { AnyView(content()) })
    }
}

extension View {
    /// Sets what's at the top of the screen while the pull-down menus in this view are closed.
    ///
    /// Apply it after `pufferfishPullDownMenu(isBusy:allowsLockOpen:container:content:)`, or further out,
    /// for every menu in there.
    ///
    /// - Parameter tint: The colour of a glow or line. Without one, it's the view's tint, or red in the
    ///   minimal theme.
    public func pufferfishMenuIndicator(_ indicator: PufferfishMenuIndicator, tint: Color? = nil) -> some View {
        environment(\.pufferfishMenuIndicator, indicator)
            .environment(\.pufferfishMenuIndicatorTint, tint)
    }
}

extension EnvironmentValues {
    @Entry var pufferfishMenuIndicator = PufferfishMenuIndicator.automatic
    @Entry var pufferfishMenuIndicatorTint: Color?
}

/// The button that a closed menu can be opened with. It hangs from the top of the screen.
struct PufferfishHint: View {
    let isBusy: Bool
    /// The status bar keeps taps on itself, to scroll to the top. Taps right below it open the menu.
    let topInset: CGFloat
    /// Of the screen, or nil if the menu isn't concentric with that.
    let cornerRadius: CGFloat?
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.pufferfishMenuTheme) private var theme
    @Environment(\.pufferfishMenuIndicator) private var indicator
    @Environment(\.pufferfishMenuIndicatorTint) private var tint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            content
                .phaseAnimator(isBusy && !reduceMotion ? [1, 0.3] : [1]) { content, brightness in
                    content.opacity(brightness)
                } animation: { _ in
                    .easeInOut(duration: PufferfishMetrics.busyPulse / 2)
                }
                .frame(maxWidth: .infinity)
                .frame(height: topInset + PufferfishMetrics.hintHeight, alignment: .top)
                .mask(alignment: .top) { screen }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        #if os(macOS)
        .pointerStyle(.link)
        .onHover { isHovered = $0 }
        #endif
        .accessibilityLabel("Open Menu")
        .accessibilityValue(isBusy ? Text("Busy") : Text(verbatim: ""))
    }

    @ViewBuilder private var content: some View {
        switch indicator.kind {
        case .automatic where theme == .minimal: line(thickness: PufferfishMetrics.thinLineHeight)
        case .automatic: glow(thickness: PufferfishMetrics.hintLineHeight, spread: PufferfishMetrics.hintGlowHeight)
        case .glow(let thickness, let spread): glow(thickness: thickness, spread: spread)
        case .line(let thickness): line(thickness: thickness)
        case .hidden: Color.clear
        case .custom(let content): content()
        }
    }

    private func line(thickness: CGFloat) -> some View {
        Rectangle().fill(style).frame(height: thickness)
            .modifier(dimming)
    }

    private func glow(thickness: CGFloat, spread: CGFloat) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(style).frame(height: thickness)
            Rectangle().fill(style)
                .mask { LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom) }
                .frame(height: spread)
        }
        .mask { PufferfishSideFade() }
        .modifier(dimming)
    }

    private var dimming: PufferfishDimming {
        PufferfishDimming(opacity: isBusy ? 1 : isHovered ? 0.9 : 0.6)
    }

    private var style: AnyShapeStyle {
        if let tint { AnyShapeStyle(tint) } else if theme == .minimal { AnyShapeStyle(.red) } else { AnyShapeStyle(.tint) }
    }

    /// The top of the screen. It's taller than any corner or glow.
    private var screen: some View {
        UnevenRoundedRectangle(topLeadingRadius: cornerRadius ?? 0, topTrailingRadius: cornerRadius ?? 0)
            .frame(height: 1000)
    }
}

private struct PufferfishDimming: ViewModifier {
    let opacity: Double

    func body(content: Content) -> some View {
        content.opacity(opacity).animation(.pufferfishHighlight, value: opacity)
    }
}
