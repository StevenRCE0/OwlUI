#if os(iOS)
import SwiftUI

/// The collapsed state: the current banner, or a row of icons with the newest at the trailing edge.
struct WebbCollapsedBar: View {
    let centre: WebbNotificationCentre
    let height: CGFloat
    /// The radius that makes this view's bottom corners concentric with the container's.
    let cornerRadius: CGFloat
    let press: () -> Void
    let expand: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: expand) {
            ZStack {
                if let banner = centre.banner {
                    bannerLine(banner.notification)
                        .frame(height: height)
                        .id(banner.id)
                        .transition(transition)
                } else {
                    icons
                        .frame(height: height)
                        .transition(transition)
                }
            }
            .frame(height: height)
            .clipped()
            .padding(.horizontal, horizontalInset)
            .contentShape(.rect)
        }
        .buttonStyle(WebbCollapsedBarStyle(press: press))
        .foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(.webbBanner, value: centre.banner?.id)
        .accessibilityLabel(accessibilityLabel)
        .onChange(of: centre.banner?.id, initial: true) {
            guard let notification = centre.banner?.notification else { return }
            AccessibilityNotification.Announcement("\(notification.title), \(notification.message)").post()
        }
    }

    /// Up through the bar, like the lines of a ticker.
    private var transition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .bottom), removal: .move(edge: .top))
    }

    /// Where the container's corner curve crosses the bottom of the icons, plus a margin.
    private var horizontalInset: CGFloat {
        let height = max(0, cornerRadius - (height - WebbMetrics.barIconSize) / 2)
        return WebbMetrics.barInset + cornerRadius - (cornerRadius * cornerRadius - height * height).squareRoot()
    }

    private func bannerLine(_ notification: WebbNotification) -> some View {
        HStack(spacing: 6) {
            icon(notification)
            Text("\(Text(notification.title).bold()) \(notification.message)")
                .font(.subheadline)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var icons: some View {
        HStack(spacing: 10) {
            ForEach(centre.groups.suffix(8)) { group in
                HStack(spacing: 4) {
                    icon(group.front)
                    if group.count > 1 {
                        WebbCountText(count: group.count).font(.footnote.bold())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// White, or shades of grey for an image with its own colours, unless the notification sets a colour.
    private func icon(_ notification: WebbNotification) -> some View {
        WebbNotificationIcon(notification: notification, size: WebbMetrics.barIconSize, tint: notification.collapsedTint ?? .white)
            .grayscale(notification.collapsedTint == nil ? 1 : 0)
    }

    private var accessibilityLabel: Text {
        if let notification = centre.banner?.notification {
            Text("\(notification.title), \(notification.message)")
        } else {
            Text("Notifications, \(centre.notifications.count)")
        }
    }
}

private struct WebbCollapsedBarStyle: ButtonStyle {
    let press: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { press() }
            }
    }
}

/// A number that rolls when it changes.
struct WebbCountText: View {
    let count: Int

    var body: some View {
        Text(count, format: .number)
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(count)))
            .animation(.webbReplace, value: count)
    }
}

struct WebbNotificationIcon: View {
    let notification: WebbNotification
    let size: CGFloat
    let tint: Color

    var body: some View {
        notification.icon
            .resizable()
            .scaledToFit()
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
#endif
