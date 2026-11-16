import Foundation
import Testing
import CVDomain
import CVNutrition
@testable import CVCapture

struct LabelFoodBuilderTests {
    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }
    private let created = Date(millisecondsSince1970: 1_800_000_000_000)

    @Test func per100gValuesAreKeptExactly() throws {
        let food = try LabelFoodBuilder.makeFood(
            name: "  Test biscuit (TEST VALUE)  ",
            values: ConfirmedLabelValues(
                basis: .per100g, servingSizeGrams: dec("30"), kilocalories: dec("502"),
                protein: dec("7.2"), carbohydrates: dec("60.3"), fat: dec("25.6"), fiber: dec("2.1")
            ),
            barcode: GTIN("4006381333931"), id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            createdAt: created
        )
        #expect(food.id.rawValue == "user:00000000-0000-0000-0000-000000000001")
        #expect(food.id.isUserFood)
        #expect(food.name == "Test biscuit (TEST VALUE)")
        #expect(food.kilocaloriesPer100g == dec("502"))
        #expect(food.proteinPer100g == dec("7.2"))
        #expect(food.servings == [Serving(id: "label-serving", name: "1 serving (from label, 30 g)", grams: dec("30"))])
        #expect(food.sourceProvenance == "user-label:1800000000000:gtin:04006381333931")
        #expect(food.databaseVersion == "user")
    }

    @Test func perServingValuesAreScaledTo100g() throws {
        let food = try LabelFoodBuilder.makeFood(
            name: "Cereal (TEST VALUE)",
            values: ConfirmedLabelValues(
                basis: .perServing, servingSizeGrams: dec("55"), kilocalories: dec("230"),
                protein: dec("3"), carbohydrates: dec("37"), fat: dec("8"), fiber: dec("4")
            ),
            barcode: nil, createdAt: created
        )
        #expect(food.kilocaloriesPer100g == dec("418.18")) // 230 * 100 / 55, half-up to 2 dp
        #expect(food.proteinPer100g == dec("5.45"))
        #expect(food.carbohydratesPer100g == dec("67.27"))
        #expect(food.fatPer100g == dec("14.55"))
        #expect(food.fiberPer100g == dec("7.27"))

        // One label serving through the deterministic calculator gives back the label's numbers.
        let result = try NutritionCalculator().calculate(food: food, amount: .servings(count: 1, servingID: "label-serving"))
        #expect(result.kilocalories == dec("230"))
        #expect(result.proteinGrams == dec("3"))
        #expect(result.carbohydratesGrams == dec("37"))
        #expect(result.fatGrams == dec("8"))
        #expect(result.fiberGrams == dec("4"))
    }

    @Test func invalidInputIsRejected() {
        let ok = ConfirmedLabelValues(basis: .per100g, servingSizeGrams: nil, kilocalories: 1, protein: 1, carbohydrates: 1, fat: 1, fiber: 1)
        #expect(throws: LabelFoodError.emptyName) {
            try LabelFoodBuilder.makeFood(name: "   ", values: ok, barcode: nil, createdAt: created)
        }
        var perServing = ok
        perServing.basis = .perServing
        #expect(throws: LabelFoodError.missingServingSize) {
            try LabelFoodBuilder.makeFood(name: "x", values: perServing, barcode: nil, createdAt: created)
        }
        var negative = ok
        negative.fat = -1
        #expect(throws: LabelFoodError.negativeValue) {
            try LabelFoodBuilder.makeFood(name: "x", values: negative, barcode: nil, createdAt: created)
        }
        var huge = ok
        huge.servingSizeGrams = 6000
        #expect(throws: LabelFoodError.servingTooLarge) {
            try LabelFoodBuilder.makeFood(name: "x", values: huge, barcode: nil, createdAt: created)
        }
    }
}
