import Foundation

/// What one saved meal writes to Apple Health (ADR-016). Values are the meal's
/// saved, already-calculated result; nothing is recalculated here.
public struct HealthMealRecord: Sendable, Equatable {
    public let mealID: UUID
    public let date: Date
    public let name: String
    public let kilocalories: Decimal
    public let proteinGrams: Decimal
    public let carbohydratesGrams: Decimal
    public let fatGrams: Decimal
    public let fiberGrams: Decimal
    /// Changes whenever anything written to Health changes, so edits are detected.
    public let fingerprint: String

    public init(meal: MealEntry) {
        mealID = meal.id
        date = meal.createdAt
        name = meal.food.name
        let result = meal.result
        kilocalories = result.kilocalories
        proteinGrams = result.proteinGrams
        carbohydratesGrams = result.carbohydratesGrams
        fatGrams = result.fatGrams
        fiberGrams = result.fiberGrams
        fingerprint = [
            meal.food.name, "\(result.kilocalories)", "\(result.proteinGrams)",
            "\(result.carbohydratesGrams)", "\(result.fatGrams)", "\(result.fiberGrams)",
            "\(Int64((meal.createdAt.timeIntervalSince1970 * 1000).rounded()))"
        ].joined(separator: "|")
    }
}

/// The difference between the meals in the app and what was last written to Health.
/// Pure, so it can be tested without HealthKit.
public struct HealthSyncPlan: Sendable, Equatable {
    /// New or edited meals to write (an edited meal's old entry is replaced).
    public let toWrite: [HealthMealRecord]
    /// Meals that were written before but no longer exist in the app.
    public let toRemove: [UUID]

    public var isEmpty: Bool { toWrite.isEmpty && toRemove.isEmpty }

    /// - Parameters:
    ///   - meals: current meals in the app.
    ///   - written: fingerprints of what was last written, by meal ID.
    ///   - since: only meals logged on or after this date are written; older ones
    ///     are never back-filled into Health.
    public init(meals: [MealEntry], written: [UUID: String], since: Date) {
        let records = meals.filter { $0.createdAt >= since }.map(HealthMealRecord.init)
        toWrite = records
            .filter { written[$0.mealID] != $0.fingerprint }
            .sorted { $0.date < $1.date }
        let current = Set(meals.map(\.id))
        toRemove = written.keys.filter { !current.contains($0) }.sorted { $0.uuidString < $1.uuidString }
    }
}
