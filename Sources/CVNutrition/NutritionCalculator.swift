import Foundation
import CVDomain

/// Deterministic, Decimal-based nutrition calculator.
///
/// All arithmetic uses `Decimal` (never binary floating point) and every
/// output is rounded half-up: kilocalories to whole numbers, macronutrients
/// and `gramsUsed` to 0.1 g.
public struct NutritionCalculator: NutritionCalculating {
    public static let calculationVersion = "1.0.0"

    public init() {}

    public func calculate(food: FoodRecord, amount: NutritionAmount) throws -> NutritionResult {
        let grams = try resolvedGrams(for: food, amount: amount)
        try validate(food)

        let factor = grams / 100

        return NutritionResult(
            kilocalories: Self.round(food.kilocaloriesPer100g * factor, scale: 0),
            proteinGrams: Self.round(food.proteinPer100g * factor, scale: 1),
            carbohydratesGrams: Self.round(food.carbohydratesPer100g * factor, scale: 1),
            fatGrams: Self.round(food.fatPer100g * factor, scale: 1),
            fiberGrams: Self.round(food.fiberPer100g * factor, scale: 1),
            gramsUsed: Self.round(grams, scale: 1),
            calculationVersion: Self.calculationVersion,
            sourceProvenance: food.sourceProvenance,
            databaseVersion: food.databaseVersion
        )
    }

    private func resolvedGrams(for food: FoodRecord, amount: NutritionAmount) throws -> Decimal {
        switch amount {
        case .grams(let grams):
            guard grams >= 0 else { throw NutritionCalculatorError.negativeAmount }
            return grams
        case .servings(let count, let servingID):
            guard count > 0 else { throw NutritionCalculatorError.nonPositiveServingCount }
            guard let serving = food.servings.first(where: { $0.id == servingID }) else {
                throw NutritionCalculatorError.unknownServingID(servingID)
            }
            guard serving.grams > 0 else { throw NutritionCalculatorError.nonPositiveServingGrams(servingID) }
            return count * serving.grams
        }
    }

    private func validate(_ food: FoodRecord) throws {
        try requireNonNegative(food.kilocaloriesPer100g, "kilocaloriesPer100g")
        try requireNonNegative(food.proteinPer100g, "proteinPer100g")
        try requireNonNegative(food.carbohydratesPer100g, "carbohydratesPer100g")
        try requireNonNegative(food.fatPer100g, "fatPer100g")
        try requireNonNegative(food.fiberPer100g, "fiberPer100g")
    }

    private func requireNonNegative(_ value: Decimal, _ field: String) throws {
        guard value >= 0 else { throw NutritionCalculatorError.invalidFoodRecord(field) }
    }

    /// Rounds a non-negative Decimal half-up. `.plain` is round-half-away-from-zero,
    /// which equals round-half-up for the non-negative values produced here.
    private static func round(_ value: Decimal, scale: Int) -> Decimal {
        var result = Decimal()
        var input = value
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }
}
