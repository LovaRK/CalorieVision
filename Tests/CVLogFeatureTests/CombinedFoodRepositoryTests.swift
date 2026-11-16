import Foundation
import XCTest
import CVDomain
import CVLogFeature

final class CombinedFoodRepositoryTests: XCTestCase {
    // TEST VALUES only.
    private func food(_ id: String, _ name: String) -> FoodRecord {
        FoodRecord(
            id: FoodID(id), name: name, kilocaloriesPer100g: 100, proteinPer100g: 1,
            carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "test"
        )
    }

    private lazy var reference = InMemoryFoodRepository(foods: [
        food("fdc:1", "Oats (TEST VALUE)"), food("fdc:2", "Rice (TEST VALUE)"),
    ])

    func testUserFoodsComeFirstThenReference() throws {
        let user = InMemoryUserFoodRepository()
        try user.save(food("user:a", "Masala oats (TEST VALUE)"), barcode: nil)
        let combined = CombinedFoodRepository(user: user, reference: reference)

        XCTAssertEqual(try combined.search("oats", limit: 10).map(\.id.rawValue), ["user:a", "fdc:1"])
        XCTAssertEqual(try combined.search("oats", limit: 1).map(\.id.rawValue), ["user:a"])
        XCTAssertEqual(try combined.search("", limit: 10).map(\.id.rawValue), ["user:a", "fdc:1", "fdc:2"])
    }

    func testLookupRoutesByIdPrefix() throws {
        let user = InMemoryUserFoodRepository()
        try user.save(food("user:a", "Mine (TEST VALUE)"), barcode: nil)
        let combined = CombinedFoodRepository(user: user, reference: reference)

        XCTAssertEqual(try combined.food(id: FoodID("user:a"))?.name, "Mine (TEST VALUE)")
        XCTAssertEqual(try combined.food(id: FoodID("fdc:2"))?.name, "Rice (TEST VALUE)")
        XCTAssertNil(try combined.food(id: FoodID("user:missing")))
    }

    @MainActor
    func testMealStoreBarcodeRoundTripAndRelogOfUserFood() throws {
        let combined = CombinedFoodRepository(user: InMemoryUserFoodRepository(), reference: reference)
        let store = MealStore(foodRepository: combined)
        let gtin = try XCTUnwrap(GTIN("4006381333931"))
        let biscuit = food("user:b", "Biscuit (TEST VALUE)")

        XCTAssertNil(store.food(forBarcode: gtin))
        try store.saveUserFood(biscuit, barcode: gtin)
        XCTAssertEqual(store.food(forBarcode: gtin), biscuit)

        try store.log(food: biscuit, amount: .grams(30))
        try store.relog(store.meals[0])
        XCTAssertEqual(store.meals.count, 2)
        XCTAssertEqual(store.meals.map(\.food.id.rawValue), ["user:b", "user:b"])
    }

    @MainActor
    func testStoreWithoutUserFoodsCannotSave() {
        let store = MealStore(foodRepository: reference)
        XCTAssertThrowsError(try store.saveUserFood(food("user:x", "x"), barcode: nil)) { error in
            XCTAssertEqual(error as? MealLoggingError, .userFoodsUnavailable)
        }
        XCTAssertNil(store.food(forBarcode: GTIN("4006381333931")!))
    }

    func testInMemoryRejectsNonUserFoods() {
        XCTAssertThrowsError(try InMemoryUserFoodRepository().save(food("fdc:1", "x"), barcode: nil))
    }
}
