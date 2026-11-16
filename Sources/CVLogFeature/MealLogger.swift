import Foundation
import CVDomain
import CVNutrition

/// Turns a food + amount into a `MealEntry` by running it through the
/// deterministic `NutritionCalculator`. Relog always recalculates.
public struct MealLogger: Sendable {
    private let calculator: any NutritionCalculating
    private let now: @Sendable () -> Date

    public init(
        calculator: any NutritionCalculating = NutritionCalculator(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.calculator = calculator
        self.now = now
    }

    public func makeMeal(food: FoodRecord, amount: NutritionAmount) throws -> MealEntry {
        try makeMeal(food: food, amount: amount, id: UUID(), createdAt: now().roundedToMilliseconds)
    }

    /// Calculates a replacement for a previously logged meal without changing its
    /// identity or local-day membership.
    public func makeMeal(food: FoodRecord, amount: NutritionAmount, id: UUID, createdAt: Date) throws -> MealEntry {
        let result = try calculator.calculate(food: food, amount: amount)
        return MealEntry(
            id: id,
            food: food,
            amount: amount,
            result: result,
            createdAt: createdAt.roundedToMilliseconds
        )
    }

    /// Non-throwing preview of the nutrition result for a food + amount.
    /// Returns `nil` when the amount is invalid.
    public func preview(food: FoodRecord, amount: NutritionAmount) -> NutritionResult? {
        try? calculator.calculate(food: food, amount: amount)
    }
}
