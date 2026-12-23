#if os(iOS)
import SwiftUI

extension View {
    /// Hides notifications with any of these tags for as long as this view is on screen.
    ///
    /// Use it on a view that already shows what the notifications are about, such as a chat with
    /// the person on the other end of an ongoing call. The notifications are kept, so there's no
    /// need to dismiss them when the view appears and post them again when it disappears.
    /// Ones posted in the meantime are hidden too, and appear afterwards without a banner.
    ///
    /// The view has to be inside the one with ``webbNotificationBar(_:)``. The tags can change
    /// while the view is on screen, and an empty set hides nothing.
    public func webbNotificationsSuppressed(tagged tags: Set<WebbNotificationTag>) -> some View {
        modifier(WebbNotificationSuppressionModifier(tags: tags))
    }
}

private struct WebbNotificationSuppressionModifier: ViewModifier {
    let tags: Set<WebbNotificationTag>

    /// Tells views apart, because the next one can appear before the last one with the same tag is gone.
    @State private var id = UUID()
    @State private var isOnScreen = false
    @Environment(WebbNotificationCentre.self) private var centre

    func body(content: Content) -> some View {
        content
            .onAppear {
                isOnScreen = true
                centre.setSuppressedTags(tags, forView: id)
            }
            .onChange(of: tags) {
                if isOnScreen { centre.setSuppressedTags(tags, forView: id) }
            }
            .onDisappear {
                isOnScreen = false
                centre.setSuppressedTags([], forView: id)
            }
    }
}
#endif
