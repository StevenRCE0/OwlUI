import SwiftUI

/// Something the notification bar announces and then keeps in the dashboard.
public struct WebbNotification: Identifiable {
    /// A button on the notification's dashboard row.
    public struct Action: Identifiable {
        /// Read by VoiceOver, and identifies the action within its notification.
        public let title: String
        public let icon: Image
        /// The icon's colour, or nil for the default, which is white in the bar.
        public let tint: Color?
        public let handler: @MainActor () -> Void

        public var id: String { title }

        public init(_ title: String, icon: Image, tint: Color? = nil, handler: @escaping @MainActor () -> Void) {
            self.title = title
            self.icon = icon
            self.tint = tint
            self.handler = handler
        }
    }

    /// Posting a notification whose `id` is already in the dashboard replaces the existing one.
    public let id: String
    public var title: String
    public var message: String
    public var icon: Image
    /// The icon's colour in the dashboard.
    public var tint: Color
    /// The icon's colour in the collapsed bar and its banners, or nil for monochrome.
    ///
    /// An image with its own colours keeps them when this is set, and turns grey when it's nil.
    /// A group uses the colour of the notification in front.
    public var collapsedTint: Color?
    /// The number of items this notification stands for. Shown when greater than one.
    public var count: Int
    /// Notifications with the same group share an icon in the bar and, until someone unfolds it,
    /// a dashboard row. Both show the total of their counts.
    public var groupID: String?
    /// What the notification can be dismissed or suppressed by. They don't affect how it looks.
    public var tags: Set<WebbNotificationTag>
    /// Persistent notifications can't be thrown away, and stay after they or their actions are used.
    public var isPersistent: Bool
    /// Shown at the row's trailing edge. There's comfortable room for two.
    public var actions: [Action]
    /// Runs when someone taps the dashboard row, or double-taps the banner. Tapping a stack unfolds it instead.
    public var action: (@MainActor () -> Void)?
    /// Takes the place of the row's icon, text and badge, or nil for a standard row.
    ///
    /// Call it to draw the same row somewhere else. The bar draws it in white on a dark background.
    public private(set) var content: (@MainActor () -> AnyView)?

    public init(
        id: String = UUID().uuidString,
        title: String,
        message: String,
        icon: Image,
        tint: Color = .white,
        collapsedTint: Color? = nil,
        count: Int = 1,
        groupID: String? = nil,
        tags: Set<WebbNotificationTag> = [],
        isPersistent: Bool = false,
        actions: [Action] = [],
        action: (@MainActor () -> Void)? = nil
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.icon = icon
        self.tint = tint
        self.collapsedTint = collapsedTint
        self.count = count
        self.groupID = groupID
        self.tags = tags
        self.isPersistent = isPersistent
        self.actions = actions
        self.action = action
    }

    /// Creates a notification that draws its own dashboard row.
    ///
    /// The collapsed bar still uses the icon, title and message, and so does VoiceOver.
    ///
    /// The content fills the row from edge to edge, up to any `actions`, so add your own padding.
    /// The row grows to fit it, and is its container shape, so a `ConcentricRectangle` inside
    /// nests in the row's corners. Buttons in the content work on their own, and a tap anywhere
    /// else runs `action`. To keep the content current, read from an `@Observable` model in it.
    public init(
        id: String = UUID().uuidString,
        title: String,
        message: String,
        icon: Image,
        tint: Color = .white,
        collapsedTint: Color? = nil,
        count: Int = 1,
        groupID: String? = nil,
        tags: Set<WebbNotificationTag> = [],
        isPersistent: Bool = false,
        actions: [Action] = [],
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder content: @escaping @MainActor () -> some View
    ) {
        self.init(
            id: id, title: title, message: message, icon: icon, tint: tint,
            collapsedTint: collapsedTint, count: count, groupID: groupID, tags: tags, isPersistent: isPersistent,
            actions: actions, action: action
        )
        self.content = { AnyView(content()) }
    }
}
