/// Marks notifications so that they can be dismissed or suppressed together.
///
/// Unlike a group, a tag doesn't change how a notification looks, and a notification can have several.
/// Declare the fixed ones as static members, and make the others from an identifier:
///
/// ```swift
/// extension WebbNotificationTag {
///     static let promotions: Self = "promotions"
///     static func call(with person: Person) -> Self { "call-\(person.id)" }
/// }
/// ```
public struct WebbNotificationTag: RawRepresentable, Hashable, Sendable, ExpressibleByStringInterpolation {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }
}
