import Foundation
import XCTest
import CVDomain
import CVNutrition

/// ADR-013. Cup weights below are the USDA FNDDS values in the bundled database
/// (Dal 1 cup = 240 g; rice "1 cup, cooked" = 163 g). Nutrient values are TEST VALUES.
final class HouseholdMeasuresTests: XCTestCase {
    private func dec(_ s: String) -> Decimal { Decimal(string: s)! }

    private func food(_ servings: [Serving], kcal: String = "100") -> FoodRecord {
        FoodRecord(id: FoodID("fdc:1"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: dec(kcal),
                   proteinPer100g: 1, carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1,
                   servings: servings, sourceProvenance: "TEST VALUE", databaseVersion: "t")
    }

    private func grams(_ food: FoodRecord, _ id: ServingID) -> Decimal? {
        food.servings.first { $0.id == id }?.grams
    }

    func testDalCupGivesKatoriHalfCupAndTablespoon() {
        let dal = HouseholdMeasures.augment(food([Serving(id: "p1", name: "1 cup", grams: 240)]))
        // 240 × 150 / 236.5882365 = 152.17 → 152; 240 / 2 = 120; 240 × 15 / 236.588 = 15.2 → 15
        XCTAssertEqual(grams(dal, HouseholdMeasures.katoriID), 152)
        XCTAssertEqual(grams(dal, HouseholdMeasures.halfCupID), 120)
        XCTAssertEqual(grams(dal, HouseholdMeasures.tablespoonID), 15)
        XCTAssertEqual(dal.servings.first?.id, "p1", "USDA servings stay first")
        XCTAssertEqual(dal.servings.map(\.name), ["1 cup", "1 katori (150 ml)", "½ cup", "1 tablespoon (15 ml)"])
    }

    func testCookedRiceRoundsHalfUp() {
        let rice = HouseholdMeasures.augment(food([Serving(id: "p1", name: "1 cup, cooked", grams: 163)]))
        XCTAssertEqual(grams(rice, HouseholdMeasures.katoriID), 103)   // 103.35
        XCTAssertEqual(grams(rice, HouseholdMeasures.halfCupID), 82)   // 81.5 → 82
        XCTAssertEqual(grams(rice, HouseholdMeasures.tablespoonID), 10) // 10.33
    }

    func testCalculatorUsesKatori() throws {
        let dal = HouseholdMeasures.augment(food([Serving(id: "p1", name: "1 cup", grams: 240)], kcal: "145"))
        let result = try NutritionCalculator().calculate(
            food: dal, amount: .servings(count: dec("1.5"), servingID: HouseholdMeasures.katoriID))
        XCTAssertEqual(result.gramsUsed, 228)       // 1.5 × 152
        XCTAssertEqual(result.kilocalories, 331)    // 228 × 1.45 = 330.6 → 331
    }

    func testFoodsWithoutAWholeCupAreUnchanged() {
        for name in ["1 item", "1/2 cup", "1 cupcake", "1 cubic inch"] {
            let f = food([Serving(id: "p1", name: name, grams: 38)])
            XCTAssertEqual(HouseholdMeasures.augment(f), f, name)
        }
        XCTAssertEqual(HouseholdMeasures.augment(food([])), food([]))
    }

    func testAcceptedCupNames() {
        for name in ["1 cup", "1 cup, cooked", "1 cup (8 fl oz)", "1 CUP, chopped"] {
            let f = HouseholdMeasures.augment(food([Serving(id: "p1", name: name, grams: 200)]))
            XCTAssertNotNil(grams(f, HouseholdMeasures.katoriID), name)
        }
    }

    func testExistingTablespoonOrHalfCupIsNotDuplicated() {
        let f = HouseholdMeasures.augment(food([
            Serving(id: "p1", name: "1 cup", grams: 240),
            Serving(id: "p2", name: "1 tbsp", grams: 14),
            Serving(id: "p3", name: "1/2 cup", grams: 118),
        ]))
        XCTAssertNil(grams(f, HouseholdMeasures.tablespoonID))
        XCTAssertNil(grams(f, HouseholdMeasures.halfCupID))
        XCTAssertEqual(grams(f, HouseholdMeasures.katoriID), 152)
    }

    func testAugmentIsIdempotent() {
        let once = HouseholdMeasures.augment(food([Serving(id: "p1", name: "1 cup", grams: 240)]))
        XCTAssertEqual(HouseholdMeasures.augment(once), once)
    }

    func testMeasuresUnderOneGramAreSkipped() {
        // A very light food: 1 cup = 10 g → tablespoon 0.6 g is dropped, katori 6 g kept.
        let f = HouseholdMeasures.augment(food([Serving(id: "p1", name: "1 cup", grams: 10)]))
        XCTAssertNil(grams(f, HouseholdMeasures.tablespoonID))
        XCTAssertEqual(grams(f, HouseholdMeasures.katoriID), 6)
    }
}
