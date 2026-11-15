import Foundation
import XCTest
import CVDomain
import CVNutrition

final class RoundingTests: XCTestCase {

    private func makeFood(
        kcal: String, protein: String, carbs: String, fat: String, fiber: String
    ) -> FoodRecord {
        FoodRecord(
            id: FoodID("rounding-test"),
            name: "Rounding Test Food (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: kcal)!,
            proteinPer100g: Decimal(string: protein)!,
            carbohydratesPer100g: Decimal(string: carbs)!,
            fatPer100g: Decimal(string: fat)!,
            fiberPer100g: Decimal(string: fiber)!,
            servings: [],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        )
    }

    func testRoundHalfUpMacroToOneDecimal() throws {
        // Classic half-up boundary cases (built from exact Decimal strings, not Double).
        let food = makeFood(kcal: "100", protein: "0.05", carbs: "0.15", fat: "0.04", fiber: "0")
        let result = try NutritionCalculator().calculate(food: food, amount: .grams(100))

        XCTAssertEqual(result.proteinGrams, Decimal(string: "0.1"))
        XCTAssertEqual(result.carbohydratesGrams, Decimal(string: "0.2"))
        XCTAssertEqual(result.fatGrams, Decimal(string: "0.0"))
    }

    func testRoundHalfUpKcalToWholeNumber() throws {
        let food = makeFood(kcal: "123.5", protein: "0", carbs: "0", fat: "0", fiber: "0")
        let result = try NutritionCalculator().calculate(food: food, amount: .grams(100))

        XCTAssertEqual(result.kilocalories, Decimal(string: "124"))
    }
}
