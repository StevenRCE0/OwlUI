#if os(iOS)
import SwiftUI

/// The expanded state: a row per notification or group, with the one that was tapped at the bottom.
struct WebbExpandedDashboard: View {
    let centre: WebbNotificationCentre
    let layout: WebbBarLayout
    let dismissHaptic: SensoryFeedback?
    @Binding var isScrolledToTop: Bool
    @Binding var contentHeights: [WebbNotification.ID: CGFloat]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far rows have been dragged sideways. They're kept here because a stack moves as one.
    @State private var offsets: [WebbNotification.ID: CGFloat] = [:]
    @State private var thrown = WebbThrow()

    var body: some View {
        ScrollView {
            WebbStackLayout {
                ForEach(Array(centre.items.enumerated()), id: \.element.id) { index, item in
                    WebbDashboardRow(
                        item: item,
                        height: layout.rowHeight,
                        cornerRadius: layout.rowRadius,
                        offset: offsets[item.id] ?? 0,
                        centre: centre
                    ) { height in
                        withAnimation(.webbSpace) { contentHeights[item.id] = height }
                    } onDrag: { offset, width in
                        if !item.isPersistent { thrown.drag(to: offset, width: width) }
                        for notification in item.notifications { offsets[notification.id] = offset }
                    } onRelease: { projectedOffset, width in
                        release(item, at: projectedOffset, width: width)
                    }
                    // The button and the glass have animations of their own, which would otherwise
                    // also move them separately from the row.
                    .geometryGroup()
                    .layoutValue(
                        key: WebbStackLayout.RowKey.self,
                        value: WebbStackLayout.Row(depth: item.depth, hasGapAbove: item.hasGapAbove)
                    )
                    // Already the order they're drawn in, except that a row on its way out would go below the rest.
                    .zIndex(Double(index))
                    .transition(transition(for: item))
                }
            }
            .padding(layout.margin)
        }
        .defaultScrollAnchor(.bottom)
        .scrollIndicators(.hidden)
        .scrollDisabled(!layout.overflows)
        .onScrollGeometryChange(for: Bool.self) {
            $0.contentOffset.y + $0.contentInsets.top < 1
        } action: {
            isScrolledToTop = $1
        }
        .frame(height: layout.expandedHeight)
        .overlay(alignment: .top) {
            if layout.overflows {
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: WebbMetrics.minimumMargin)
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(trigger: thrown.passes) { _, _ in dismissHaptic }
        .accessibilityAction(.escape, centre.collapse)
    }

    private func transition(for item: WebbDashboardItem) -> AnyTransition {
        reduceMotion ? .opacity : AnyTransition(
            WebbRowTransition(depth: item.depth, leavesLeft: (offsets[item.id] ?? 0) < 0)
        )
    }

    /// Rows can be thrown either way, where webOS only allowed the right. Persistent ones move, but always come back.
    private func release(_ item: WebbDashboardItem, at projectedOffset: CGFloat, width: CGFloat) {
        let ids = item.notifications.map(\.id)
        let isThrown = !item.isPersistent && abs(projectedOffset) > width * WebbMetrics.throwThreshold
        thrown.release(isThrown: isThrown)
        guard isThrown else {
            withAnimation(.webbSnap) {
                for id in ids { offsets[id] = 0 }
            }
            return
        }
        withAnimation(.webbThrow) {
            for notification in item.notifications {
                offsets[notification.id] = notification.isPersistent ? 0 : (projectedOffset > 0 ? 1.5 : -1.5) * width
            }
        } completion: {
            centre.dismiss(item)
            // In case the same notification is posted again.
            for id in ids { offsets[id] = nil }
        }
    }
}

/// Slides a row out from behind the one below it, or from behind the front of its stack. It leaves
/// sideways, the way it was thrown.
private struct WebbRowTransition: Transition {
    let depth: Int
    let leavesLeft: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.visualEffect { [depth, leavesLeft] content, geometry in
            let size = geometry.size
            let below = depth > 0
                ? CGFloat(min(depth, WebbMetrics.maximumStackDepth)) * WebbMetrics.stackOffset
                : size.height + WebbMetrics.rowSpacing
            return content.offset(
                x: phase == .didDisappear ? (leavesLeft ? -1.5 : 1.5) * size.width : 0,
                y: phase == .willAppear ? below : 0
            )
        }
    }
}

private struct WebbDashboardRow: View {
    let item: WebbDashboardItem
    let height: CGFloat
    let cornerRadius: CGFloat
    let offset: CGFloat
    let centre: WebbNotificationCentre
    let onContentHeightChange: (CGFloat) -> Void
    /// Takes how far the row has been dragged, and its width.
    let onDrag: (CGFloat, CGFloat) -> Void
    /// Takes where the row would come to rest, and its width.
    let onRelease: (CGFloat, CGFloat) -> Void

    @State private var width: CGFloat = 0

