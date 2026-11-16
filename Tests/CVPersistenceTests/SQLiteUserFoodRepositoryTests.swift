import Foundation
import XCTest
import CVDomain
import CVPersistence
import GRDB

final class SQLiteUserFoodRepositoryTests: XCTestCase {
    private var directory: URL!
    private var path: String!
    private var database: UserDatabase!
    private var repository: SQLiteUserFoodRepository!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "UserFoodTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        path = directory.appending(path: "meals.sqlite").path(percentEncoded: false)
        database = try UserDatabase(path: path)
        repository = SQLiteUserFoodRepository(database: database)
    }

    override func tearDownWithError() throws {
        repository = nil
        database = nil
        try? FileManager.default.removeItem(at: directory)
    }

    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

    // TEST VALUES only.
    private func food(_ name: String, id: String = UUID().uuidString) -> FoodRecord {
        FoodRecord(
            id: FoodID("user:" + id), name: name,
            kilocaloriesPer100g: dec("418.18"), proteinPer100g: dec("5.45"), carbohydratesPer100g: dec("67.27"),
            fatPer100g: dec("14.55"), fiberPer100g: dec("7.27"),
            servings: [Serving(id: "label-serving", name: "1 serving (from label, 55 g)", grams: dec("55"))],
            sourceProvenance: "user-label:1:gtin:04006381333931", databaseVersion: "user"
        )
    }

    func testAllMigrationsAreApplied() throws {
        XCTAssertEqual(try database.appliedMigrations(), ["v1", "v2", "v3", "v4", "v5"])
    }

    func testExistingV1DatabaseUpgradesWithMealsIntact() throws {
        // Build a database that only has v1 (as shipped in e1ec08a) with one meal row.
        let oldPath = directory.appending(path: "old.sqlite").path(percentEncoded: false)
        let queue = try DatabaseQueue(path: oldPath)
        try queue.write { db in
            try db.execute(sql: """
                CREATE TABLE grdb_migrations (identifier TEXT NOT NULL PRIMARY KEY);
                INSERT INTO grdb_migrations VALUES ('v1');
                CREATE TABLE meal_entry (
                    id TEXT PRIMARY KEY NOT NULL, food_id TEXT NOT NULL, food_snapshot TEXT NOT NULL,
                    amount TEXT NOT NULL, result TEXT NOT NULL, created_at INTEGER NOT NULL,
                    schema_version INTEGER NOT NULL
                );
                CREATE INDEX meal_entry_created_at ON meal_entry(created_at);
                INSERT INTO meal_entry VALUES ('x', 'f', '{}', '{}', '{}', 1, 1);
                """)
        }
        try queue.close()

        let upgraded = try UserDatabase(path: oldPath)
        XCTAssertEqual(try upgraded.appliedMigrations(), ["v1", "v2", "v3", "v4", "v5"])
        let check = try DatabaseQueue(path: oldPath)
        XCTAssertEqual(try check.read { try Int.fetchOne($0, sql: "SELECT count(*) FROM meal_entry") }, 1)
    }

    func testSaveAndLoadByIdIsExact() throws {
        let saved = food("Cereal (TEST VALUE)")
        try repository.save(saved, barcode: nil)
        XCTAssertEqual(try repository.food(id: saved.id), saved)
    }

    func testBarcodeLinkResolvesAndCanBeRepointed() throws {
        let gtin = try XCTUnwrap(GTIN("4006381333931"))
        let first = food("Old label (TEST VALUE)")
        let second = food("New label (TEST VALUE)")
        try repository.save(first, barcode: gtin)
        XCTAssertEqual(try repository.food(forBarcode: gtin), first)

        try repository.save(second, barcode: gtin)
        XCTAssertEqual(try repository.food(forBarcode: gtin), second)
        XCTAssertEqual(try repository.food(forBarcode: try XCTUnwrap(GTIN("036000291452"))), nil)
    }

    func testUPCAndEANFormsOfTheSameCodeMatch() throws {
        try repository.save(food("Soda (TEST VALUE)"), barcode: GTIN("036000291452"))
        XCTAssertNotNil(try repository.food(forBarcode: try XCTUnwrap(GTIN("0036000291452"))))
    }

    func testSearchMatchesAllWordsNewestFirst() throws {
        let a = food("Masala oats (TEST VALUE)")
        let b = food("Chocolate oats bar (TEST VALUE)")
        try repository.save(a, barcode: nil)
        try repository.save(b, barcode: nil)

        XCTAssertEqual(try repository.search("oats", limit: 10).map(\.id), [b.id, a.id])
        XCTAssertEqual(try repository.search("OATS masala", limit: 10).map(\.id), [a.id])
        XCTAssertEqual(try repository.search("", limit: 1).map(\.id), [b.id])
        XCTAssertEqual(try repository.search("100%_", limit: 10), [])
    }

    func testOnlyUserFoodsCanBeSaved() {
        var usda = food("x")
        usda = FoodRecord(
            id: FoodID("fdc:1"), name: usda.name, kilocaloriesPer100g: 1, proteinPer100g: 1,
            carbohydratesPer100g: 1, fatPer100g: 1, fiberPer100g: 1, servings: [],
            sourceProvenance: "x", databaseVersion: "x"
        )
        XCTAssertThrowsError(try repository.save(usda, barcode: nil))
    }

    func testFoodsSurviveReopen() throws {
        let saved = food("Persisted (TEST VALUE)")
        try repository.save(saved, barcode: GTIN("4006381333931"))
        repository = nil
        database = nil

        let reopened = SQLiteUserFoodRepository(database: try UserDatabase(path: path))
        XCTAssertEqual(try reopened.food(forBarcode: try XCTUnwrap(GTIN("4006381333931"))), saved)
    }
}
