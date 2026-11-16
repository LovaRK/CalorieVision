import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-022.
@MainActor
final class DisplayUnitsTests: XCTestCase {
    private let metric = DisplayUnits.standard
    private let kilojoules = DisplayUnits(energy: .kilojoules, weight: .grams)
    private let ounces = DisplayUnits(energy: .kilocalories, weight: .ounces)

    func testDefaultIsUnchangedKilocaloriesAndGrams() {
        XCTAssertEqual(metric.energy(456), "456 kcal")
        XCTAssertEqual(metric.foodWeight(27), "27.0 g")
    }

    func testKilojoulesUseExactFactorAndRoundHalfUp() {
        XCTAssertEqual(kilojoules.energy(100), "418 kJ")      // 418.4
        XCTAssertEqual(kilojoules.energy(1), "4 kJ")          // 4.184
        XCTAssertEqual(kilojoules.energy(Decimal(string: "0.125")!), "1 kJ") // 0.523
        XCTAssertEqual(kilojoules.energy(Decimal(string: "1.5")!), "6 kJ")   // 6.276
        XCTAssertEqual(kilojoules.energy(456), "1,908 kJ")    // 1907.904
        XCTAssertEqual(kilojoules.energy(0), "0 kJ")
    }

    func testChartAmountsUseTheChosenUnitUnrounded() {
        XCTAssertEqual(metric.energyAmount(300), 300)
        XCTAssertEqual(kilojoules.energyAmount(300), Decimal(string: "1255.2")!)
        XCTAssertEqual(ounces.energyAmount(300), 300, "weight never affects energy")
    }

    func testOuncesUseTheExactDefinition() {
        XCTAssertEqual(ounces.foodWeight(Decimal(string: "28.349523125")!), "1.00 oz")
        XCTAssertEqual(ounces.foodWeight(250), "8.82 oz")
        XCTAssertEqual(ounces.foodWeight(27), "0.95 oz")
        XCTAssertEqual(ounces.foodWeight(0), "0.00 oz")
    }

    func testEnergyAndWeightAreIndependent() {
        let both = DisplayUnits(energy: .kilojoules, weight: .ounces)
        XCTAssertEqual(both.energy(100), "418 kJ")
        XCTAssertEqual(both.foodWeight(100), "3.53 oz")
        XCTAssertEqual(kilojoules.foodWeight(100), "100.0 g")
        XCTAssertEqual(ounces.energy(100), "100 kcal")
    }

    func testAmountLabelFollowsWeightUnitButServingsDoNot() {
        let food = FoodRecord(
            id: FoodID("t"), name: "T (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 1,
            carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        XCTAssertEqual(MealFormatting.amount(.grams(250), food: food), "250.0 g")
        XCTAssertEqual(MealFormatting.amount(.grams(250), food: food, units: ounces), "8.82 oz")
    }

    func testConversionIsDisplayOnlyAndNeverChangesSavedNumbers() throws {
        let food = FoodRecord(
            id: FoodID("t"), name: "T (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
            carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]))
        try store.log(food: food, amount: .grams(250))
        let before = try XCTUnwrap(store.meals.first).result
        store.setDisplayUnits(DisplayUnits(energy: .kilojoules, weight: .ounces))
        XCTAssertEqual(try XCTUnwrap(store.meals.first).result, before)
        XCTAssertEqual(store.todaySummary().kilocalories, 250)
    }

    func testStoreReportsUnitChangesOnceAndRoundTripsThroughJSON() throws {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: []))
        var seen: [DisplayUnits] = []
        store.onDisplayUnitsChanged = { seen.append($0) }
        store.setDisplayUnits(.standard) // unchanged: no callback
        store.setDisplayUnits(kilojoules)
        store.setDisplayUnits(kilojoules) // unchanged again
        XCTAssertEqual(seen, [kilojoules])
        let decoded = try JSONDecoder().decode(DisplayUnits.self, from: JSONEncoder().encode(kilojoules))
        XCTAssertEqual(decoded, kilojoules)
    }
}
