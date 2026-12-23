/// Notifications that share a `groupID`, or a single one without.
struct WebbNotificationGroup: Identifiable {
    enum ID: Hashable {
        case group(String)
        case notification(WebbNotification.ID)

        init(_ notification: WebbNotification) {
            self = notification.groupID.map(Self.group) ?? .notification(notification.id)
        }
    }

    let id: ID
    /// Never empty.
    fileprivate(set) var notifications: [WebbNotification]
    /// The number its source gave, if it registered one.
    var registeredCount: Int?

    /// The one that represents the group.
    var front: WebbNotification { notifications[notifications.count - 1] }
    var count: Int { registeredCount ?? notifications.reduce(0) { $0 + $1.count } }
}

extension [WebbNotification] {
    /// Groups in the order of their last notifications.
    var grouped: [WebbNotificationGroup] {
        var groups: [WebbNotificationGroup] = []
        for notification in self {
            let id = WebbNotificationGroup.ID(notification)
            if let index = groups.firstIndex(where: { $0.id == id }) {
                var group = groups.remove(at: index)
                group.notifications.append(notification)
                groups.append(group)
            } else {
                groups.append(WebbNotificationGroup(id: id, notifications: [notification]))
            }
        }
        return groups
    }
}

/// A row in the dashboard. Every notification has one, including those stacked behind another, and
/// it keeps its identity whichever of them it is.
struct WebbDashboardItem: Identifiable {
    /// What makes rows move when it changes.
    struct Placement: Hashable {
        let id: WebbNotification.ID
        let depth: Int
        let hasGapAbove: Bool
    }

    let notification: WebbNotification
    let groupID: WebbNotificationGroup.ID
    /// What throwing the row away dismisses.
    let notifications: [WebbNotification]
    let count: Int
    /// How many cards are in front of the row in its stack.
    var depth = 0
    /// Whether the row is where its unfolded group folds to.
    var canFold = false
    /// Whether extra space sets an unfolded group apart, above or below this row. Only on a group's first row.
    var hasGapAbove = false

    var id: WebbNotification.ID { notification.id }
    var placement: Placement { Placement(id: id, depth: depth, hasGapAbove: hasGapAbove) }

    var isBehind: Bool { depth > 0 }
    /// Whether tapping the row unfolds its group.
    var isFolded: Bool { notifications.count > 1 }
    /// What a folded group has besides the notification that its row shows.
    var hiddenCount: Int { count - notification.count }
    /// How many cards show behind the row.
    var stackDepth: Int { min(notifications.count - 1, WebbMetrics.maximumStackDepth) }

    var isPersistent: Bool { notifications.allSatisfy(\.isPersistent) }
}

extension WebbNotificationGroup {
    /// A row for each notification, from the back of the stack to the front.
    func items(isUnfolded: Bool, hasGapAbove: Bool = false) -> [WebbDashboardItem] {
        let isFolded = !isUnfolded && notifications.count > 1
        return notifications.enumerated().map { index, notification in
            let depth = notifications.count - 1 - index
            let isFront = depth == 0
            return WebbDashboardItem(
                notification: notification,
                groupID: id,
                notifications: isFolded && isFront ? notifications : [notification],
                count: isFront && (isFolded || notifications.count == 1) ? count : notification.count,
                depth: isFolded ? depth : 0,
                canFold: isFront && isUnfolded && notifications.count > 1,
                hasGapAbove: hasGapAbove && index == 0
            )
        }
    }
}
