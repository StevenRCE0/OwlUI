import OwlShapes
import SwiftUI

/// The entries of a menu, from top to bottom.
struct PufferfishPullDownView: View {
    let entries: [PufferfishEntry]
    let layout: PufferfishMenuLayout
    let highlightedID: PufferfishEntryID?
    let confirmingID: PufferfishEntryID?
    let focus: PufferfishMenuFocus
    /// Nil unless the menu is being pulled.
    let pullOffset: CGFloat?
    let locksOpen: Bool
    /// Room for the status bar above the entries.
    let topInset: CGFloat
    /// The bottom of the menu, at this step of an animation.
    let edge: CGFloat
    /// Of the content below, or nil if the menu isn't concentric with the screen.
    let cornerRadius: CGFloat?
    let isOpen: Bool
    let isVisible: Bool
    let send: (PufferfishInputEvent) -> Void
    @Environment(\.pufferfishMenuTheme) private var theme
    @Environment(\.pufferfishMenuBackground.content) private var customBackground
    @Environment(\.pufferfishMenuColorScheme) private var customColorScheme
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var focusedID: PufferfishEntryID?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(zip(entries, layout.entries)), id: \.1.id) { entry, descriptor in
                Group {
                    switch entry {
                    case .item(let item): row(for: item)
                    case .label(let label): heading(for: label)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: descriptor.height)
                .animation(.pufferfishHighlight) {
                    $0.opacity(focus.includes(descriptor.id) ? 1 : PufferfishMetrics.dimmedOpacity)
                }
            }
        }
        .padding(.top, topInset)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(alignment: .top) { indicator }
        .clipShape(PufferfishRevealShape(height: edge))
        .contentShape(PufferfishRevealShape(height: edge))
        .background(alignment: .top) { background }
        .overlay(alignment: .top) {
            if cornerRadius == nil, theme != .minimal {
                PufferfishShadow()
                    .opacity(min(1, edge / PufferfishMetrics.shadowHeight))
                    .offset(y: edge)
            }
        }
        .overlay(alignment: .top) {
            if cornerRadius == nil, theme == .minimal, isVisible {
                // Shows where the menu ends while its line is further up.
                Rectangle()
                    .fill(.separator)
                    .frame(height: PufferfishMetrics.thinLineHeight)
                    .offset(y: edge - PufferfishMetrics.thinLineHeight)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .environment(\.colorScheme, menuColorScheme)
        .allowsHitTesting(isOpen)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { send(.dismissRequested) }
        .accessibilityHidden(!isOpen)
        .onChange(of: isOpen) {
            focusedID = isOpen ? layout.entries.first(where: \.isSelectable)?.id : nil
        }
    }

    private var indicator: some View {
        ZStack(alignment: .top) {
            // Once it's gone, it fades where it was, and the next one appears where it belongs.
            if let anchor = theme.indicatorAnchor, let target = indicatorTarget(anchor: anchor) {
                let selected = entries.lazy.compactMap(\.item).first { $0.id == highlightedID }
                PufferfishIndicator(
                    theme: theme,
                    style: selected?.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint),
                    isSelecting: selected != nil
                )
                .modifier(PufferfishFlash(isFlashing: selected != nil && confirmingID == highlightedID))
                .opacity(pullOffset.map { layout.indicatorOpacity(at: $0, locksOpen: locksOpen) } ?? 1)
                .modifier(PufferfishIndicatorPosition(target: target, edge: edge))
                // A pull places it by itself.
                .animation(.pufferfishLight, value: pullOffset == nil ? highlightedID : nil)
                .animation(.pufferfishLight, value: pullOffset == nil)
                .transition(.opacity)
            }
        }
        .animation(.pufferfishHighlight, value: pullOffset != nil || highlightedID != nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Nil if there's nothing to indicate.
    private func indicatorTarget(anchor: CGFloat) -> CGFloat? {
        if let pullOffset {
            let position = layout.indicatorPosition(at: pullOffset, anchor: anchor)
            // The edge is this much further because of the status bar.
            return position + PufferfishMenuLayout.edge(revealing: pullOffset, below: topInset) - pullOffset
        }
        return layout.range(of: highlightedID).map {
            topInset + $0.lowerBound + anchor * ($0.upperBound - $0.lowerBound)
        }
    }

    @ViewBuilder private var background: some View {
        if let cornerRadius {
            // Its corners would show at rest, where a screen's own aren't rounded.
            if isVisible {
                let backdrop = OwlBackdrop(edge: .top, cornerRadius: cornerRadius)
                if customBackground == nil {
                    backdrop.fill(.black).frame(height: max(0, edge))
                } else {
                    // Has to reach around the corners, which are below the edge.
                    fullBackground(extraHeight: 2 * cornerRadius)
                        .mask(alignment: .top) { backdrop.frame(height: max(0, edge)) }
                }
            }
        } else if customBackground == nil {
            Rectangle().fill(.background).clipShape(PufferfishRevealShape(height: edge))
        } else {
            fullBackground(extraHeight: 0).clipShape(PufferfishRevealShape(height: edge))
        }
    }

    /// As large as the open menu, so that it doesn't move or stretch until it's pulled further than that.
    private func fullBackground(extraHeight: CGFloat) -> some View {
        Color.clear
            .frame(height: max(edge, PufferfishMenuLayout.edge(revealing: layout.height, below: topInset)) + extraHeight)
            .overlay { customBackground?() }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var menuColorScheme: ColorScheme {
        customColorScheme ?? (cornerRadius != nil && customBackground == nil ? .dark : colorScheme)
    }

    private func row(for item: PufferfishMenuItem) -> some View {
        Button { send(.itemTapped(id: item.id)) } label: {
            PufferfishLabel(content: item.label)
                .font(.title3)
                .foregroundStyle(item.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                // When it was tapped, there's no light or block to do it.
                .modifier(PufferfishFlash(isFlashing: item.id == confirmingID && item.id != highlightedID))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if case .block(let shape) = theme {
                        PufferfishBlock(
                            shape: shape,
                            style: item.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint),
                            isVisible: item.id == highlightedID
                        )
                        .modifier(PufferfishFlash(isFlashing: item.id == confirmingID && item.id == highlightedID))
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(PufferfishRowButtonStyle())
        .disabled(!item.isEnabled)
        .accessibilityFocused($focusedID, equals: item.id)
        .opacity(item.isEnabled ? 1 : 0.4)
    }

    private func heading(for label: PufferfishMenuLabel) -> some View {
        PufferfishLabel(content: label.label)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct PufferfishLabel: View {
    let content: PufferfishLabelContent

    var body: some View {
        Group {
            switch content {
            case .text(let title): Text(title)
            case .systemImage(let title, let systemImage): Label(title, systemImage: systemImage)
            case .image(let title, let image): Label(title, image: image)
            }
        }
        .labelStyle(.titleAndIcon)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal)
    }
}

/// Tells its content where the menu's edge is at every step of an animation.
struct PufferfishEdgeReader<Content: View>: View, Animatable {
    var edge: CGFloat
    @ViewBuilder let content: (CGFloat) -> Content

    nonisolated var animatableData: CGFloat {
        get { edge }
        set { edge = newValue }
    }

    var body: some View { content(edge) }
}

/// What the menu casts on the content below: deepest in the middle, and curving away to the sides.
private struct PufferfishShadow: View {
    var body: some View {
        EllipticalGradient(
            colors: [.black.opacity(0.35), .black.opacity(0.12), .clear],
            center: .top, startRadiusFraction: 0, endRadiusFraction: 0.5
        )
        // The gradient takes up half of its height.
        .frame(height: 2 * PufferfishMetrics.shadowHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PufferfishRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// The top part of a menu. As a shape, it can take a height from a spring that overshoots to below zero.
private struct PufferfishRevealShape: Shape {
    let height: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: max(0, height)))
    }
}
