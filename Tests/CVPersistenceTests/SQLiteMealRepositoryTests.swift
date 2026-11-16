import Foundation
import XCTest
import CVDomain
import CVPersistence
import GRDB

final class SQLiteMealRepositoryTests: XCTestCase {
    private var directory: URL!
    private var dbPath: String!
    private var repository: SQLiteMealRepository!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "SQLiteMealRepositoryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        // A missing parent directory must be created by the repository itself.
        dbPath = directory.appending(path: "nested/meals.sqlite").path(percentEncoded: false)
        repository = try SQLiteMealRepository(path: dbPath)
    }

    override func tearDownWithError() throws {
        repository = nil
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Fixtures (all values are TEST VALUES, not real nutrition data)

    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

    private func makeMeal(
        id: UUID = UUID(),
        createdAt: Date = Date().roundedToMilliseconds
    ) -> MealEntry {
        MealEntry(
            id: id,
            food: FoodRecord(
                id: FoodID("test-food"),
                name: "Test Food (TEST VALUE)",
                kilocaloriesPer100g: dec("46.5"),
                proteinPer100g: dec("2.7"),
                carbohydratesPer100g: dec("0.3"),
                fatPer100g: dec("0.15"),
                fiberPer100g: dec("0"),
                servings: [Serving(id: "cup", name: "Cup (TEST VALUE)", grams: dec("150"))],
                sourceProvenance: "TEST VALUE",
                databaseVersion: "test-1.0.0"
            ),
            amount: .grams(dec("75.55")),
            result: NutritionResult(
                kilocalories: dec("35"),
                proteinGrams: dec("2"),
                carbohydratesGrams: dec("0.2"),
                fatGrams: dec("0.1"),
                fiberGrams: dec("0"),
                gramsUsed: dec("75.6"),
                calculationVersion: "1.0.0",
                sourceProvenance: "TEST VALUE",
                databaseVersion: "test-1.0.0"
            ),
            createdAt: createdAt
        )
    }

    // MARK: - Tests

    func testEmptyDatabaseMigratesAndHasNoMeals() throws {
        XCTAssertEqual(try repository.allMeals(), [])
        XCTAssertTrue(FileManager.default.fileExists(atPath: dbPath))
    }

    func testRoundTripIsExact() throws {
        let meal = makeMeal()
        try repository.add(meal)

        XCTAssertEqual(try repository.allMeals(), [meal])
    }

    func testDecimalsSurviveExactly() throws {
        try repository.add(makeMeal())
        let loaded = try XCTUnwrap(try repository.allMeals().first)

        XCTAssertEqual(loaded.amount, .grams(dec("75.55")))
        XCTAssertEqual(loaded.food.kilocaloriesPer100g, dec("46.5"))
        XCTAssertEqual(loaded.food.fatPer100g, dec("0.15"))
        XCTAssertEqual(loaded.result.gramsUsed, dec("75.6"))
    }

    func testServingAmountRoundTrips() throws {
        var meal = makeMeal()
        meal = MealEntry(
            id: meal.id, food: meal.food,
            amount: .servings(count: dec("2"), servingID: "cup"),
            result: meal.result, createdAt: meal.createdAt
        )
        try repository.add(meal)

        XCTAssertEqual(try repository.allMeals(), [meal])
    }

    func testNewestFirstThenMostRecentlyInserted() throws {
        let earlier = Date(millisecondsSince1970: 100_000)
        let later = Date(millisecondsSince1970: 200_000)
        let m1 = makeMeal(createdAt: earlier)
        let m2 = makeMeal(createdAt: later)
        let m3 = makeMeal(createdAt: earlier) // same millisecond as m1

        try repository.add(m1)
        try repository.add(m2)
        try repository.add(m3)

        XCTAssertEqual(try repository.allMeals().map(\.id), [m2.id, m3.id, m1.id])
    }

    func testDataSurvivesCloseAndReopen() throws {
        let meal = makeMeal()
        try repository.add(meal)

        repository = nil // closes the database
        let reopened = try SQLiteMealRepository(path: dbPath)

        XCTAssertEqual(try reopened.allMeals(), [meal])
    }

    func testReplaceAndDeletePersist() throws {
        let meal = makeMeal()
        try repository.add(meal)
        let replacement = MealEntry(id: meal.id, food: meal.food, amount: .grams(dec("100")), result: meal.result, createdAt: meal.createdAt)
        try repository.replace(replacement)
        XCTAssertEqual(try repository.allMeals(), [replacement])
        try repository.delete(id: meal.id)
        XCTAssertTrue(try repository.allMeals().isEmpty)
        XCTAssertThrowsError(try repository.delete(id: meal.id))
    }

    func testAddThrowsWhenDatabaseIsReadOnly() throws {
        repository = nil
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: dbPath)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: dbPath) }

        // Opening may already fail on a read-only file; if it opens, the write must fail.
        guard let readOnly = try? SQLiteMealRepository(path: dbPath) else { return }
        XCTAssertThrowsError(try readOnly.add(makeMeal()))
    }

    func testCorruptIdThrowsInsteadOfCrashing() throws {
        try repository.add(makeMeal())
        repository = nil
        let queue = try DatabaseQueue(path: dbPath)
        try queue.write { db in
            try db.execute(sql: "UPDATE meal_entry SET id = 'not-a-uuid'")
        }
        let reopened = try SQLiteMealRepository(path: dbPath)

        XCTAssertThrowsError(try reopened.allMeals()) { error in
            XCTAssertEqual(error as? SQLiteMealRepositoryError, .corruptRow(id: "not-a-uuid"))
        }
    }

    // MARK: - ADR-025: one damaged row must not hide the rest

    private func damage(ids: [UUID], with sql: (String) -> String) throws {
        let queue = try DatabaseQueue(path: dbPath)
        try queue.write { db in
            for id in ids { try db.execute(sql: sql(id.uuidString)) }
        }
    }

    func testLoadMealsSkipsDamagedRowsAndReportsThemWhileKeepingTheRest() throws {
        let good = makeMeal()
        let badID = makeMeal()
        let badJSON = makeMeal()
        for meal in [good, badID, badJSON] { try repository.add(meal) }
        repository = nil
        let queue = try DatabaseQueue(path: dbPath)
        try queue.write { db in
            try db.execute(sql: "UPDATE meal_entry SET id = 'not-a-uuid' WHERE id = ?", arguments: [badID.id.uuidString])
            try db.execute(sql: "UPDATE meal_entry SET result = '{broken' WHERE id = ?", arguments: [badJSON.id.uuidString])
        }
        let reopened = try SQLiteMealRepository(path: dbPath)

        let loaded = try reopened.loadMeals()
        XCTAssertEqual(loaded.meals.map(\.id), [good.id])
        XCTAssertEqual(Set(loaded.unreadable), ["not-a-uuid", badJSON.id.uuidString])
        XCTAssertThrowsError(try reopened.allMeals(), "the strict call still fails, nothing is hidden by accident")
        // The damaged rows are kept, not deleted.
        XCTAssertEqual(try queue.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM meal_entry") }, 3)
    }

    func testLoadMealsWithNothingDamagedReportsNothing() throws {
        let meal = makeMeal()
        try repository.add(meal)
        let loaded = try repository.loadMeals()
        XCTAssertEqual(loaded.meals, [meal])
        XCTAssertTrue(loaded.unreadable.isEmpty)
    }
}
