import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-019. Food is 100 kcal per 100 g (TEST VALUE), so grams logged = kcal.
@MainActor
final class SpokenSummaryTests: XCTestCase {
    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )
    private let moment = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore(goal: Decimal?) throws -> MealStore {
        let date = moment
        let now: @Sendable () -> Date = { date }
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]), logger: MealLogger(now: now), now: now)
        if let goal { try store.saveDailyGoal(DailyGoal(kilocalories: goal)) }
        return store
    }

    func testNothingLoggedToday() throws {
        XCTAssertEqual(try makeStore(goal: 1800).spokenTodaySummary(), "You haven't logged anything today.")
    }

    func testWithGoalAndPluralMeals() throws {
        let store = try makeStore(goal: 1800)
        try store.log(food: food, amount: .grams(300))
        try store.log(food: food, amount: .grams(156))
        XCTAssertEqual(store.spokenTodaySummary(), "You've had 456 of 1,800 kcal today in 2 meals.")
    }

    func testWithoutGoalAndSingularMeal() throws {
        let store = try makeStore(goal: nil)
        try store.log(food: food, amount: .grams(250))
        XCTAssertEqual(store.spokenTodaySummary(), "You've had 250 kcal today in 1 meal.")
    }

    func testPluralCountsUseDistinctLocalizedKeys() {
        XCTAssertTrue(SpokenSummary.today(kilocalories: 1, mealCount: 1, goal: nil).contains("1 meal"))
        XCTAssertTrue(SpokenSummary.today(kilocalories: 1, mealCount: 2, goal: nil).contains("2 meals"))
    }

    func testDecimalFormattingPreservesDecimalInput() {
        XCTAssertEqual(MealFormatting.grams(Decimal(string: "12.5")!), "12.5 g")
        XCTAssertEqual(MealFormatting.kcal(Decimal(string: "1234.5")!), "1,234")
    }

    func testMissingTranslationUsesEnglishFallback() {
        XCTAssertEqual(
            String(localized: "test.missing-translation", defaultValue: "English fallback", bundle: Bundle(for: Self.self)),
            "English fallback"
        )
    }

    func testOverGoalIsStatedPlainly() throws {
        let store = try makeStore(goal: 500)
        try store.log(food: food, amount: .grams(650))
        XCTAssertEqual(
            store.spokenTodaySummary(),
            "You've had 650 of 500 kcal today in 1 meal. That's 150 kcal over your goal."
        )
    }

    func testLastMealAndSentences() throws {
        let store = try makeStore(goal: nil)
        XCTAssertNil(store.lastMeal)
        try store.log(food: food, amount: .grams(100))
        try store.log(food: food, amount: .grams(200))
        let last = try XCTUnwrap(store.lastMeal)
        XCTAssertEqual(last.result.kilocalories, 200, "newest meal first")
        XCTAssertEqual(SpokenSummary.loggedAgain(last), "Logged Test food (TEST VALUE) again: 200 kcal.")
        XCTAssertEqual(
            SpokenSummary.confirmLogAgain(last),
            "Log Test food (TEST VALUE) again (200.0 g, 200 kcal)?"
        )
    }

    func testRelogAddsOneMealWithTheSameNutrition() throws {
        let store = try makeStore(goal: nil)
        try store.log(food: food, amount: .grams(200))
        try store.relog(try XCTUnwrap(store.lastMeal))
        XCTAssertEqual(store.meals.count, 2)
        XCTAssertEqual(store.meals[0].result.kilocalories, store.meals[1].result.kilocalories)
        XCTAssertNotEqual(store.meals[0].id, store.meals[1].id)
    }
}
