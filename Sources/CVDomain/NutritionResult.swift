import Foundation

/// Deterministic nutrition totals for a resolved amount of food.
public struct NutritionResult: Sendable, Codable, Equatable {
    public let kilocalories: Decimal
    public let proteinGrams: Decimal
    public let carbohydratesGrams: Decimal
    public let fatGrams: Decimal
    public let fiberGrams: Decimal
    public let gramsUsed: Decimal
    public let calculationVersion: String
    public let sourceProvenance: String
    public let databaseVersion: String

    public init(
        kilocalories: Decimal,
        proteinGrams: Decimal,
        carbohydratesGrams: Decimal,
        fatGrams: Decimal,
        fiberGrams: Decimal,
        gramsUsed: Decimal,
        calculationVersion: String,
        sourceProvenance: String,
        databaseVersion: String
    ) {
        self.kilocalories = kilocalories
        self.proteinGrams = proteinGrams
        self.carbohydratesGrams = carbohydratesGrams
        self.fatGrams = fatGrams
        self.fiberGrams = fiberGrams
        self.gramsUsed = gramsUsed
        self.calculationVersion = calculationVersion
        self.sourceProvenance = sourceProvenance
        self.databaseVersion = databaseVersion
    }
}
