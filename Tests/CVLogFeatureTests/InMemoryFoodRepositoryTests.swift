import Foundation
import XCTest
import CVDomain
import CVLogFeature

final class InMemoryFoodRepositoryTests: XCTestCase {
    // All values are TEST VALUES, not real nutrition data.
    private func food(_ id: String, _ name: String) -> FoodRecord {
        FoodRecord(
            id: FoodID(id), name: name,
            kilocaloriesPer100g: 100, proteinPer100g: 1, carbohydratesPer100g: 1,
            fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "test-1.0.0"
        )
    }

    private lazy var repo = InMemoryFoodRepository(foods: [
        food("a", "Roti (TEST VALUE)"), food("b", "Crème brûlée (TEST VALUE)"), food("c", "Rice (TEST VALUE)"),
    ])

    func testEmptyQueryReturnsListInOrderUpToLimit() {
        XCTAssertEqual(repo.search("", limit: 2).map(\.id.rawValue), ["a", "b"])
    }

    func testCaseAndDiacriticInsensitiveMatch() {
        XCTAssertEqual(repo.search("ROTI", limit: 5).map(\.id.rawValue), ["a"])
        XCTAssertEqual(repo.search("creme brulee", limit: 5).map(\.id.rawValue), ["b"])
    }

    func testNegativeLimitReturnsNothing() {
        XCTAssertEqual(repo.search("", limit: -1), [])
    }

    @MainActor
    func testMealStoreSearchUsesRepository() {
        let store = MealStore(foodRepository: repo)
        XCTAssertEqual(store.searchFoods("rice").map(\.id.rawValue), ["c"])
        XCTAssertNil(store.storeError)
    }

    @MainActor
    func testMealStoreSearchSurfacesCatalogErrors() {
        struct Broken: FoodRepository {
            struct Failure: Error {}
            func food(id: FoodID) throws -> FoodRecord? { throw Failure() }
            func search(_ query: String, limit: Int) throws -> [FoodRecord] { throw Failure() }
        }
        let store = MealStore(foodRepository: Broken())
        XCTAssertEqual(store.searchFoods("anything"), [])
        XCTAssertNotNil(store.storeError)
    }
}
