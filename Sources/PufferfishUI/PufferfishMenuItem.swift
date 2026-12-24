import SwiftUI

/// Identifies an entry within its menu.
///
/// Entries without an ID of their own are identified by their position.
public struct PufferfishEntryID: Hashable, @unchecked Sendable, ExpressibleByStringLiteral {
    // Only ever made from a `Sendable` value, which `AnyHashable` can't express.
    private let value: AnyHashable

    public init(_ value: some Hashable & Sendable) {
        self.value = AnyHashable(value)
    }

    public init(stringLiteral value: String) {
        self.init(value)
    }

    static func position(_ index: Int) -> Self { Self(PufferfishPosition(index: index)) }
}

/// Keeps positions apart from integers that someone uses as IDs.
private struct PufferfishPosition: Hashable {
    let index: Int
}

/// What an entry shows.
public enum PufferfishLabelContent {
    case text(LocalizedStringKey)
    case systemImage(LocalizedStringKey, systemImage: String)
    case image(LocalizedStringKey, image: ImageResource)

    var title: LocalizedStringKey {
        switch self {
        case .text(let title), .systemImage(let title, _), .image(let title, _): title
        }
    }
}

/// An entry that can be chosen from a pull-down menu.
public struct PufferfishMenuItem: Identifiable {
    public enum Role: Sendable, Equatable {
        case standard
        case destructive
    }

    public internal(set) var id: PufferfishEntryID
    public let label: PufferfishLabelContent
    public let role: Role
    public private(set) var isEnabled = true
    /// Whether the menu disappears at once after the item flashes, instead of springing back.
    public let closesImmediately: Bool
    /// Runs once the item has flashed.
    public let action: @MainActor () -> Void

    let hasOwnID: Bool

    /// Creates an item.
    ///
    /// - Parameter id: Pass one if entries before this one come and go while the menu is open.
    ///   Without it, the item is identified by its position.
    public init(
        _ label: PufferfishLabelContent,
        id: PufferfishEntryID? = nil,
        role: Role = .standard,
        closesImmediately: Bool = false,
        action: @escaping @MainActor () -> Void
    ) {
        self.id = id ?? .position(0)
        self.label = label
        self.role = role
        self.closesImmediately = closesImmediately
        self.action = action
        hasOwnID = id != nil
    }

    public init(
        _ title: LocalizedStringKey,
        id: PufferfishEntryID? = nil,
        role: Role = .standard,
        closesImmediately: Bool = false,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(.text(title), id: id, role: role, closesImmediately: closesImmediately, action: action)
    }

    public init(
        _ title: LocalizedStringKey,
        systemImage: String,
        id: PufferfishEntryID? = nil,
        role: Role = .standard,
        closesImmediately: Bool = false,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(
            .systemImage(title, systemImage: systemImage),
            id: id, role: role, closesImmediately: closesImmediately, action: action
        )
    }

    public init(
        _ title: LocalizedStringKey,
        image: ImageResource,
        id: PufferfishEntryID? = nil,
        role: Role = .standard,
        closesImmediately: Bool = false,
        action: @escaping @MainActor () -> Void
    ) {
        self.init(
            .image(title, image: image),
            id: id, role: role, closesImmediately: closesImmediately, action: action
        )
    }

    /// Dims the item and passes over it. Like SwiftUI's `disabled(_:)`, it can't enable an item again.
    public func disabled(_ isDisabled: Bool) -> Self {
        var item = self
        item.isEnabled = isEnabled && !isDisabled
        return item
    }
}

/// A heading in a pull-down menu, which can't be chosen.
public struct PufferfishMenuLabel: Identifiable {
    public internal(set) var id: PufferfishEntryID
    public let label: PufferfishLabelContent

    let hasOwnID: Bool

    public init(_ label: PufferfishLabelContent, id: PufferfishEntryID? = nil) {
        self.id = id ?? .position(0)
        self.label = label
        hasOwnID = id != nil
    }

    public init(_ title: LocalizedStringKey, id: PufferfishEntryID? = nil) {
        self.init(.text(title), id: id)
    }

    public init(_ title: LocalizedStringKey, systemImage: String, id: PufferfishEntryID? = nil) {
        self.init(.systemImage(title, systemImage: systemImage), id: id)
    }

    public init(_ title: LocalizedStringKey, image: ImageResource, id: PufferfishEntryID? = nil) {
        self.init(.image(title, image: image), id: id)
    }
}

/// One line of a pull-down menu.
public enum PufferfishEntry: Identifiable {
    case item(PufferfishMenuItem)
    case label(PufferfishMenuLabel)

    public var id: PufferfishEntryID {
        switch self {
        case .item(let item): item.id
        case .label(let label): label.id
        }
    }

    var item: PufferfishMenuItem? {
        if case .item(let item) = self { item } else { nil }
    }

    fileprivate func positioned(at index: Int) -> Self {
        switch self {
        case .item(var item):
            if !item.hasOwnID { item.id = .position(index) }
            return .item(item)
        case .label(var label):
            if !label.hasOwnID { label.id = .position(index) }
            return .label(label)
        }
    }
}

@resultBuilder
public enum PufferfishMenuBuilder {
    public static func buildExpression(_ item: PufferfishMenuItem) -> [PufferfishEntry] { [.item(item)] }
    public static func buildExpression(_ label: PufferfishMenuLabel) -> [PufferfishEntry] { [.label(label)] }
    public static func buildExpression(_ entries: [PufferfishEntry]) -> [PufferfishEntry] { entries }
    public static func buildBlock(_ entries: [PufferfishEntry]...) -> [PufferfishEntry] { entries.flatMap(\.self) }
    public static func buildOptional(_ entries: [PufferfishEntry]?) -> [PufferfishEntry] { entries ?? [] }
    public static func buildEither(first entries: [PufferfishEntry]) -> [PufferfishEntry] { entries }
    public static func buildEither(second entries: [PufferfishEntry]) -> [PufferfishEntry] { entries }
    public static func buildArray(_ entries: [[PufferfishEntry]]) -> [PufferfishEntry] { entries.flatMap(\.self) }
    public static func buildLimitedAvailability(_ entries: [PufferfishEntry]) -> [PufferfishEntry] { entries }

    /// Tells entries without an ID apart by their position, which stays the same between updates.
    public static func buildFinalResult(_ entries: [PufferfishEntry]) -> [PufferfishEntry] {
        entries.enumerated().map { $1.positioned(at: $0) }
    }
}
