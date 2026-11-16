import Foundation
import XCTest
import CVDomain
@testable import CVPersistence

/// Runs against Fixtures/nutrition-fixture.sqlite, built by
/// `tools/etl/build_nutrition_db.py` from tools/etl/tests/fixtures (TEST VALUES only).
final class SQLiteFoodRepositoryTests: XCTestCase {
    private var repository: SQLiteFoodRepository!

    override func setUpWithError() throws {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "nutrition-fixture", withExtension: "sqlite", subdirectory: "Fixtures")
        )
        repository = try SQLiteFoodRepository(path: url.path(percentEncoded: false))
    }

    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

    func testFoodByIdHasExactValuesServingsAndProvenance() throws {
        let roti = try XCTUnwrap(try repository.food(id: FoodID("fdc:1001")))

        XCTAssertEqual(roti.name, "Roti / Chapati (TEST VALUE)")
        XCTAssertEqual(roti.kilocaloriesPer100g, dec("299"))
        XCTAssertEqual(roti.proteinPer100g, dec("7.85"))
        XCTAssertEqual(roti.carbohydratesPer100g, dec("46.1"))
        XCTAssertEqual(roti.fatPer100g, dec("9.2"))
        XCTAssertEqual(roti.fiberPer100g, dec("9.7"))
        XCTAssertEqual(roti.servings.map(\.name), ["1 medium chappatti or roti (7\")", "1 large chappatti or roti (8\")"])
        XCTAssertEqual(roti.servings.map(\.grams), [dec("40"), dec("52.5")])
        XCTAssertEqual(roti.sourceProvenance, "usda-fndds-2099-01-01:1001")
        XCTAssertEqual(roti.databaseVersion, repository.databaseVersion)
        XCTAssertTrue(repository.databaseVersion.hasPrefix("1.0.0+"))
    }

    func testUnknownIdReturnsNil() throws {
        XCTAssertNil(try repository.food(id: FoodID("fdc:42")))
    }

    func testEmptyQueryReturnsCuratedFoodsInSeedOrder() throws {
        XCTAssertEqual(try repository.search("", limit: 10).map(\.id.rawValue), ["fdc:1001", "fdc:3001", "fdc:1002"])
        XCTAssertEqual(try repository.search("   ", limit: 2).count, 2)
    }

    func testAliasFindsFood() throws {
        XCTAssertEqual(try repository.search("chawal", limit: 5).first?.id.rawValue, "fdc:3001")
        XCTAssertEqual(try repository.search("daal", limit: 5).first?.id.rawValue, "fdc:1002")
    }

    func testPrefixWhileTyping() throws {
        XCTAssertEqual(try repository.search("chapa", limit: 5).first?.id.rawValue, "fdc:1001")
    }

    func testExactAliasRanksFirst() throws {
        // "rice" is an exact alias of the curated rice entry.
        XCTAssertEqual(try repository.search("Rice", limit: 5).first?.id.rawValue, "fdc:3001")
    }

    func testUSDADescriptionIsSearchableToo() throws {
        XCTAssertEqual(try repository.search("hummus", limit: 5).map(\.id.rawValue), ["fdc:2001"])
    }

    func testAllWordsMustMatch() throws {
        XCTAssertEqual(try repository.search("rice roti", limit: 5), [])
    }

    func testQuerySyntaxCannotBreakSearch() throws {
        for query in ["\"", "roti\" OR \"", "*", "NEAR(", "-", "roti AND", "%_\\"] {
            XCTAssertNoThrow(try repository.search(query, limit: 5), query)
        }
        XCTAssertEqual(try repository.search("\"roti\"", limit: 5).first?.id.rawValue, "fdc:1001")
    }

    func testLimitIsRespected() throws {
        XCTAssertEqual(try repository.search("test", limit: 2).count, 2)
        XCTAssertEqual(try repository.search("test", limit: 0), [])
    }

    func testTokenizerAndMatchExpression() {
        XCTAssertEqual(SQLiteFoodRepository.tokens(in: "  Masala-Dosa!! "), ["masala", "dosa"])
        XCTAssertEqual(SQLiteFoodRepository.matchExpression(["masala", "dos"]), "\"masala\" \"dos\"*")
    }

    func testMissingDatabaseFailsToOpen() {
        XCTAssertThrowsError(try SQLiteFoodRepository(path: "/nonexistent/nutrition.sqlite"))
    }
}
