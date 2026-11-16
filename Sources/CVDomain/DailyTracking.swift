import Foundation

/// Optional daily targets. A missing target is deliberately not treated as zero.
public struct DailyGoal: Sendable, Codable, Equatable {
    public static let calorieRange = Decimal(500)...Decimal(10_000)
    public static let macroRange = Decimal(1)...Decimal(1_000)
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

    public func validate() throws {
        if let kilocalories, !Self.calorieRange.contains(kilocalories) { throw DailyGoalError.caloriesOutOfRange }
        if [proteinGrams, carbohydratesGrams, fatGrams].compactMap({ $0 }).contains(where: { !Self.macroRange.contains($0) }) { throw DailyGoalError.macroOutOfRange }
    }
}

public enum DailyGoalError: Error, Equatable, LocalizedError {
    case caloriesOutOfRange, macroOutOfRange
    public var errorDescription: String? {
        switch self {
        case .caloriesOutOfRange: return "Calories must be between 500 and 10,000 kcal."
        case .macroOutOfRange: return "Protein, carbs, and fat must each be between 1 and 1,000 g."
        }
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
