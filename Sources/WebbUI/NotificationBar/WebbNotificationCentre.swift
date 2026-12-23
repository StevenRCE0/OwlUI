import Foundation
import Observation

/// Holds what the notification bar shows. Create one, pass it to
/// ``SwiftUICore/View/webbNotificationBar(_:)``, and post to it.
///
/// The bar is only available on iOS. Elsewhere, the centre keeps notifications without showing them.
@MainActor
@Observable
public final class WebbNotificationCentre {
    struct Banner: Identifiable {
        let id: Int
        let notification: WebbNotification
    }

    public enum Presentation: Sendable {
        /// There are no notifications, so the bar isn't shown.
        case empty
        /// A bar with the current banner, or an icon per notification.
        case collapsed
        /// The dashboard, with a row per notification.
        case expanded
    }

    /// Everything in the dashboard, oldest first. Suppressed notifications aren't in it.
    public var notifications: [WebbNotification] { allNotifications.filter { !isSuppressed($0) } }

    /// Everything that's kept, oldest first, including suppressed notifications.
    ///
    /// Use it for a list that should stay complete whatever is on screen, such as a panel on a Mac or iPad.
    public private(set) var allNotifications: [WebbNotification] = []

    public var presentation: Presentation {
        if notifications.isEmpty { .empty } else if isExpanded { .expanded } else { .collapsed }
    }

    /// The dashboard's rows, from top to bottom, with stacked ones before the row they're behind.
    var items: [WebbDashboardItem] {
        let groups = groups(of: orderedNotifications)
        let isUnfolded = groups.map { $0.notifications.count > 1 && unfoldedGroups.contains($0.id) }
        return groups.indices.flatMap { index in
            groups[index].items(
                isUnfolded: isUnfolded[index],
                hasGapAbove: index > 0 && (isUnfolded[index - 1] || isUnfolded[index])
            )
        }
    }

    /// What the collapsed bar has icons for, with the newest last.
    var groups: [WebbNotificationGroup] { groups(of: notifications) }

    private func groups(of notifications: [WebbNotification]) -> [WebbNotificationGroup] {
        notifications.grouped.map { group in
            var group = group
            group.registeredCount = group.front.groupID.flatMap { counts[$0]?() }
            return group
        }
    }

    /// Oldest first, except that the pinned one is last.
    private var orderedNotifications: [WebbNotification] {
        var ordered = notifications
        guard let index = ordered.firstIndex(where: { $0.id == pinnedID }) else { return ordered }
        ordered.append(ordered.remove(at: index))
        return ordered
    }

    private var counts: [String: @MainActor () -> Int] = [:]
    private var suppressedTags: Set<WebbNotificationTag> = []
    /// Kept apart, so that a view leaving the screen doesn't undo what another one still suppresses.
    private var viewSuppressedTags: [UUID: Set<WebbNotificationTag>] = [:]
    private var isExpanded = false
    /// Keeps its place at the bottom of the dashboard while newer notifications arrive, so that
    /// they don't move it out from under a finger. It lasts until the next time the bar expands,
    /// because rows would visibly trade places if it were cleared while collapsing.
    private var pinnedID: WebbNotification.ID?
    /// Lasts as long as the pin, for the same reason.
    private var unfoldedGroups: Set<WebbNotificationGroup.ID> = []
    private(set) var banner: Banner?

    @ObservationIgnored private var queue: [WebbNotification] = []
    @ObservationIgnored private var bannerCount = 0
    @ObservationIgnored private var bannerShownAt = ContinuousClock.now
    @ObservationIgnored private var bannerTimer: Task<Void, Never>?
    @ObservationIgnored private let shortBanner: Duration
    @ObservationIgnored private let longBanner: Duration

    public convenience init() {
        self.init(shortBanner: WebbMetrics.shortBanner, longBanner: WebbMetrics.longBanner)
    }

    init(shortBanner: Duration, longBanner: Duration) {
        self.shortBanner = shortBanner
        self.longBanner = longBanner
    }

    /// Announces a notification in a banner and adds it to the dashboard.
    /// If the dashboard is already expanded, the new row is the announcement.
    /// While one of its tags is suppressed, the notification is kept but neither announced nor shown.
    public func post(_ notification: WebbNotification) {
        change {
            allNotifications.removeAll { $0.id == notification.id }
            allNotifications.append(notification)
        }

        guard !isExpanded, !isSuppressed(notification) else { return }
        queue.removeAll { $0.id == notification.id }
        queue.append(notification)
        if banner == nil {
            showNextBanner()
        } else {
            scheduleBannerEnd()
        }
    }

    /// Lets the source of a group do its own numbering, in place of the total of the notifications' counts.
    ///
    /// Use it when the source keeps track of its events itself, and so doesn't post each of them.
    /// Read from an `@Observable` model in `count` to keep the number current. Posting isn't needed.
    ///
    /// The registration outlasts the group's notifications, until ``unregisterCount(forGroup:)``.
    public func registerCount(forGroup groupID: String, _ count: @escaping @MainActor () -> Int) {
        counts[groupID] = count
    }

    public func unregisterCount(forGroup groupID: String) {
        counts[groupID] = nil
    }

