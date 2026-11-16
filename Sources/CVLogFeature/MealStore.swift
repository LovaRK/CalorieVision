import Foundation
import Observation
import CVDomain

/// MainActor-bound, observable store the UI reads and writes. Delegates
/// storage to a `MealRepository`, food lookup to a `FoodRepository`, and
/// calculation to a `MealLogger`.
///
/// Storage is throwing: a failed save or load is surfaced in `storeError`
/// rather than silently treated as success.
@MainActor
@Observable
public final class MealStore {
    @ObservationIgnored private let repository: MealRepository
    @ObservationIgnored private let foodRepository: FoodRepository
    @ObservationIgnored private let logger: MealLogger

    /// The food catalog (your foods + reference data), for features such as photo
    /// recognition that turn guesses into foods the user can pick.
    public nonisolated var catalog: any FoodRepository { foodRepository }

    public private(set) var meals: [MealEntry]
    public private(set) var storeError: String?

    public init(
        repository: MealRepository = InMemoryMealRepository(),
        foodRepository: FoodRepository,
        logger: MealLogger = MealLogger()
    ) {
        self.repository = repository
        self.foodRepository = foodRepository
        self.logger = logger
        do {
            self.meals = try repository.allMeals()
        } catch {
            self.meals = []
            self.storeError = error.localizedDescription
        }
    }

    /// Reports a persistence failure that happened before the store existed
    /// (e.g. the SQLite database could not be opened at app launch).
    public func reportPersistenceFailure(_ message: String) {
        storeError = message
    }

    public func log(food: FoodRecord, amount: NutritionAmount) throws {
        let meal = try logger.makeMeal(food: food, amount: amount)
        do {
            try repository.add(meal)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    public func relog(_ meal: MealEntry) throws {
        guard let currentFood = try foodRepository.food(id: meal.food.id) else {
            throw MealLoggingError.foodNotFound(meal.food.id)
        }
        let newMeal = try logger.makeMeal(food: currentFood, amount: meal.amount)
        do {
            try repository.add(newMeal)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    public func preview(food: FoodRecord, amount: NutritionAmount) -> NutritionResult? {
        logger.preview(food: food, amount: amount)
    }

    /// Foods matching `query` (featured foods when empty). A catalog failure
    /// is surfaced in `storeError` and yields no results instead of crashing.
    public func searchFoods(_ query: String, limit: Int = 50) -> [FoodRecord] {
        do {
            return try foodRepository.search(query, limit: limit)
        } catch {
            storeError = error.localizedDescription
            return []
        }
    }

    // MARK: - Packaged foods (barcode / label)

    /// The food the user previously linked to `barcode`, if any.
    public func food(forBarcode barcode: GTIN) -> FoodRecord? {
        guard let userFoods = foodRepository as? any UserFoodRepository else { return nil }
        do {
            return try userFoods.food(forBarcode: barcode)
        } catch {
            storeError = error.localizedDescription
            return nil
        }
    }

    /// Saves a food created from a label (and links its barcode) so the next scan
    /// resolves offline. Throws if this store has no user-food storage.
    public func saveUserFood(_ food: FoodRecord, barcode: GTIN?) throws {
        guard let userFoods = foodRepository as? any UserFoodRepository else {
            throw MealLoggingError.userFoodsUnavailable
        }
        try userFoods.save(food, barcode: barcode)
    }

    /// Reloads meals from the repository. Clears `storeError` on success.
    public func refresh() {
        do {
            meals = try repository.allMeals()
            storeError = nil
        } catch {
            storeError = error.localizedDescription
        }
    }

    public func clearError() {
        storeError = nil
    }
}