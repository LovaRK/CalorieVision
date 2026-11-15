import CVDomain

/// Calculates deterministic nutrition totals from a food record and an amount.
///
/// Note: this adds `throws` relative to the PRD v3.2 §11.1 signature so that
/// invalid amounts and unknown servings can be rejected deterministically
/// instead of silently producing nonsense (see ADR-005).
public protocol NutritionCalculating: Sendable {
    func calculate(food: FoodRecord, amount: NutritionAmount) throws -> NutritionResult
}
