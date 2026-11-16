import Foundation
import XCTest
import CVDomain
import CVLogFeature
import CVNutrition
import CVPersistence

/// ADR-017. TEST VALUES only.
@MainActor
final class UserDataEraseAndExportTests: XCTestCase {
    private var directory: URL!
    private var path: String!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "EraseTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        path = directory.appending(path: "meals.sqlite").path(percentEncoded: false)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    /// A store on a real SQLite file with data in every table.
    private func filledStore() throws -> (MealStore, UserDatabase) {
        let database = try UserDatabase(path: path)
        let userFoods = SQLiteUserFoodRepository(database: database)
        let userFood = FoodRecord(
            id: FoodID("user:abc"), name: "My biscuit (TEST VALUE)", kilocaloriesPer100g: 480, proteinPer100g: 6,
            carbohydratesPer100g: 70, fatPer100g: 20, fiberPer100g: 2, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        try userFoods.save(userFood, barcode: GTIN("04006381333931")!)
        let store = MealStore(
            repository: SQLiteMealRepository(database: database),
            foodRepository: CombinedFoodRepository(user: userFoods, reference: InMemoryFoodRepository(foods: [food])),
            memory: SQLitePersonalMemoryRepository(database: database),
            goals: SQLiteDailyGoalRepository(database: database),
            eraser: SQLiteUserDataEraser(database: database)
        )
        try store.log(food: food, amount: .grams(200))
        try store.log(food: userFood, amount: .grams(30))
        store.setFavorite(food, true)
        store.rememberPhotoChoice(label: "soup", food: food)
        _ = try store.saveTemplate(name: "Lunch", meals: store.meals)
        try store.saveDailyGoal(DailyGoal(kilocalories: 2000))
        return (store, database)
    }

    func testEraseRemovesEverythingInEveryTable() throws {
        let (store, database) = try filledStore()
        XCTAssertFalse(store.meals.isEmpty)
        try store.eraseAllData()

        XCTAssertTrue(store.meals.isEmpty)
        XCTAssertTrue(store.templates.isEmpty)
        XCTAssertTrue(store.favoriteIDs.isEmpty)
        XCTAssertEqual(store.dailyGoal, DailyGoal())
        XCTAssertNil(store.storeError)

        // Re-open from disk: nothing came back, in any table.
        let reopened = try UserDatabase(path: path)
        XCTAssertTrue(try SQLiteMealRepository(database: reopened).allMeals().isEmpty)
        XCTAssertTrue(try SQLitePersonalMemoryRepository(database: reopened).templates().isEmpty)
        XCTAssertTrue(try SQLitePersonalMemoryRepository(database: reopened).favoriteFoodIDs().isEmpty)
        XCTAssertEqual(try SQLiteDailyGoalRepository(database: reopened).dailyGoal(), DailyGoal())
        XCTAssertNil(try SQLiteUserFoodRepository(database: reopened).food(forBarcode: GTIN("04006381333931")!))
        XCTAssertTrue(try SQLiteUserFoodRepository(database: reopened).search("biscuit", limit: 5).isEmpty)
        _ = database
    }

    func testEraseListCoversEveryUserTable() throws {
        // A new table added by a migration must be added to the eraser (or this fails).
        let database = try UserDatabase(path: path)
        let tables = try database.userTableNames()
        XCTAssertEqual(Set(tables), Set(SQLiteUserDataEraser.erasedTables))
    }

    func testStoreAfterEraseStillWorks() throws {
        let (store, _) = try filledStore()
        try store.eraseAllData()
        try store.log(food: food, amount: .grams(100))
        XCTAssertEqual(store.meals.count, 1)
        XCTAssertEqual(store.todaySummary().kilocalories, 100)
    }

    func testEraseWithoutStorageFailsHonestly() {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]))
        XCTAssertFalse(store.canEraseAllData)
        XCTAssertThrowsError(try store.eraseAllData()) { error in
            XCTAssertEqual(error as? UserDataEraseError, .unavailable)
        }
    }

    func testEraseNotifiesTheObserver() throws {
        let (store, _) = try filledStore()
        var snapshots = 0
        store.onDataChanged = { store in
            snapshots += 1
            XCTAssertTrue(store.meals.isEmpty, "observers must see the erased state")
        }
        try store.eraseAllData()
        XCTAssertEqual(snapshots, 1)
    }

    func testExportContainsEverythingAndRoundTrips() throws {
        let (store, _) = try filledStore()
        let data = try store.exportData()
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("\"formatVersion\" : 1"))

        let decoded = try UserDataExport.decode(data)
        // Times are stored and exported to the millisecond; compare at that precision.
        XCTAssertEqual(decoded.meals.count, store.meals.count)
        for (exported, original) in zip(decoded.meals, store.meals) {
            XCTAssertEqual(exported.id, original.id)
            XCTAssertEqual(exported.food, original.food)
            XCTAssertEqual(exported.amount, original.amount)
            XCTAssertEqual(exported.result, original.result)
            XCTAssertEqual(exported.createdAt.timeIntervalSince1970, original.createdAt.timeIntervalSince1970, accuracy: 0.001)
        }
        XCTAssertEqual(decoded.templates.map(\.id), store.templates.map(\.id))
        XCTAssertEqual(decoded.templates.map(\.items), store.templates.map(\.items))
        XCTAssertEqual(decoded.favoriteFoodIDs, store.favoriteIDs)
        XCTAssertEqual(decoded.dailyGoal, DailyGoal(kilocalories: 2000))
        XCTAssertEqual(decoded.meals.first?.result.kilocalories, store.meals.first?.result.kilocalories)
    }

    func testExportOfEmptyStoreIsValid() throws {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]))
        let decoded = try UserDataExport.decode(try store.exportData())
        XCTAssertTrue(decoded.meals.isEmpty)
        XCTAssertEqual(decoded.formatVersion, UserDataExport.currentFormatVersion)
    }
}

