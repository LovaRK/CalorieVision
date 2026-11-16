import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// Favorites, recent foods, photo choices and templates in `MealStore`. TEST VALUES only.
@MainActor
final class PersonalMemoryStoreTests: XCTestCase {
    private func food(_ id: String, _ name: String, kcal: Decimal = 100) -> FoodRecord {
        FoodRecord(
            id: FoodID(id), name: name, kilocaloriesPer100g: kcal, proteinPer100g: 1,
            carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "test"
        )
    }

    private var clock = Date(timeIntervalSince1970: 1_000_000)

    private func makeStore(foods: [FoodRecord], memory: PersonalMemoryRepository = InMemoryPersonalMemoryRepository()) -> MealStore {
        let clockBox = ClockBox()
        return MealStore(
            foodRepository: InMemoryFoodRepository(foods: foods),
            memory: memory,
            logger: MealLogger(now: { clockBox.tick() }),
            now: { clockBox.tick() }
        )
    }

    func testRecentFoodsAreDistinctNewestFirstAndCurrent() throws {
        let rice = food("rice", "Rice"), dal = food("dal", "Dal")
        let store = makeStore(foods: [rice, dal])
        try store.log(food: rice, amount: .grams(100))
        try store.log(food: dal, amount: .grams(100))
        try store.log(food: rice, amount: .grams(50))
        XCTAssertEqual(store.recentFoods().map(\.name), ["Rice", "Dal"])
        XCTAssertEqual(store.recentFoods(limit: 1).map(\.name), ["Rice"])
    }

    func testRecentFoodsSkipFoodsNoLongerInCatalog() throws {
        let store = makeStore(foods: [food("rice", "Rice")])
        try store.log(food: food("gone", "Gone"), amount: .grams(100))
        try store.log(food: food("rice", "Rice"), amount: .grams(100))
        XCTAssertEqual(store.recentFoods().map(\.name), ["Rice"])
    }

    func testFavoritesToggleAndOrder() {
        let rice = food("rice", "Rice"), dal = food("dal", "Dal")
        let store = makeStore(foods: [rice, dal])
        store.setFavorite(rice, true)
        store.setFavorite(dal, true)
        XCTAssertEqual(store.favoriteFoods().map(\.name), ["Dal", "Rice"])
        XCTAssertTrue(store.isFavorite(rice.id))
        store.setFavorite(rice, false)
        XCTAssertEqual(store.favoriteFoods().map(\.name), ["Dal"])
        XCTAssertFalse(store.isFavorite(rice.id))
    }

    func testFavoritesSurviveANewStoreOnTheSameMemory() {
        let memory = InMemoryPersonalMemoryRepository()
        let dal = food("dal", "Dal")
        makeStore(foods: [dal], memory: memory).setFavorite(dal, true)
        XCTAssertEqual(makeStore(foods: [dal], memory: memory).favoriteFoods().map(\.name), ["Dal"])
    }

    func testPhotoChoicesRoundTripAndForget() throws {
        let store = makeStore(foods: [])
        store.rememberPhotoChoice(label: "soup", food: food("dal", "Dal"))
        store.rememberPhotoChoice(label: "curry", food: food("chicken", "Chicken curry"))
        XCTAssertEqual(store.photoChoices(forLabels: ["soup"]).map(\.foodID), [FoodID("dal")])
        XCTAssertEqual(store.photoChoices(forLabels: ["soup", "curry"]).count, 2)
        try store.forgetPhotoChoices()
        XCTAssertTrue(store.photoChoices(forLabels: ["soup", "curry"]).isEmpty)
    }

    func testTemplateSavesOldestFirstAndLogsAllWithCurrentFood() throws {
        let rice = food("rice", "Rice", kcal: 130), dal = food("dal", "Dal", kcal: 116)
        let store = makeStore(foods: [rice, dal])
        try store.log(food: rice, amount: .grams(150))
        try store.log(food: dal, amount: .grams(200))
        let template = try store.saveTemplate(name: "  Lunch  ", meals: store.meals)

        XCTAssertEqual(template.name, "Lunch")
        XCTAssertEqual(template.items.map(\.foodName), ["Rice", "Dal"])
        XCTAssertEqual(store.templates, [template])
        // 150 g × 130/100 + 200 g × 116/100 = 195 + 232
        XCTAssertEqual(store.templateKilocalories(template), 427)

        try store.logTemplate(template)
        XCTAssertEqual(store.meals.count, 4)
        XCTAssertEqual(store.meals.prefix(2).map(\.result.kilocalories).reduce(0, +), 427)
    }

    func testTemplateWithMissingFoodLogsNothing() throws {
        let rice = food("rice", "Rice")
        let store = makeStore(foods: [rice])
        try store.log(food: rice, amount: .grams(100))
        try store.log(food: food("gone", "Old dish"), amount: .grams(100))
        let template = try store.saveTemplate(name: "Mixed", meals: store.meals)
        let before = store.meals.count

        XCTAssertThrowsError(try store.logTemplate(template)) { error in
            XCTAssertEqual(error as? MealLoggingError, .templateFoodsMissing(["Old dish"]))
        }
        XCTAssertEqual(store.meals.count, before)
        XCTAssertNil(store.templateKilocalories(template))
    }

    func testTemplateValidationAndDelete() throws {
        let rice = food("rice", "Rice")
        let store = makeStore(foods: [rice])
        try store.log(food: rice, amount: .grams(100))
        XCTAssertThrowsError(try store.saveTemplate(name: "   ", meals: store.meals)) {
            XCTAssertEqual($0 as? MealLoggingError, .templateNameMissing)
        }
        XCTAssertThrowsError(try store.saveTemplate(name: "Empty", meals: [])) {
            XCTAssertEqual($0 as? MealLoggingError, .templateEmpty)
        }
        let template = try store.saveTemplate(name: "Breakfast", meals: store.meals)
        try store.deleteTemplate(template)
        XCTAssertTrue(store.templates.isEmpty)
    }
}

/// Strictly increasing test clock (1 s per call).
private final class ClockBox: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_000_000)
    func tick() -> Date {
        lock.withLock {
            current = current.addingTimeInterval(1)
            return current
        }
    }
}
