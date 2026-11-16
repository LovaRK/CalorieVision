import Foundation
import XCTest
import CVDomain
import CVNutrition
@testable import CVLogFeature

/// Portion v1 (ADR-013): half counts, last-used amount, household measures in the
/// catalog. TEST VALUES only.
@MainActor
final class PortionTests: XCTestCase {
    private func food(_ id: String, servings: [Serving] = []) -> FoodRecord {
        FoodRecord(id: FoodID(id), name: "Food \(id) (TEST VALUE)", kilocaloriesPer100g: 300, proteinPer100g: 1,
                   carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: servings,
                   sourceProvenance: "TEST VALUE", databaseVersion: "t")
    }

    private let roti = Serving(id: "small", name: "1 small chappatti or roti (6\")", grams: 27)

    func testCountFormatting() {
        XCTAssertEqual(MealFormatting.count(Decimal(string: "0.5")!), "½")
        XCTAssertEqual(MealFormatting.count(1), "1")
        XCTAssertEqual(MealFormatting.count(Decimal(string: "1.5")!), "1½")
        XCTAssertEqual(MealFormatting.count(Decimal(string: "2.5")!), "2½")
        XCTAssertEqual(MealFormatting.count(Decimal(string: "1.25")!), "1.25")
    }

    func testAmountTextShowsHalfPieces() {
        let f = food("r", servings: [roti])
        XCTAssertEqual(MealFormatting.amount(.servings(count: Decimal(string: "1.5")!, servingID: "small"), food: f),
                       "1½ x small chappatti or roti (6\")")
    }

    func testHalfRotiCalculates() throws {
        let f = food("r", servings: [roti])
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [f]))
        try store.log(food: f, amount: .servings(count: Decimal(string: "1.5")!, servingID: "small"))
        XCTAssertEqual(store.meals[0].result.gramsUsed, Decimal(string: "40.5"))
        XCTAssertEqual(store.meals[0].result.kilocalories, 122) // 40.5 × 3 = 121.5 → 122
    }

    func testLastAmountIsTheNewestForThatFood() throws {
        let r = food("r", servings: [roti]), d = food("d")
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [r, d]))
        XCTAssertNil(store.lastAmount(for: r))
        try store.log(food: r, amount: .servings(count: 2, servingID: "small"))
        try store.log(food: d, amount: .grams(150))
        try store.log(food: r, amount: .servings(count: 3, servingID: "small"))
        XCTAssertEqual(store.lastAmount(for: r), .servings(count: 3, servingID: "small"))
        XCTAssertEqual(store.lastAmount(for: d), .grams(150))
    }

    func testLastAmountIgnoresAServingTheFoodNoLongerHas() throws {
        let old = food("r", servings: [roti])
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [old]))
        try store.log(food: old, amount: .servings(count: 2, servingID: "small"))
        XCTAssertNil(store.lastAmount(for: food("r", servings: [])))
    }

    func testCatalogAddsMeasuresToReferenceFoodsOnly() throws {
        let cup = Serving(id: "p1", name: "1 cup", grams: 240)
        let reference = InMemoryFoodRepository(foods: [food("fdc:1", servings: [cup])])
        let user = InMemoryUserFoodRepository()
        try user.save(food("user:a", servings: [cup]), barcode: nil)
        let catalog = CombinedFoodRepository(user: user, reference: reference)

        let dal = try XCTUnwrap(catalog.food(id: FoodID("fdc:1")))
        XCTAssertTrue(dal.servings.contains { $0.id == HouseholdMeasures.katoriID })
        XCTAssertTrue(try catalog.search("", limit: 10).first { $0.id == FoodID("fdc:1") }!
            .servings.contains { $0.id == HouseholdMeasures.katoriID })
        let mine = try XCTUnwrap(catalog.food(id: FoodID("user:a")))
        XCTAssertFalse(mine.servings.contains { $0.id == HouseholdMeasures.katoriID },
                       "label foods keep exactly the servings printed on the label")
    }
}