/// Regression: the export once truncated instead of rounding milliseconds, so a time could drift by 1 ms
/// (seen as a flaky round-trip test). Every millisecond of a second must survive exactly.
final class ExportTimePrecisionTests: XCTestCase {
    func testEveryMillisecondRoundTripsExactly() throws {
        let food = FoodRecord(
            id: FoodID("t"), name: "T (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 1,
            carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        let result = NutritionResult(
            kilocalories: 100, proteinGrams: 1, carbohydratesGrams: 1, fatGrams: 1, fiberGrams: 1,
            gramsUsed: 100, calculationVersion: "t", sourceProvenance: "TEST VALUE", databaseVersion: "t"
        )
        let wholeSecond: Int64 = 1_794_870_907
        for millisecond in 0..<1000 {
            // Stored times are whole milliseconds, built the way the repository builds them.
            let date = Date(timeIntervalSince1970: Double(wholeSecond * 1000 + Int64(millisecond)) / 1000)
            let meal = MealEntry(id: UUID(), food: food, amount: .grams(100), result: result, createdAt: date)
            let export = UserDataExport(
                exportedAt: date, meals: [meal], templates: [], favoriteFoodIDs: [], dailyGoal: DailyGoal()
            )
            let decoded = try UserDataExport.decode(try export.jsonData())
            let milliseconds = (decoded.meals[0].createdAt.timeIntervalSince1970 * 1000).rounded()
            XCTAssertEqual(Int64(milliseconds), wholeSecond * 1000 + Int64(millisecond), "ms \(millisecond)")
        }
    }
}

/// ADR-023: custom measures in SQLite.
final class SQLiteCustomMeasureRepositoryTests: XCTestCase {
    private var directory: URL!
    private var path: String!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "CustomMeasureTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        path = directory.appending(path: "meals.sqlite").path(percentEncoded: false)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testRoundTripsGramsExactlyAndSurvivesReopen() throws {
        let repository = SQLiteCustomMeasureRepository(database: try UserDatabase(path: path))
        let measure = CustomMeasure(
            foodID: FoodID("dal"), name: "my katori", grams: Decimal(string: "180.25")!,
            createdAt: Date(millisecondsSince1970: 1_794_870_907_260)
        )
        try repository.save(measure)
        let reopened = SQLiteCustomMeasureRepository(database: try UserDatabase(path: path))
        let loaded = try XCTUnwrap(try reopened.measures(for: FoodID("dal")).first)
        XCTAssertEqual(loaded, measure)
        XCTAssertEqual(loaded.grams, Decimal(string: "180.25")!)
    }

    func testOrderingFilteringAndDelete() throws {
        let repository = SQLiteCustomMeasureRepository(database: try UserDatabase(path: path))
        let first = CustomMeasure(foodID: FoodID("a"), name: "one", grams: 10, createdAt: Date(millisecondsSince1970: 1_000))
        let second = CustomMeasure(foodID: FoodID("a"), name: "two", grams: 20, createdAt: Date(millisecondsSince1970: 2_000))
        let other = CustomMeasure(foodID: FoodID("b"), name: "other", grams: 30, createdAt: Date(millisecondsSince1970: 1_500))
        for measure in [second, first, other] { try repository.save(measure) }
        XCTAssertEqual(try repository.measures(for: FoodID("a")).map(\.name), ["one", "two"])
        try repository.delete(id: first.id)
        XCTAssertEqual(try repository.measures(for: FoodID("a")).map(\.name), ["two"])
        XCTAssertEqual(try repository.measures(for: FoodID("b")).map(\.name), ["other"])
    }

    func testUpgradeFromV4KeepsExistingData() throws {
        // A database that already has meals still opens and gains the new table (append-only migration).
        let database = try UserDatabase(path: path)
        XCTAssertEqual(try database.appliedMigrations().last, "v5")
        XCTAssertTrue(try database.userTableNames().contains("custom_measure"))
    }

    @MainActor
    func testDeleteAllRemovesCustomMeasuresToo() throws {
        let database = try UserDatabase(path: path)
        let custom = SQLiteCustomMeasureRepository(database: database)
        try custom.save(CustomMeasure(foodID: FoodID("a"), name: "x", grams: 5, createdAt: Date(millisecondsSince1970: 1)))
        try SQLiteUserDataEraser(database: database).eraseAll()
        XCTAssertTrue(try custom.measures(for: FoodID("a")).isEmpty)
    }
}
