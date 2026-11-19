import Foundation
import GRDB
import XCTest
import CVDomain
import CVLogFeature
import CVNutrition
import CVPersistence

/// ADR-025 against the REAL `SQLiteMealRepository` and a real database file (the mock-based
/// `ResilientLoadTests` cannot catch a regression in the SQLite load path). TEST VALUES only.
@MainActor
final class ResilientLoadSQLiteTests: XCTestCase {
    private var directory: URL!
    private var dbPath: String!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "ResilientLoadSQLite-\(UUID().uuidString)", directoryHint: .isDirectory)
        dbPath = directory.appending(path: "meals.sqlite").path(percentEncoded: false)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private let food = FoodRecord(
        id: FoodID("t"), name: "T (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 1,
        carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    private func meal(_ grams: Decimal) throws -> MealEntry {
        try MealLogger().makeMeal(food: food, amount: .grams(grams))
    }

    /// Two good meals plus two damaged rows (a non-UUID id, and broken result JSON), written to disk.
    private func seed() throws -> (good: [MealEntry], brokenJSONID: UUID) {
        let good = [try meal(100), try meal(200)]
        let badID = try meal(300)
        let badJSON = try meal(400)
        let repository = try SQLiteMealRepository(path: dbPath)
        for m in good + [badID, badJSON] { try repository.add(m) }
        let queue = try DatabaseQueue(path: dbPath)
        try queue.write { db in
            try db.execute(sql: "UPDATE meal_entry SET id = 'damaged-row' WHERE id = ?", arguments: [badID.id.uuidString])
            try db.execute(sql: "UPDATE meal_entry SET result = '{broken' WHERE id = ?", arguments: [badJSON.id.uuidString])
        }
        return (good, badJSON.id)
    }

    func testRealRepositoryReturnsGoodMealsAndReportsDamagedIds() throws {
        let seeded = try seed()
        let loaded = try SQLiteMealRepository(path: dbPath).loadMeals()
        XCTAssertEqual(Set(loaded.meals.map(\.id)), Set(seeded.good.map(\.id)))
        XCTAssertEqual(Set(loaded.unreadable), ["damaged-row", seeded.brokenJSONID.uuidString])
    }

    func testStoreOnARealDatabaseShowsGoodMealsAndTheBanner() throws {
        let seeded = try seed()
        let store = MealStore(
            repository: try SQLiteMealRepository(path: dbPath),
            foodRepository: InMemoryFoodRepository(foods: [food])
        )
        XCTAssertEqual(store.meals.count, 2, "damaged rows must not hide the good meals")
        XCTAssertEqual(Set(store.meals.map(\.id)), Set(seeded.good.map(\.id)))
        let message = try XCTUnwrap(store.storeError, "the banner must appear for a real damaged database")
        XCTAssertTrue(message.contains("2 saved meals could not be read and are not shown"), message)
        // The banner quotes the first damaged id only (newest first), so accept either real one.
        XCTAssertTrue(
            message.contains("damaged-row") || message.contains(seeded.brokenJSONID.uuidString), message
        )
    }

    func testDamagedRowsStayInTheDatabase() throws {
        _ = try seed()
        _ = MealStore(
            repository: try SQLiteMealRepository(path: dbPath),
            foodRepository: InMemoryFoodRepository(foods: [food])
        )
        let queue = try DatabaseQueue(path: dbPath)
        XCTAssertEqual(try queue.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM meal_entry") }, 4)
    }
}
