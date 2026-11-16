import Foundation

/// A named serving size for a food, expressed in grams.
public struct Serving: Sendable, Codable, Equatable, Hashable {
    public let id: ServingID
    public let name: String
    public let grams: Decimal

    public init(id: ServingID, name: String, grams: Decimal) {
        self.id = id
        self.name = name
        self.grams = grams
    }
}
