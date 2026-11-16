import Foundation

/// Optional daily targets. A missing target is deliberately not treated as zero.
public struct DailyGoal: Sendable, Codable, Equatable {
    public var kilocalories: Decimal?
    public var proteinGrams: Decimal?
    public var carbohydratesGrams: Decimal?
    public var fatGrams: Decimal?

    public init(kilocalories: Decimal? = nil, proteinGrams: Decimal? = nil,
                carbohydratesGrams: Decimal? = nil, fatGrams: Decimal? = nil) {
        self.kilocalories = kilocalories
        self.proteinGrams = proteinGrams
        self.carbohydratesGrams = carbohydratesGrams
        self.fatGrams = fatGrams
    }
}

/// A sum of already-calculated meal results for one local calendar day.
public struct DailyNutritionSummary: Sendable, Equatable {
    public let kilocalories: Decimal
    public let proteinGrams: Decimal
    public let carbohydratesGrams: Decimal
    public let fatGrams: Decimal
    public let fiberGrams: Decimal

    public init(meals: [MealEntry]) {
        kilocalories = meals.reduce(0) { $0 + $1.result.kilocalories }
        proteinGrams = meals.reduce(0) { $0 + $1.result.proteinGrams }
        carbohydratesGrams = meals.reduce(0) { $0 + $1.result.carbohydratesGrams }
        fatGrams = meals.reduce(0) { $0 + $1.result.fatGrams }
        fiberGrams = meals.reduce(0) { $0 + $1.result.fiberGrams }
    }
}

/// Storage abstraction for the user's local daily targets.
public protocol DailyGoalRepository: Sendable {
    func dailyGoal() throws -> DailyGoal
    func saveDailyGoal(_ goal: DailyGoal) throws
}
