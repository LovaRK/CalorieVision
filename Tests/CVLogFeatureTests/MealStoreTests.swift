import Foundation
import XCTest
import CVDomain
import CVLogFeature

final class MealStoreTests: XCTestCase {

    private func makeFood(
        id: String = "test-food",
        name: String = "Test Food (TEST VALUE)",
        kcal: String = "200"
    ) -> FoodRecord {
        FoodRecord(
            id: FoodID(id),
            name: name,
            kilocaloriesPer100g: Decimal(string: kcal)!,
            proteinPer100g: Decimal(string: "10")!,
            carbohydratesPer100g: Decimal(string: "20")!,
            fatPer100g: Decimal(string: "5")!,
            fiberPer100g: Decimal(string: "2")!,
            servings: [],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        )
    }

    @MainActor
    func testLogAddsMealWithCorrectResult() throws {
        let fixed = Date(timeIntervalSince1970: 1000)
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { fixed }))

        try store.log(food: makeFood(), amount: .grams(150))

        XCTAssertEqual(store.meals.count, 1)
        XCTAssertEqual(store.meals[0].result.kilocalories, Decimal(string: "300"))
        XCTAssertEqual(store.meals[0].createdAt, fixed)
    }

    @MainActor
    func testRelogUsesCurrentFoodNotSnapshot() throws {
        let clock = SequenceClock([
            Date(timeIntervalSince1970: 1000),  // First log gets this time
            Date(timeIntervalSince1970: 1001)   // Relog gets this later time
        ])
        let current = makeFood(name: "Current (TEST VALUE)", kcal: "400")
        let store = MealStore(
            foodRepository: InMemoryFoodRepository(foods: [current]),
            logger: MealLogger(now: { clock.next() })
        )

        // Log a snapshot whose numbers differ from the current food (same id).
        let snapshot = makeFood(name: "Old Snapshot (TEST VALUE)", kcal: "200")
        try store.log(food: snapshot, amount: .grams(100))
        let meal = store.meals[0]
        XCTAssertEqual(meal.result.kilocalories, Decimal(string: "200"))

        try store.relog(meal)

        XCTAssertEqual(store.meals.count, 2)
        // Relog produces newer entry, should be first (newest first)
        XCTAssertEqual(store.meals[0].result.kilocalories, Decimal(string: "400"))
        XCTAssertEqual(store.meals[0].food.name, "Current (TEST VALUE)")
        XCTAssertEqual(store.meals[1].result.kilocalories, Decimal(string: "200"))
        XCTAssertEqual(store.meals[1].food.name, "Old Snapshot (TEST VALUE)")
    }

    @MainActor
    func testRelogThrowsWhenFoodMissing() throws {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { Date(timeIntervalSince1970: 1000) }))
        try store.log(food: makeFood(), amount: .grams(100))
        let meal = store.meals[0]

        do {
            try store.relog(meal)
            XCTFail("expected a foodNotFound error")
        } catch {
            XCTAssertEqual(error as? MealLoggingError, .foodNotFound(meal.food.id))
        }
    }

    @MainActor
    func testLogThrowsOnNegativeAmount() {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { Date(timeIntervalSince1970: 1000) }))

        do {
            try store.log(food: makeFood(), amount: .grams(-5))
            XCTFail("expected an error for a negative amount")
        } catch {
            // expected
        }
    }

    @MainActor
    func testMealsSortedNewestFirst() throws {
        let clock = SequenceClock([
            Date(timeIntervalSince1970: 1000),
            Date(timeIntervalSince1970: 2000)
        ])
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { clock.next() }))

        try store.log(food: makeFood(), amount: .grams(100))
        try store.log(food: makeFood(), amount: .grams(100))

        XCTAssertEqual(store.meals.count, 2)
        XCTAssertEqual(store.meals[0].createdAt, Date(timeIntervalSince1970: 2000))
        XCTAssertEqual(store.meals[1].createdAt, Date(timeIntervalSince1970: 1000))
    }

    @MainActor
    func testEditRecalculatesAndKeepsIdentityAndDate() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { date }))
        try store.log(food: makeFood(kcal: "200"), amount: .grams(100))
        let saved = try XCTUnwrap(store.meals.first)
        try store.edit(saved, food: makeFood(kcal: "400"), amount: .grams(150))
        let edited = try XCTUnwrap(store.meals.first)
        XCTAssertEqual(edited.id, saved.id)
        XCTAssertEqual(edited.createdAt, saved.createdAt)
        XCTAssertEqual(edited.result.kilocalories, 600)
    }

    @MainActor
    func testDeleteRemovesMealAndTodaySummaryUsesLocalDay() throws {
        let today = Date(timeIntervalSince1970: 1_800_000_000)
        let clock = SequenceClock([today, today.addingTimeInterval(-86_400)])
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), logger: MealLogger(now: { clock.next() }), now: { today })
        try store.log(food: makeFood(kcal: "200"), amount: .grams(100))
        try store.log(food: makeFood(kcal: "200"), amount: .grams(100))
        XCTAssertEqual(store.todaySummary().kilocalories, 200)
        try store.delete(try XCTUnwrap(store.meals.first))
        XCTAssertEqual(store.meals.count, 1)
    }

    @MainActor
    func testDailyGoalRoundTripsThroughStore() throws {
        let goals = InMemoryDailyGoalRepository()
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []), goals: goals)
        let goal = DailyGoal(kilocalories: 2000, proteinGrams: 120, carbohydratesGrams: 250, fatGrams: 70)
        try store.saveDailyGoal(goal)
        XCTAssertEqual(store.dailyGoal, goal)
    }

    @MainActor
    func testDailyGoalRejectsValuesOutsideApprovedRanges() throws {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []))
        XCTAssertThrowsError(try store.saveDailyGoal(DailyGoal(kilocalories: 499))) { error in
            XCTAssertEqual(error as? DailyGoalError, .caloriesOutOfRange)
        }
        XCTAssertNil(store.storeError)
        XCTAssertThrowsError(try store.saveDailyGoal(DailyGoal(proteinGrams: 1_001))) { error in
            XCTAssertEqual(error as? DailyGoalError, .macroOutOfRange)
        }
        XCTAssertNoThrow(try store.saveDailyGoal(DailyGoal(kilocalories: 500, proteinGrams: 1, carbohydratesGrams: 1_000, fatGrams: 1_000)))
    }

    private final class SequenceClock: @unchecked Sendable {
        private var values: [Date]
        init(_ values: [Date]) { self.values = values }
        func next() -> Date { values.isEmpty ? Date() : values.removeFirst() }
    }
}
