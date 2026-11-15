import Testing
import Foundation
import CVDomain
import CVNutrition

struct GoldenTests {

    private struct GoldenFixture: Decodable {
        let note: String
        let cases: [GoldenCase]
    }

    struct GoldenCase: Sendable, Decodable, CustomTestStringConvertible {
        let name: String
        let food: FoodRecord
        let amount: NutritionAmount
        let expected: Expected?
        let expectedError: String?

        var testDescription: String { name }

        struct Expected: Sendable, Decodable {
            let kilocalories: String
            let proteinGrams: String
            let carbohydratesGrams: String
            let fatGrams: String
            let fiberGrams: String
            let gramsUsed: String
        }
    }

    private static let cases: [GoldenCase] = {
        let url = Bundle.module.url(forResource: "golden_cases", withExtension: "json", subdirectory: "Fixtures")!
        let data = try! Data(contentsOf: url)
        return try! JSONDecoder().decode(GoldenFixture.self, from: data).cases
    }()

    @Test(arguments: cases)
    func check(_ c: GoldenCase) throws {
        let calculator = NutritionCalculator()

        if let expected = c.expected {
            let result = try calculator.calculate(food: c.food, amount: c.amount)

            #expect(result.kilocalories == Decimal(string: expected.kilocalories))
            #expect(result.proteinGrams == Decimal(string: expected.proteinGrams))
            #expect(result.carbohydratesGrams == Decimal(string: expected.carbohydratesGrams))
            #expect(result.fatGrams == Decimal(string: expected.fatGrams))
            #expect(result.fiberGrams == Decimal(string: expected.fiberGrams))
            #expect(result.gramsUsed == Decimal(string: expected.gramsUsed))
            #expect(result.sourceProvenance == c.food.sourceProvenance)
            #expect(result.databaseVersion == c.food.databaseVersion)
            #expect(result.calculationVersion == NutritionCalculator.calculationVersion)
        } else if let expectedError = c.expectedError {
            do {
                _ = try calculator.calculate(food: c.food, amount: c.amount)
                #expect(Bool(false), "Expected error \(expectedError), but no error was thrown")
            } catch {
                #expect((error as? NutritionCalculatorError)?.errorCode == expectedError)
            }
        }
    }
}
