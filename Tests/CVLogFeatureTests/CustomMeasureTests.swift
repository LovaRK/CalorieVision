import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-023. Food is 145 kcal per 100 g (TEST VALUE).
@MainActor
final class CustomMeasureTests: XCTestCase {
    private let dal = FoodRecord(
        id: FoodID("dal"), name: "Dal (TEST VALUE)", kilocaloriesPer100g: 145, proteinPer100g: 9,
        carbohydratesPer100g: 20, fatPer100g: 3, fiberPer100g: 5,
        servings: [Serving(id: "cup", name: "1 cup", grams: 200)],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    private func makeStore(custom: CustomMeasureRepository = InMemoryCustomMeasureRepository()) -> MealStore {
        let foods = CombinedFoodRepository(
            user: InMemoryUserFoodRepository(), reference: InMemoryFoodRepository(foods: [dal]), custom: custom
        )
        return MealStore(foodRepository: foods, customMeasures: custom)
    }

    func testValidationRules() throws {
        XCTAssertEqual(try CustomMeasureRules.validate(name: "  my   katori ", grams: 180, existingNames: []), "my katori")
        XCTAssertThrowsError(try CustomMeasureRules.validate(name: "   ", grams: 180, existingNames: [])) {
            XCTAssertEqual($0 as? CustomMeasureError, .nameMissing)
        }
        XCTAssertThrowsError(
            try CustomMeasureRules.validate(name: String(repeating: "a", count: 41), grams: 180, existingNames: [])
        ) { XCTAssertEqual($0 as? CustomMeasureError, .nameTooLong) }
        for bad in [Decimal(0), Decimal(string: "0.5")!, 5001, -3] {
            XCTAssertThrowsError(try CustomMeasureRules.validate(name: "x", grams: bad, existingNames: [])) {
                XCTAssertEqual($0 as? CustomMeasureError, .gramsOutOfRange, "\(bad)")
            }
        }
        XCTAssertNoThrow(try CustomMeasureRules.validate(name: "x", grams: 1, existingNames: []))
        XCTAssertNoThrow(try CustomMeasureRules.validate(name: "x", grams: 5000, existingNames: []))
        XCTAssertThrowsError(try CustomMeasureRules.validate(name: "My Katori", grams: 180, existingNames: ["my katori"])) {
            XCTAssertEqual($0 as? CustomMeasureError, .duplicateName)
        }
    }

    func testAddedMeasureAppearsAsAServingOfThatFoodOnly() throws {
        let store = makeStore()
        try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        let refreshed = store.refreshedFood(dal)
        XCTAssertEqual(refreshed.servings.first?.name, "1 cup", "built-in measures stay first")
        let custom = refreshed.servings.filter { $0.id.rawValue.hasPrefix(CustomMeasure.servingPrefix) }
        XCTAssertEqual(custom.map(\.name), ["my katori"])
        XCTAssertEqual(custom.first?.grams, 180)
        XCTAssertEqual(refreshed.servings.last, custom.first, "custom measures come after the built-in ones")
        let found = try XCTUnwrap(store.searchFoods("dal").first)
        XCTAssertTrue(found.servings.contains { $0.name == "my katori" }, "search results carry it too")
    }

    func testCalculationUsesTheMeasureGramsExactly() throws {
        let store = makeStore()
        let measure = try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        let food = store.refreshedFood(dal)
        // 1.5 x 180 g = 270 g; 270 x 1.45 = 391.5 kcal, half-up gives 392.
        let amount = NutritionAmount.servings(count: Decimal(string: "1.5")!, servingID: measure.serving.id)
        let result = try XCTUnwrap(store.preview(food: food, amount: amount))
        XCTAssertEqual(result.gramsUsed, 270)
        XCTAssertEqual(result.kilocalories, 392)
    }

    func testDuplicateNamesAreRejectedIncludingBuiltInOnes() throws {
        let store = makeStore()
        try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        XCTAssertThrowsError(try store.addCustomMeasure(name: "MY KATORI", grams: 150, to: dal))
        XCTAssertThrowsError(try store.addCustomMeasure(name: "1 cup", grams: 150, to: dal), "same as a built-in")
        XCTAssertEqual(store.customMeasures(for: dal).count, 1)
    }

    func testDeleteRemovesItFromTheFood() throws {
        let store = makeStore()
        let measure = try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        try store.deleteCustomMeasure(measure)
        let remaining = store.refreshedFood(dal).servings
        XCTAssertFalse(remaining.contains { $0.id.rawValue.hasPrefix(CustomMeasure.servingPrefix) })
        XCTAssertEqual(remaining.first?.name, "1 cup")
    }

    func testLoggedMealKeepsItsSnapshotAfterTheMeasureIsDeleted() throws {
        let store = makeStore()
        let measure = try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        let food = store.refreshedFood(dal)
        try store.log(food: food, amount: .servings(count: 1, servingID: measure.serving.id))
        try store.deleteCustomMeasure(measure)
        let meal = try XCTUnwrap(store.meals.first)
        XCTAssertEqual(meal.result.gramsUsed, 180, "the saved result never changes")
        XCTAssertEqual(store.todaySummary().kilocalories, 261) // 180 x 1.45
        XCTAssertThrowsError(try store.relog(meal), "relog needs the measure; the error is shown, nothing is guessed")
        XCTAssertEqual(store.meals.count, 1)
    }

    func testMeasuresBelongToTheirFood() throws {
        let store = makeStore()
        try store.addCustomMeasure(name: "my katori", grams: 180, to: dal)
        let other = FoodRecord(
            id: FoodID("rice"), name: "Rice (TEST VALUE)", kilocaloriesPer100g: 130, proteinPer100g: 2,
            carbohydratesPer100g: 28, fatPer100g: 0, fiberPer100g: 0, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        XCTAssertTrue(store.customMeasures(for: other).isEmpty)
        XCTAssertFalse(store.refreshedFood(other).servings.contains { $0.name == "my katori" })
    }
}
