import Foundation
import Testing
import CVDomain
import CVNutrition

struct NutritionVectorContractTests {

    private struct VectorFile: Decodable {
        let formatVersion: Int
        let vectors: [Vector]
    }

    private struct Vector: Decodable, CustomTestStringConvertible {
        let id: String
        let food: RawFood
        let amount: RawAmount
        /// Exactly one of `expected` (a result) or `expectedError` (an input every platform must reject).
        let expected: RawExpected?
        let expectedError: String?

        var testDescription: String { id }
    }

    private struct RawFood: Decodable {
        let id: RawFoodID
        let name: String
        let kilocaloriesPer100g: String
        let proteinPer100g: String
        let carbohydratesPer100g: String
        let fatPer100g: String
        let fiberPer100g: String
        let servings: [RawServing]
        let sourceProvenance: String
        let databaseVersion: String

        func foodRecord() throws -> FoodRecord {
            FoodRecord(
                id: FoodID(id.rawValue),
                name: name,
                kilocaloriesPer100g: try decimal(kilocaloriesPer100g),
                proteinPer100g: try decimal(proteinPer100g),
                carbohydratesPer100g: try decimal(carbohydratesPer100g),
                fatPer100g: try decimal(fatPer100g),
                fiberPer100g: try decimal(fiberPer100g),
                servings: try servings.map { try $0.serving() },
                sourceProvenance: sourceProvenance,
                databaseVersion: databaseVersion
            )
        }
    }

    private struct RawFoodID: Decodable {
        let rawValue: String
    }

    private struct RawServing: Decodable {
        let id: String
        let name: String
        let grams: String

        func serving() throws -> Serving {
            Serving(id: ServingID(id), name: name, grams: try decimal(grams))
        }
    }

    private struct RawAmount: Decodable {
        let grams: String?
        let servings: RawServingAmount?

        func nutritionAmount() throws -> NutritionAmount {
            if let grams {
                return .grams(try decimal(grams))
            }
            if let servings {
                return .servings(
                    count: try decimal(servings.count),
                    servingID: ServingID(servings.servingID)
                )
            }
            throw VectorError.invalidAmount
        }
    }

    private struct RawServingAmount: Decodable {
        let count: String
        let servingID: String
    }

    private struct RawExpected: Decodable {
        let kilocalories: String
        let proteinGrams: String
        let carbohydratesGrams: String
        let fatGrams: String
        let fiberGrams: String
        let gramsUsed: String
    }

    private enum VectorError: Error {
        case missingFile
        case unsupportedFormat(Int)
        case invalidAmount
        case invalidDecimal(String)
    }

    private static func decimal(_ value: String) throws -> Decimal {
        guard let result = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")) else {
            throw VectorError.invalidDecimal(value)
        }
        return result
    }

    private static func loadVectors() throws -> [Vector] {
        let testFile = URL(fileURLWithPath: #filePath)
        let repositoryRoot = testFile
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let vectorURL = repositoryRoot
            .appendingPathComponent("docs/golden/nutrition-vectors.json")

        guard FileManager.default.fileExists(atPath: vectorURL.path) else {
            throw VectorError.missingFile
        }

        let file = try JSONDecoder().decode(VectorFile.self, from: Data(contentsOf: vectorURL))
        guard file.formatVersion == 1 else {
            throw VectorError.unsupportedFormat(file.formatVersion)
        }
        return file.vectors
    }

    @Test(arguments: try loadVectors())
    private func recomputesEveryPublishedVector(_ vector: Vector) throws {
        let food = try vector.food.foodRecord()
        let amount = try vector.amount.nutritionAmount()

        if let expectedError = vector.expectedError {
            #expect(vector.expected == nil, "a vector is either a result or a rejection, never both")
            do {
                _ = try NutritionCalculator().calculate(food: food, amount: amount)
                Issue.record("\(vector.id) should have been rejected with \(expectedError)")
            } catch let error as NutritionCalculatorError {
                #expect(error.errorCode == expectedError)
            }
            return
        }
        guard let expected = vector.expected else {
            Issue.record("\(vector.id) has neither expected nor expectedError")
            return
        }

        let result = try NutritionCalculator().calculate(food: food, amount: amount)
        let expectedKilocalories = try Self.decimal(expected.kilocalories)
        let expectedProtein = try Self.decimal(expected.proteinGrams)
        let expectedCarbohydrates = try Self.decimal(expected.carbohydratesGrams)
        let expectedFat = try Self.decimal(expected.fatGrams)
        let expectedFiber = try Self.decimal(expected.fiberGrams)
        let expectedGrams = try Self.decimal(expected.gramsUsed)

        #expect(result.kilocalories == expectedKilocalories)
        #expect(result.proteinGrams == expectedProtein)
        #expect(result.carbohydratesGrams == expectedCarbohydrates)
        #expect(result.fatGrams == expectedFat)
        #expect(result.fiberGrams == expectedFiber)
        #expect(result.gramsUsed == expectedGrams)
    }
}
