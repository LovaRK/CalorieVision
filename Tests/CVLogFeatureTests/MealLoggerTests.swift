import Foundation
import XCTest
import CVDomain
import CVLogFeature

final class MealLoggerTests: XCTestCase {

    private func makeFood(kcal: String = "200") -> FoodRecord {
        FoodRecord(
            id: FoodID("test-food"),
            name: "Test Food (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: kcal)!,
            proteinPer100g: Decimal(string: "10")!,
            carbohydratesPer100g: Decimal(string: "20")!,
            fatPer100g: Decimal(string: "5")!,
            fiberPer100g: Decimal(string: "2")!,
            servings: [],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        )
    }

    func testPreviewReturnsResult() {
        let logger = MealLogger()
        let result = logger.preview(food: makeFood(), amount: .grams(150))
        XCTAssertEqual(result?.kilocalories, Decimal(string: "300"))
    }

    func testPreviewReturnsNilForInvalidAmount() {
        let logger = MealLogger()
        XCTAssertNil(logger.preview(food: makeFood(), amount: .grams(-5)))
    }

    func testParseGrams() {
        XCTAssertEqual(parseGrams("75.5"), Decimal(string: "75.5"))
        XCTAssertEqual(parseGrams("1,5"), Decimal(string: "1.5"))
        XCTAssertNil(parseGrams("7.5.5"))
        XCTAssertNil(parseGrams("200200"))
        XCTAssertNil(parseGrams(""))
        XCTAssertNil(parseGrams("-5"))
        XCTAssertNil(parseGrams("abc"))
        XCTAssertNil(parseGrams(","))
        XCTAssertNil(parseGrams("1,5000"))
    }

    func testParseGramsRejectsLoneDot() {
        XCTAssertNil(parseGrams("."))
        XCTAssertNil(parseGrams(" . "))
    }

    func testParseGramsRejectsThousandsComma() {
        XCTAssertNil(parseGrams("1,500"))
        XCTAssertNil(parseGrams("10,000"))
    }

    func testParseGramsRejectsAlphanumeric() {
        XCTAssertNil(parseGrams("12abc"))
        XCTAssertNil(parseGrams("abc12"))
    }

    func testParseGramsBoundary10000() {
        XCTAssertEqual(parseGrams("10000"), Decimal(string: "10000"))
        XCTAssertNil(parseGrams("10001"))
    }

    func testAmountFormatting() {
        let roti = FoodRecord(
            id: FoodID("test-roti"),
            name: "Roti (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "300")!,
            proteinPer100g: Decimal(string: "9")!,
            carbohydratesPer100g: Decimal(string: "46.5")!,
            fatPer100g: Decimal(string: "1.6")!,
            fiberPer100g: Decimal(string: "4.8")!,
            servings: [
                Serving(id: "roti", name: "One Roti (TEST VALUE)", grams: Decimal(string: "50")!),
                Serving(id: "small", name: "1 small roti (TEST VALUE)", grams: Decimal(string: "27")!),
            ],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        )

        XCTAssertEqual(
            MealFormatting.amount(.servings(count: Decimal(2), servingID: "roti"), food: roti),
            "2 x One Roti (TEST VALUE)"
        )
        XCTAssertEqual(
            MealFormatting.amount(.servings(count: Decimal(2), servingID: "small"), food: roti),
            "2 x small roti (TEST VALUE)"
        )
        XCTAssertEqual(
            MealFormatting.amount(.grams(Decimal(string: "75.5")!), food: roti),
            "75.5 g"
        )
    }
}
