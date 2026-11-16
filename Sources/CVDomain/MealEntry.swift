import Foundation

/// A saved meal: a food snapshot, the amount logged, the calculated result,
/// and when it was logged.
public struct MealEntry: Sendable, Codable, Equatable, Identifiable {
    public let id: UUID
    public let food: FoodRecord
    public let amount: NutritionAmount
    public let result: NutritionResult
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        food: FoodRecord,
        amount: NutritionAmount,
        result: NutritionResult,
        createdAt: Date
    ) {
        self.id = id
        self.food = food
        self.amount = amount
        self.result = result
        self.createdAt = createdAt
    }
}
