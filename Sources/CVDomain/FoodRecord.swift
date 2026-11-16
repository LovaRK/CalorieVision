import Foundation

/// Canonical food record with per-100g nutrition facts.
public struct FoodRecord: Sendable, Codable, Equatable, Hashable {
    public let id: FoodID
    public let name: String
    public let kilocaloriesPer100g: Decimal
    public let proteinPer100g: Decimal
    public let carbohydratesPer100g: Decimal
    public let fatPer100g: Decimal
    public let fiberPer100g: Decimal
    public let servings: [Serving]
    public let sourceProvenance: String
    public let databaseVersion: String

    public init(
        id: FoodID,
        name: String,
        kilocaloriesPer100g: Decimal,
        proteinPer100g: Decimal,
        carbohydratesPer100g: Decimal,
        fatPer100g: Decimal,
        fiberPer100g: Decimal,
        servings: [Serving],
        sourceProvenance: String,
        databaseVersion: String
    ) {
        self.id = id
        self.name = name
        self.kilocaloriesPer100g = kilocaloriesPer100g
        self.proteinPer100g = proteinPer100g
        self.carbohydratesPer100g = carbohydratesPer100g
        self.fatPer100g = fatPer100g
        self.fiberPer100g = fiberPer100g
        self.servings = servings
        self.sourceProvenance = sourceProvenance
        self.databaseVersion = databaseVersion
    }
}