    private var notification: WebbNotification { item.notification }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)

        Group {
            if let content = notification.content {
                customRow(content)
            } else {
                standardRow
            }
        }
        .opacity(item.isBehind ? 0 : 1)
        .fixedSize(horizontal: false, vertical: true)
        // Taller cards would stick out below the one in front.
        .frame(height: item.isBehind ? height : nil, alignment: .top)
        .background(Color(white: 0.18 - 0.04 * Double(min(item.depth, WebbMetrics.maximumStackDepth))))
        .clipShape(shape)
        .containerShape(shape)
        .overlay(alignment: .trailing) {
            actions.padding(.trailing, actionInset)
        }
        .overlay(alignment: .leading) {
            foldButton.padding(.leading, WebbMetrics.rowInset + (WebbMetrics.rowIconSize - actionSize) / 2)
        }
        .opacity(item.depth > WebbMetrics.maximumStackDepth ? 0 : 1)
        .offset(x: offset)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .gesture(
            WebbDirectionalPan(direction: .horizontal) { onDrag($0, width) } onEnded: { onRelease($0, width) }
        )
        .allowsHitTesting(!item.isBehind)
        .accessibilityHidden(item.isBehind)
        .accessibilityActions {
            if !item.isPersistent {
                Button("Dismiss") { centre.dismiss(item) }
            }
        }
    }

    /// Takes the place of the icon, on the row that the rest of the group folds behind.
    private var foldButton: some View {
        ZStack {
            if item.canFold {
                Button {
                    centre.fold(item)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: actionSize, height: actionSize)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Show Less")
                .transition(.blurReplace)
            }
        }
        .animation(.webbReplace, value: item.canFold)
    }

    @ViewBuilder
    private var moreLabel: some View {
        if item.hiddenCount > 0 {
            Text("\(item.hiddenCount) more")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
                .contentTransition(.numericText(value: Double(item.hiddenCount)))
                .animation(.webbReplace, value: item.hiddenCount)
        }
    }

    private var standardRow: some View {
        Button {
            centre.select(item)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    if !item.canFold {
                        WebbNotificationIcon(
                            notification: notification, size: WebbMetrics.rowIconSize, tint: notification.tint
                        )
                        .transition(.blurReplace)
                    }
                }
                .frame(width: WebbMetrics.rowIconSize)
                .animation(.webbReplace, value: item.canFold)
                VStack(alignment: .leading, spacing: 0) {
                    Text(notification.title).font(.callout.bold())
                    Text(notification.message).font(.footnote)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if item.isFolded {
                    moreLabel
                } else if item.count > 1 {
                    WebbCountText(count: item.count)
                        .font(.footnote.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.white.opacity(0.25), in: .capsule)
                }
                Color.clear.frame(width: actionsWidth)
            }
            .padding(.leading, WebbMetrics.rowInset)
            .padding(.trailing, notification.actions.isEmpty ? 20 : actionInset)
            .frame(height: height)
        }
        .buttonStyle(WebbDashboardRowStyle(cornerRadius: cornerRadius))
    }

    /// The button is behind the content, so that controls in the content work too. Touches only
    /// reach the content, but assistive technologies use the button.
    private func customRow(_ content: () -> AnyView) -> some View {
        HStack(spacing: 14) {
            content().frame(maxWidth: .infinity, alignment: .leading)
            if item.isFolded {
                moreLabel.padding(.trailing, notification.actions.isEmpty ? 20 : 14)
            }
        }
        .foregroundStyle(.white)
        .padding(.leading, item.canFold ? WebbMetrics.rowInset + (WebbMetrics.rowIconSize + actionSize) / 2 : 0)
        .padding(.trailing, notification.actions.isEmpty ? 0 : actionsWidth + actionInset)
        .frame(minHeight: height)
        .onGeometryChange(for: CGFloat.self, of: \.size.height, action: onContentHeightChange)
        .contentShape(.rect)
        .onTapGesture { centre.select(item) }
        .background {
            Button {
                centre.select(item)
            } label: {
                Color.clear
            }
            .buttonStyle(WebbDashboardRowStyle(cornerRadius: cornerRadius))
            .accessibilityLabel("\(notification.title), \(notification.message)")
        }
    }

    /// Laid over the row's own button, which leaves room for them, rather than nested inside it.
    private var actions: some View {
        GlassEffectContainer(spacing: WebbMetrics.actionSpacing / 2) {
            HStack(spacing: WebbMetrics.actionSpacing) {
                // By position, so a button stays put while its icon changes.
                ForEach(Array(visibleActions.enumerated()), id: \.offset) { _, action in
                    Button {
                        centre.perform(action, on: notification)
                    } label: {
                        ZStack {
                            action.icon
                                .id(action.id)
                                .transition(.blurReplace)
                        }
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(action.tint ?? .white)
                        .frame(width: actionSize, height: actionSize)
                        .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel(action.title)
                    .transition(.blurReplace)
                }
            }
        }
        .animation(.webbReplace, value: visibleActions.map(\.id))
    }

    private var visibleActions: [WebbNotification.Action] { item.isBehind ? [] : notification.actions }

    private var actionSize: CGFloat { min(WebbMetrics.actionSize, 2 * (cornerRadius - WebbMetrics.minimumActionInset)) }

    /// Makes the last button concentric with the end of the row.
    private var actionInset: CGFloat { cornerRadius - actionSize / 2 }

    private var actionsWidth: CGFloat {
        max(0, CGFloat(notification.actions.count) * (actionSize + WebbMetrics.actionSpacing) - WebbMetrics.actionSpacing)
    }
}

private struct WebbDashboardRowStyle: ButtonStyle {
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)

        configuration.label
            .foregroundStyle(.white)
            .background(.white.opacity(configuration.isPressed ? 0.27 : 0), in: shape)
            .contentShape(shape)
    }
}
#endif
