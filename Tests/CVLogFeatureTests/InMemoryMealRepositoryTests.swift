import Foundation
import XCTest
import CVDomain
import CVLogFeature

final class InMemoryMealRepositoryTests: XCTestCase {

    // All values are TEST VALUES, not real nutrition data.
    private func makeMeal(createdAt: Date) -> MealEntry {
        MealEntry(
            id: UUID(),
            food: FoodRecord(
                id: FoodID("test-food"),
                name: "Test Food (TEST VALUE)",
                kilocaloriesPer100g: Decimal(string: "46.5")!,
                proteinPer100g: 0,
                carbohydratesPer100g: 0,
                fatPer100g: 0,
                fiberPer100g: 0,
                servings: [],
                sourceProvenance: "TEST VALUE",
                databaseVersion: "test-1.0.0"
            ),
            amount: .grams(Decimal(string: "75.55")!),
            result: NutritionResult(
                kilocalories: 35,
                proteinGrams: 0,
                carbohydratesGrams: 0,
                fatGrams: 0,
                fiberGrams: 0,
                gramsUsed: Decimal(string: "75.6")!,
                calculationVersion: "1.0.0",
                sourceProvenance: "TEST VALUE",
                databaseVersion: "test-1.0.0"
            ),
            createdAt: createdAt
        )
    }

    func testSameTimestampMostRecentlyInsertedFirst() throws {
        let same = Date(millisecondsSince1970: 100_000)
        let repo = InMemoryMealRepository()
        let m1 = makeMeal(createdAt: same)
        let m2 = makeMeal(createdAt: same)
        let m3 = makeMeal(createdAt: same)

        try repo.add(m1)
        try repo.add(m2)
        try repo.add(m3)

        XCTAssertEqual(try repo.allMeals().map(\.id), [m3.id, m2.id, m1.id])
    }

    func testNewestFirstThenMostRecentlyInserted() throws {
        let repo = InMemoryMealRepository()
        let m1 = makeMeal(createdAt: Date(millisecondsSince1970: 100_000))
        let m2 = makeMeal(createdAt: Date(millisecondsSince1970: 200_000))
        let m3 = makeMeal(createdAt: Date(millisecondsSince1970: 100_000))

        try repo.add(m1)
        try repo.add(m2)
        try repo.add(m3)

        XCTAssertEqual(try repo.allMeals().map(\.id), [m2.id, m3.id, m1.id])
    }

    func testMillisecondRoundTripIsStable() {
        let original = Date(timeIntervalSince1970: 1_731_700_000.123_456)
        let rounded = original.roundedToMilliseconds

        XCTAssertEqual(rounded.millisecondsSince1970, 1_731_700_000_123)
        XCTAssertEqual(rounded.roundedToMilliseconds, rounded)
        XCTAssertEqual(Date(millisecondsSince1970: rounded.millisecondsSince1970), rounded)
    }
}
