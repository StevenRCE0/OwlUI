#if os(iOS)
import OwlShapes
import SwiftUI

extension View {
    /// Adds the webOS notification bar to the bottom of this view.
    ///
    /// Apply it to your app's root view. The bar is absent while there are no notifications.
    /// Collapsed, it takes its height from this view's bottom safe area. Expanded, it covers
    /// this view without changing its layout. Tapping or dragging moves between the two, and
    /// double-tapping opens the notification at the bottom. The keyboard covers the bar, and moves
    /// only this view's content.
    ///
    /// The bar's corners nest inside the display's, or inside the nearest `containerShape(_:)`.
    ///
    /// The centre is also placed in the environment, so descendants can post to it.
    ///
    /// - Parameter haptics: What opening the bar and dismissing a row feel like, or ``WebbNotificationHaptics/none``.
    public func webbNotificationBar(
        _ centre: WebbNotificationCentre, haptics: WebbNotificationHaptics = .standard
    ) -> some View {
        modifier(WebbNotificationBarModifier(centre: centre, haptics: haptics))
    }
}

private struct WebbNotificationBarModifier: ViewModifier {
    let centre: WebbNotificationCentre
    let haptics: WebbNotificationHaptics

    /// The bottom corner radius of the display, window, or other container.
    @State private var containerRadius: CGFloat = 0
    /// The same for the bar itself, which is further from the container's corners when there are
    /// horizontal safe area insets.
    @State private var barRadius: CGFloat = 0
    /// From the top safe area to the bottom of the bar.
    @State private var availableHeight = CGFloat.infinity
    /// The home indicator's inset, or zero without one.
    @State private var displayInset: CGFloat = 0
    /// The same, or the keyboard's inset while that's larger.
    @State private var contentInset: CGFloat = 0
    /// How far up the bar has been dragged from its current state.
    @State private var lift: CGFloat = 0
    @State private var isScrolledToTop = false
    /// Whether the bar is expanding because it was let go of, rather than tapped.
    @State private var springsOpen = false
    /// Set just after a tap expanded the bar.
    @State private var awaitsSecondTap = false
    /// Whether the finger that's on the bar has been felt. A quick drag starts before the button is pressed.
    @State private var hasPressed = false
    @State private var presses = 0
    @State private var releases = 0
    /// Heights of custom rows, known once they've been on screen.
    @State private var contentHeights: [WebbNotification.ID: CGFloat] = [:]
    @ScaledMetric(relativeTo: .callout) private var barHeight = WebbMetrics.barHeight
    @ScaledMetric(relativeTo: .callout) private var rowHeight = WebbMetrics.rowHeight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // Only what the bar covers beyond the keyboard or home indicator.
                Color.clear
                    .frame(height: centre.presentation == .empty ? 0 : max(0, layout.collapsedHeight - contentInset))
            }
            .overlay {
                if centre.presentation == .expanded {
                    // Gone at once, so it doesn't catch taps on the content while the bar collapses.
                    collapseArea.transition(.identity)
                }
            }
            .overlay {
                if centre.presentation != .empty {
                    notificationView
                        // Reach down over the home indicator.
                        .padding(.bottom, -displayInset)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .ignoresSafeArea(.keyboard)
                        .transition(transition)
                }
            }
            .background { geometryReaders }
            .animation(isExpanded && springsOpen && !reduceMotion ? .webbSpring : .webbSpace, value: centre.presentation)
            .animation(.webbSpace, value: centre.items.map(\.placement))
            .onChange(of: centre.presentation) {
                lift = 0
                isScrolledToTop = false
                if !isExpanded {
                    springsOpen = false
                    awaitsSecondTap = false
                }
            }
            .task(id: awaitsSecondTap) {
                guard awaitsSecondTap else { return }
                try? await Task.sleep(for: WebbMetrics.doubleTap)
                if !Task.isCancelled { awaitsSecondTap = false }
            }
            .onChange(of: centre.notifications.map(\.id)) { _, ids in
                contentHeights = contentHeights.filter { ids.contains($0.key) }
            }
            .sensoryFeedback(trigger: presses) { _, _ in haptics.press }
            .sensoryFeedback(trigger: releases) { _, _ in haptics.release }
            .environment(centre)
    }

    private var isExpanded: Bool { centre.presentation == .expanded }

    private var notificationView: some View {
        let layout = layout
        let height = layout.height(isExpanded: isExpanded, lift: lift)
        let distance = layout.expandedHeight - layout.collapsedHeight
        let rise = height - layout.collapsedHeight

        // Both states hang from the top edge, so they move with the finger that drags it.
        return ZStack(alignment: .top) {
            if rise > 0 {
                WebbExpandedDashboard(
                    centre: centre,
                    layout: layout,
                    dismissHaptic: haptics.dismiss,
                    isScrolledToTop: $isScrolledToTop,
                    contentHeights: $contentHeights
                )
                // Moves and fades with the height. So does the transition, which runs along with its animation.
                .opacity(min(1, rise / max(1, distance)))
                .transition(reduceMotion ? .opacity : .offset(y: rise).combined(with: .opacity))
            }
            if rise < WebbMetrics.fadeDistance {
                WebbCollapsedBar(centre: centre, height: layout.collapsedHeight, cornerRadius: barRadius, press: press) {
                    open()
                    centre.expand()
                    awaitsSecondTap = true
                }
                .opacity(1 - rise / WebbMetrics.fadeDistance)
                .transition(.asymmetric(
                    // Once the dashboard is nearly gone.
                    insertion: .opacity.animation(.webbFade.delay(0.2)),
                    removal: .opacity.animation(.webbFade)
                ))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipped()
        .overlay(alignment: .bottom) {
            if awaitsSecondTap { secondTapArea.transition(.identity) }
        }
        .contentShape(.rect)
        .gesture(drag)
        .background { backdrop }
        .environment(\.colorScheme, .dark)
    }

    /// Covers where the bar was, so a double tap opens the bottom row wherever on the bar it lands,
    /// instead of hitting whatever has just appeared there.
    private var secondTapArea: some View {
        Color.clear
            .frame(height: layout.collapsedHeight)
            .contentShape(.rect)
            .onTapGesture(perform: centre.activateBottomRow)
            .accessibilityHidden(true)
    }

    /// Up to expand, down to collapse. A dashboard that scrolls has to be at its top first,
    /// and one that doesn't can also be pulled up.
    private var drag: WebbDirectionalPan {
        let direction: WebbDirectionalPan.Direction = !isExpanded ? .up : layout.overflows ? .down : .vertical
        let sign: CGFloat = direction == .down ? -1 : 1
        return WebbDirectionalPan(
            direction: direction,
            isEnabled: !isExpanded || !layout.overflows || isScrolledToTop
        ) { distance in
            if !isExpanded, lift == 0 {
                if !hasPressed { press() }
                centre.pin()
            }
            // Lets the spring carry on at the finger's speed.
            var transaction = Transaction()
            transaction.tracksVelocity = true
            withTransaction(transaction) { lift = sign * distance }
        } onEnded: {
            release(at: sign * $0)
        }
    }

    private func release(at projectedLift: CGFloat) {
        let expands = layout.settlesExpanded(isExpanded: isExpanded, projectedLift: projectedLift)
        springsOpen = expands
        if expands, !isExpanded { open() } else { hasPressed = false }
        withAnimation(expands && !reduceMotion ? .webbSpring : .webbSpace) {
            lift = 0
            if expands { centre.finishExpanding() } else { centre.collapse() }
        }
    }

    private func press() {
        hasPressed = true
        presses += 1
    }

    private func open() {
        hasPressed = false
        releases += 1
    }

    private var backdrop: some View {
        OwlBackdrop(edge: .bottom, cornerRadius: containerRadius)
            .fill(.black)
            .contentShape(.rect)
            .ignoresSafeArea(edges: [.horizontal, .bottom])
    }

    private var transition: AnyTransition {
        // Not `move(edge:)`, which would go as far as the height of the whole view.
        reduceMotion ? .opacity : .offset(y: layout.height(isExpanded: isExpanded, lift: lift))
    }

    private var collapseArea: some View {
        Button("Close Notifications", action: centre.collapse)
            .buttonStyle(WebbInvisibleButtonStyle())
            .accessibilityLabel("Close Notifications")
            .ignoresSafeArea()
    }

    // MARK: Geometry

    private var layout: WebbBarLayout {
        let items = centre.items.filter { !$0.isBehind }
        return WebbBarLayout(
            contentHeights: items.map(\.notification).map {
                $0.content == nil ? 0 : contentHeights[$0.id] ?? 0
            },
            stackedCardCount: items.reduce(0) { $0 + $1.stackDepth },
            groupGapCount: centre.items.count(where: \.hasGapAbove),
            minimumRowHeight: rowHeight,
            barHeight: barHeight,
            bottomInset: displayInset,
            cornerRadius: barRadius,
            maximumHeight: availableHeight - WebbMetrics.minimumContentHeight
        )
    }

    private var geometryReaders: some View {
        Color.clear
            .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.bottom) { contentInset = $0 }
            .background {
                Color.clear
                    .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.bottom) { displayInset = $0 }
                    .ignoresSafeArea(.keyboard)
            }
            .background {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.concentricRadius(.bottom) } action: { containerRadius = $0 }
                    .ignoresSafeArea()
            }
            .background {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.concentricRadius(.bottom) } action: { barRadius = $0 }
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { availableHeight = $0 }
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

private struct WebbInvisibleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Color.clear.contentShape(.rect)
    }
}
#endif
