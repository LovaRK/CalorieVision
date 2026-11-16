import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-025: the store shows the readable meals and says how many it could not read.
@MainActor
final class ResilientLoadTests: XCTestCase {
    private final class PartlyDamagedRepository: MealRepository {
        var good: [MealEntry]
        var damaged: [String]
        init(good: [MealEntry], damaged: [String]) { self.good = good; self.damaged = damaged }
        func allMeals() throws -> [MealEntry] { throw MealRepositoryError.mealNotFound(UUID()) }
        func loadMeals() throws -> MealLoadResult { MealLoadResult(meals: good, unreadable: damaged) }
        func add(_ meal: MealEntry) throws { good.insert(meal, at: 0) }
        func replace(_ meal: MealEntry) throws {}
        func delete(id: UUID) throws {}
    }

    private let food = FoodRecord(
        id: FoodID("t"), name: "T (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 1,
        carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    private func meal(_ kcal: Decimal) throws -> MealEntry {
        try MealLogger().makeMeal(food: food, amount: .grams(kcal))
    }

    func testReadableMealsStayVisibleAndTheStoreExplainsTheRest() throws {
        let repository = PartlyDamagedRepository(good: [try meal(100), try meal(200)], damaged: ["abc"])
        let store = MealStore(repository: repository, foodRepository: InMemoryFoodRepository(foods: [food]))
        XCTAssertEqual(store.meals.count, 2, "one damaged meal does not empty the history")
        XCTAssertEqual(store.todaySummary().kilocalories, 300)
        let message = try XCTUnwrap(store.storeError)
        XCTAssertTrue(message.contains("1 saved meal could not be read and is not shown"))
        XCTAssertTrue(message.contains("The rest of your history is safe"))
        XCTAssertTrue(message.contains("abc"))
    }

    func testPluralWordingAndNoMessageWhenAllReadable() throws {
        XCTAssertNil(MealStore.unreadableMessage([]))
        let text = try XCTUnwrap(MealStore.unreadableMessage(["a", "b", "c"]))
        XCTAssertTrue(text.contains("3 saved meals could not be read and are not shown"))
    }

    func testLoggingStillWorksAndTheWarningStaysWhileRowsAreDamaged() throws {
        let repository = PartlyDamagedRepository(good: [try meal(100)], damaged: ["abc"])
        let store = MealStore(repository: repository, foodRepository: InMemoryFoodRepository(foods: [food]))
        try store.log(food: food, amount: .grams(50))
        XCTAssertEqual(store.meals.count, 2)
        XCTAssertNotNil(store.storeError, "the user keeps being told some meals are hidden")
    }
}
