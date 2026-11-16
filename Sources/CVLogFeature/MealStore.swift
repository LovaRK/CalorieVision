import Foundation
import Observation
import CVDomain

/// MainActor-bound, observable store the UI reads and writes. Delegates
/// storage to a `MealRepository`, food lookup to a `FoodRepository`, and
/// calculation to a `MealLogger`.
@MainActor
@Observable
public final class MealStore {
    @ObservationIgnored private let repository: MealRepository
    @ObservationIgnored private let foodRepository: FoodRepository
    @ObservationIgnored private let logger: MealLogger

    public private(set) var meals: [MealEntry]

    public init(
        repository: MealRepository = InMemoryMealRepository(),
        foodRepository: FoodRepository = InMemoryFoodRepository(foods: []),
        logger: MealLogger = MealLogger()
    ) {
        self.repository = repository
        self.foodRepository = foodRepository
        self.logger = logger
        self.meals = repository.allMeals().sorted { $0.createdAt > $1.createdAt }
    }

    public func log(food: FoodRecord, amount: NutritionAmount) throws {
        let meal = try logger.makeMeal(food: food, amount: amount)
        repository.add(meal)
        refresh()
    }

    public func relog(_ meal: MealEntry) throws {
        guard let currentFood = foodRepository.food(id: meal.food.id) else {
            throw MealLoggingError.foodNotFound(meal.food.id)
        }
        let newMeal = try logger.makeMeal(food: currentFood, amount: meal.amount)
        repository.add(newMeal)
        refresh()
    }

    public func preview(food: FoodRecord, amount: NutritionAmount) -> NutritionResult? {
        logger.preview(food: food, amount: amount)
    }

    private func refresh() {
        meals = repository.allMeals().sorted { $0.createdAt > $1.createdAt }
    }
}
