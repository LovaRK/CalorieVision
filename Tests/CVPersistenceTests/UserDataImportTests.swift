import Foundation
import XCTest
import CVDomain
import CVLogFeature
import CVNutrition
import CVPersistence

/// ADR-024. TEST VALUES only.
@MainActor
final class UserDataImportTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "ImportTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    private func makeStore(_ name: String) throws -> (MealStore, UserDatabase) {
        let database = try UserDatabase(
            path: directory.appending(path: "\(name).sqlite").path(percentEncoded: false)
        )
        let store = MealStore(
            repository: SQLiteMealRepository(database: database),
            foodRepository: InMemoryFoodRepository(foods: [food]),
            memory: SQLitePersonalMemoryRepository(database: database),
            goals: SQLiteDailyGoalRepository(database: database),
            eraser: SQLiteUserDataEraser(database: database),
            importer: SQLiteUserDataImporter(database: database)
        )
        return (store, database)
    }

    private func filled(_ name: String) throws -> MealStore {
        let (store, _) = try makeStore(name)
        try store.log(food: food, amount: .grams(200))
        try store.log(food: food, amount: .grams(50))
        store.setFavorite(food, true)
        _ = try store.saveTemplate(name: "Lunch", meals: store.meals)
        try store.saveDailyGoal(DailyGoal(kilocalories: 2000, proteinGrams: 100))
        return store
    }

    func testExportEraseImportRestoresEverything() throws {
        let store = try filled("a")
        let file = try store.exportData()
        let before = store.meals
        try store.eraseAllData()
        XCTAssertTrue(store.meals.isEmpty)

        let plan = try store.previewImport(file)
        XCTAssertEqual(plan.meals.count, 2)
        try store.applyImport(plan)

        XCTAssertEqual(store.meals.map(\.id), before.map(\.id))
        for (restored, original) in zip(store.meals, before) {
            XCTAssertEqual(restored.result, original.result, "saved numbers come back unchanged")
            XCTAssertEqual(restored.createdAt.timeIntervalSince1970, original.createdAt.timeIntervalSince1970, accuracy: 0.001)
        }
        XCTAssertEqual(store.templates.count, 1)
        XCTAssertEqual(store.favoriteIDs, [food.id])
        XCTAssertEqual(store.dailyGoal, DailyGoal(kilocalories: 2000, proteinGrams: 100))
    }

    func testImportingTheSameFileTwiceChangesNothingTheSecondTime() throws {
        let store = try filled("a")
        let file = try store.exportData()
        try store.eraseAllData()
        try store.applyImport(try store.previewImport(file))
        let after = store.meals

        let again = try store.previewImport(file)
        XCTAssertTrue(again.isEmpty)
        XCTAssertEqual(again.alreadyPresentMeals, 2)
        try store.applyImport(again)
        XCTAssertEqual(store.meals, after)
        XCTAssertEqual(store.templates.count, 1)
    }

    func testMealsAlreadyPresentAreNeverDuplicatedOrChanged() throws {
        let source = try filled("a")
        let file = try source.exportData()
        let (other, _) = try makeStore("b")
        try other.log(food: food, amount: .grams(10)) // an unrelated meal of its own
        let plan = try other.previewImport(file)
        try other.applyImport(plan)
        XCTAssertEqual(other.meals.count, 3, "its own meal plus the two imported")
        XCTAssertEqual(other.meals.filter { $0.result.gramsUsed == 10 }.count, 1)
    }

    func testGoalIsImportedOnlyWhenTheUserHasNone() throws {
        let source = try filled("a")
        let file = try source.exportData()
        let (hasGoal, _) = try makeStore("b")
        try hasGoal.saveDailyGoal(DailyGoal(kilocalories: 1500))
        try hasGoal.applyImport(try hasGoal.previewImport(file))
        XCTAssertEqual(hasGoal.dailyGoal, DailyGoal(kilocalories: 1500), "the user's own goal wins")

        let (fresh, _) = try makeStore("c")
        try fresh.applyImport(try fresh.previewImport(file))
        XCTAssertEqual(fresh.dailyGoal.kilocalories, 2000)
    }

    func testBadFilesAreRejectedWithClearErrorsAndChangeNothing() throws {
        let (store, _) = try makeStore("a")
        try store.log(food: food, amount: .grams(100))
        let valid = try store.exportData()

        func assertRejected(_ data: Data, _ expected: UserDataImportError, _ message: String) {
            XCTAssertThrowsError(try store.previewImport(data), message) {
                XCTAssertEqual($0 as? UserDataImportError, expected, message)
            }
        }
        assertRejected(Data("not json".utf8), .unreadable, "garbage")
        assertRejected(Data(valid.prefix(valid.count / 2)), .unreadable, "truncated")
        assertRejected(Data("{\"formatVersion\":1,\"meals\":\"oops\"}".utf8), .unreadable, "wrong types")
        let newer = String(decoding: valid, as: UTF8.self).replacingOccurrences(of: "\"formatVersion\" : 1", with: "\"formatVersion\" : 2")
        assertRejected(Data(newer.utf8), .unsupportedVersion(2), "newer format")
        XCTAssertEqual(store.meals.count, 1)
    }

    func testMealsWithUnusableNumbersAreSkippedAndListed() throws {
        let store = try filled("a")
        let good = try XCTUnwrap(store.meals.first)
        let bad = MealEntry(
            id: UUID(), food: food, amount: .grams(10),
            result: NutritionResult(
                kilocalories: -5, proteinGrams: 0, carbohydratesGrams: 0, fatGrams: 0, fiberGrams: 0,
                gramsUsed: 10, calculationVersion: "t", sourceProvenance: "TEST VALUE", databaseVersion: "t"
            ),
            createdAt: good.createdAt
        )
        let export = UserDataExport(exportedAt: .now, meals: [bad, good], templates: [], favoriteFoodIDs: [], dailyGoal: DailyGoal())
        let plan = UserDataImportPlan(
            export: export, existingMealIDs: [], existingTemplateIDs: [], existingFavorites: [], hasGoal: true
        )
        XCTAssertEqual(plan.meals.map(\.id), [good.id])
        XCTAssertEqual(plan.skippedMeals, ["Test food (TEST VALUE)"])
        XCTAssertTrue(plan.summary.contains("Skipped 1 meal"))
    }

    func testRepeatedIdsInsideTheFileAreAddedOnce() throws {
        let store = try filled("a")
        let meal = try XCTUnwrap(store.meals.first)
        let export = UserDataExport(exportedAt: .now, meals: [meal, meal], templates: [], favoriteFoodIDs: [], dailyGoal: DailyGoal())
        let plan = UserDataImportPlan(
            export: export, existingMealIDs: [], existingTemplateIDs: [], existingFavorites: [], hasGoal: true
        )
        XCTAssertEqual(plan.meals.count, 1)
    }

    func testFailurePartWayRollsEverythingBack() throws {
        let (store, database) = try makeStore("a")
        let source = try filled("src")
        let meal = try XCTUnwrap(source.meals.first)
        let other = try XCTUnwrap(source.meals.last)
        // A hand-built plan with the same meal id twice: the second INSERT fails, so the first must not stay.
        let plan = UserDataImportPlan(meals: [other, meal, meal], templates: [], favoriteFoodIDs: [food.id], dailyGoal: DailyGoal(kilocalories: 1234))
        XCTAssertThrowsError(try store.applyImport(plan))
        let reopened = try UserDatabase(path: directory.appending(path: "a.sqlite").path(percentEncoded: false))
        XCTAssertTrue(try SQLiteMealRepository(database: reopened).allMeals().isEmpty, "no meal was added")
        XCTAssertTrue(try SQLitePersonalMemoryRepository(database: reopened).favoriteFoodIDs().isEmpty)
        XCTAssertEqual(try SQLiteDailyGoalRepository(database: reopened).dailyGoal(), DailyGoal())
        _ = database
    }

    func testNoStorageMeansANotAvailableError() {
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]))
        XCTAssertFalse(store.canImportData)
        XCTAssertThrowsError(try store.previewImport(Data())) {
            XCTAssertEqual($0 as? UserDataImportError, .unavailable)
        }
    }

    func testSummaryWording() {
        let empty = UserDataImportPlan(meals: [], templates: [], favoriteFoodIDs: [], dailyGoal: nil, alreadyPresentMeals: 3)
        XCTAssertEqual(empty.summary, "Nothing new to import. 3 meals are already here and stay unchanged.")
        XCTAssertTrue(empty.isEmpty)
    }

    // MARK: - Hostile input limits (Phase 5 X6 fix)

    /// The limits are part of the safety contract; changing one must be a deliberate edit of this test too.
    func testImportLimitsArePinned() {
        XCTAssertEqual(UserDataExport.maxImportBytes, 50 * 1024 * 1024)
        XCTAssertEqual(UserDataExport.maxImportMeals, 100_000)
        XCTAssertEqual(UserDataExport.maxImportTemplates, 2_000)
        XCTAssertEqual(UserDataExport.maxImportFavorites, 50_000)
    }

    func testOversizedDataIsRejectedBeforeDecoding() {
        let big = Data(count: 50 * 1024 * 1024 + 1) // literal: must not follow the constant
        XCTAssertThrowsError(try UserDataExport.parse(big)) {
            XCTAssertEqual($0 as? UserDataImportError, .tooLarge)
        }
    }

    func testOversizedFileIsRejectedWithoutReadingIt() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "big.json")
        FileManager.default.createFile(atPath: url.path(percentEncoded: false), contents: nil)
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: UInt64(50 * 1024 * 1024 + 1)) // sparse, instant
        try handle.close()
        XCTAssertThrowsError(try UserDataExport.readImportFile(at: url)) {
            XCTAssertEqual($0 as? UserDataImportError, .tooLarge)
        }
    }

    func testDeeplyNestedJSONIsRejectedAsUnreadable() {
        let depth = 100_000
        let json = String(repeating: "[", count: depth) + String(repeating: "]", count: depth)
        XCTAssertThrowsError(try UserDataExport.parse(Data(json.utf8))) {
            XCTAssertEqual($0 as? UserDataImportError, .unreadable)
        }
    }

    func testTooManyFavoritesIsRejected() throws {
        let ids = (0...UserDataExport.maxImportFavorites).map { FoodID("f\($0)") }
        let export = UserDataExport(
            exportedAt: Date(), meals: [], templates: [], favoriteFoodIDs: ids, dailyGoal: DailyGoal()
        )
        XCTAssertThrowsError(try UserDataExport.parse(try export.jsonData())) {
            XCTAssertEqual($0 as? UserDataImportError, .tooLarge)
        }
    }

    func testExportAtTheLimitStillImports() throws {
        let ids = (0..<UserDataExport.maxImportFavorites).map { FoodID("f\($0)") }
        let export = UserDataExport(
            exportedAt: Date(), meals: [], templates: [], favoriteFoodIDs: ids, dailyGoal: DailyGoal()
        )
        XCTAssertEqual(try UserDataExport.parse(try export.jsonData()).favoriteFoodIDs.count, ids.count)
    }
}
