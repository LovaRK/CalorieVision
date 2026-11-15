import Foundation
import XCTest
import CVDomain
import CVNutrition

final class GoldenTests: XCTestCase {

    private struct GoldenFixture: Decodable {
        let note: String
        let cases: [GoldenCase]
    }

    private struct GoldenCase: Decodable {
        let name: String
        let food: FoodRecord
        let amount: NutritionAmount
        let expected: Expected?
        let expectedError: String?

        struct Expected: Decodable {
            let kilocalories: String
            let proteinGrams: String
            let carbohydratesGrams: String
            let fatGrams: String
            let fiberGrams: String
            let gramsUsed: String
        }
    }

    private var fixture: GoldenFixture!

    override func setUpWithError() throws {
        let data = try Data(contentsOf: Self.fixtureURL())
        fixture = try JSONDecoder().decode(GoldenFixture.self, from: data)
    }

    func testGoldenCases() throws {
        let calculator = NutritionCalculator()

        for goldenCase in fixture.cases {
            do {
                let result = try calculator.calculate(food: goldenCase.food, amount: goldenCase.amount)
                let expected = try XCTUnwrap(goldenCase.expected, "case '\(goldenCase.name)' expected a result")

                XCTAssertEqual(result.kilocalories, Decimal(string: expected.kilocalories), goldenCase.name)
                XCTAssertEqual(result.proteinGrams, Decimal(string: expected.proteinGrams), goldenCase.name)
                XCTAssertEqual(result.carbohydratesGrams, Decimal(string: expected.carbohydratesGrams), goldenCase.name)
                XCTAssertEqual(result.fatGrams, Decimal(string: expected.fatGrams), goldenCase.name)
                XCTAssertEqual(result.fiberGrams, Decimal(string: expected.fiberGrams), goldenCase.name)
                XCTAssertEqual(result.gramsUsed, Decimal(string: expected.gramsUsed), goldenCase.name)
                XCTAssertEqual(result.calculationVersion, NutritionCalculator.calculationVersion, goldenCase.name)
                XCTAssertEqual(
                    result.provenance,
                    "\(goldenCase.food.sourceProvenance)@\(goldenCase.food.databaseVersion)",
                    goldenCase.name
                )
            } catch {
                if let expectedError = goldenCase.expectedError {
                    XCTAssertEqual(
                        (error as? NutritionCalculatorError)?.errorCode,
                        expectedError,
                        "case '\(goldenCase.name)' threw the wrong error"
                    )
                } else {
                    XCTFail("case '\(goldenCase.name)' threw unexpectedly: \(error)")
                }
            }
        }
    }

    private static func fixtureURL() -> URL {
        let thisFile = URL(fileURLWithPath: #filePath)
        return thisFile
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
            .appendingPathComponent("golden_cases.json")
    }
}