    /// Changes a notification where it is, without announcing it again.
    public func update(id: WebbNotification.ID, _ change: (inout WebbNotification) -> Void) {
        guard let index = allNotifications.firstIndex(where: { $0.id == id }) else { return }
        self.change { change(&allNotifications[index]) }
    }

    /// Removes a notification. Like the other ways to dismiss, it reaches suppressed ones too.
    public func dismiss(id: WebbNotification.ID) {
        dismiss { $0.id == id }
    }

    /// Removes a group, including its persistent notifications.
    public func dismiss(groupID: String) {
        dismiss { $0.groupID == groupID }
    }

    /// Removes everything with a tag, including persistent notifications.
    public func dismiss(tag: WebbNotificationTag) {
        dismiss { $0.tags.contains(tag) }
    }

    /// Removes everything except persistent notifications.
    public func dismissAll() {
        dismiss { !$0.isPersistent }
    }

    private func dismiss(where shouldDismiss: (WebbNotification) -> Bool) {
        change { allNotifications.removeAll(where: shouldDismiss) }
    }

    /// Hides everything with a tag, including what's posted later, until ``unsuppress(tag:)``.
    ///
    /// The notifications are kept, and can still be updated and dismissed. They come back in the
    /// same places, without a banner. To suppress tags while a view is on screen, use
    /// ``SwiftUICore/View/webbNotificationsSuppressed(tagged:)`` instead.
    public func suppress(tag: WebbNotificationTag) {
        change { _ = suppressedTags.insert(tag) }
    }

    /// Undoes ``suppress(tag:)``. The tag stays suppressed while a view on screen suppresses it.
    public func unsuppress(tag: WebbNotificationTag) {
        change { _ = suppressedTags.remove(tag) }
    }

    func setSuppressedTags(_ tags: Set<WebbNotificationTag>, forView id: UUID) {
        change { viewSuppressedTags[id] = tags.isEmpty ? nil : tags }
    }

    private func isSuppressed(_ notification: WebbNotification) -> Bool {
        !notification.tags.isDisjoint(with: suppressedTags)
            || viewSuppressedTags.values.contains { !notification.tags.isDisjoint(with: $0) }
    }

    /// Makes a change that can remove or hide notifications, then lets go of those that are gone.
    private func change(_ body: () -> Void) {
        let pinnedGroupID = allNotifications.first { $0.id == pinnedID }?.groupID
        body()

        let notifications = notifications
        let ids = Set(notifications.map(\.id))
        queue.removeAll { !ids.contains($0.id) }
        if let banner, !ids.contains(banner.notification.id) { showNextBanner() }
        if let pinnedID, !ids.contains(pinnedID) {
            let sibling = pinnedGroupID.flatMap { groupID in notifications.last { $0.groupID == groupID } }
            self.pinnedID = (sibling ?? notifications.last)?.id
        }
        if notifications.isEmpty { isExpanded = false }
    }

    /// Shows the dashboard, with the current banner's notification or else the newest at the bottom.
    public func expand() {
        pin()
        finishExpanding()
    }

    /// Settles the order of the rows, before a drag starts to reveal them.
    func pin() {
        pinnedID = banner?.notification.id ?? notifications.last?.id
        unfoldedGroups = []
    }

    /// Expands without changing the order of rows that a drag has already revealed.
    func finishExpanding() {
        guard !notifications.isEmpty else { return }
        clearBanners()
        isExpanded = true
    }

    public func collapse() {
        isExpanded = false
    }

    func activate(_ notification: WebbNotification) {
        collapse()
        if !notification.isPersistent { dismiss(id: notification.id) }
        notification.action?()
    }

    func activateBottomRow() {
        orderedNotifications.last.map(activate)
    }

    /// Unfolds a folded group, or else opens the notification.
    func select(_ item: WebbDashboardItem) {
        if item.isFolded {
            unfoldedGroups.insert(item.groupID)
        } else {
            activate(item.notification)
        }
    }

    func fold(_ item: WebbDashboardItem) {
        unfoldedGroups.remove(item.groupID)
    }

    /// Dismisses what the row stands for, except persistent notifications.
    func dismiss(_ item: WebbDashboardItem) {
        let ids = item.notifications.filter { !$0.isPersistent }.map(\.id)
        dismiss { ids.contains($0.id) }
    }

    func perform(_ action: WebbNotification.Action, on notification: WebbNotification) {
        if !notification.isPersistent { dismiss(id: notification.id) }
        action.handler()
    }

    private func showNextBanner() {
        guard !queue.isEmpty else { return clearBanners() }
        bannerCount += 1
        bannerShownAt = .now
        banner = Banner(id: bannerCount, notification: queue.removeFirst())
        scheduleBannerEnd()
    }

    /// A banner stays up for the long duration, or the short one when another is waiting.
    private func scheduleBannerEnd() {
        let end = bannerShownAt + (queue.isEmpty ? longBanner : shortBanner)
        bannerTimer?.cancel()
        bannerTimer = Task { [weak self] in
            try? await Task.sleep(until: end, clock: .continuous)
            guard !Task.isCancelled else { return }
            self?.showNextBanner()
        }
    }

    private func clearBanners() {
        bannerTimer?.cancel()
        queue.removeAll()
        banner = nil
    }
}
