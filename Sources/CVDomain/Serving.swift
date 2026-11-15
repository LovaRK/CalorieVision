import Foundation

/// A named serving size for a food, expressed in grams.
public struct Serving: Sendable, Codable, Equatable {
    public let id: String
    public let name: String
    public let grams: Decimal

    public init(id: String, name: String, grams: Decimal) {
        self.id = id
        self.name = name
        self.grams = grams
    }
}
