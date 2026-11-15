/// Canonical, immutable identifier for a food record.
public struct FoodID: Sendable, Codable, Equatable, Hashable {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}
