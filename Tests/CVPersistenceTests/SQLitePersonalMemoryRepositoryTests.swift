import Foundation
import XCTest
import CVDomain
import CVPersistence

/// TEST VALUES only.
final class SQLitePersonalMemoryRepositoryTests: XCTestCase {
    private var directory: URL!
    private var path: String!
    private var repository: SQLitePersonalMemoryRepository!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "PersonalMemoryTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        path = directory.appending(path: "meals.sqlite").path(percentEncoded: false)
        repository = SQLitePersonalMemoryRepository(database: try UserDatabase(path: path))
    }

    override func tearDownWithError() throws {
        repository = nil
        try? FileManager.default.removeItem(at: directory)
    }

    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600

    func testMigrationV3IsApplied() throws {
        XCTAssertEqual(try UserDatabase(path: path).appliedMigrations(), ["v1", "v2", "v3", "v4", "v5"])
    }

    func testDailyGoalPersists() throws {
        let database = try UserDatabase(path: path)
        let goals = SQLiteDailyGoalRepository(database: database)
        let expected = DailyGoal(kilocalories: 2000, proteinGrams: 120, carbohydratesGrams: 250, fatGrams: 70)
        try goals.saveDailyGoal(expected)
        XCTAssertEqual(try SQLiteDailyGoalRepository(database: try UserDatabase(path: path)).dailyGoal(), expected)
    }

    func testChoicesFilterByLabelNewestFirstAndSurviveReopen() throws {
        try repository.recordChoice(LabelChoice(label: "soup", foodID: FoodID("dal"), chosenAt: t0))
        try repository.recordChoice(LabelChoice(label: "soup", foodID: FoodID("sambar"), chosenAt: t0 + 60))
        try repository.recordChoice(LabelChoice(label: "curry", foodID: FoodID("chicken"), chosenAt: t0 + 120))

        let reopened = SQLitePersonalMemoryRepository(database: try UserDatabase(path: path))
        let soup = try reopened.choices(forLabels: ["soup"])
        XCTAssertEqual(soup.map(\.foodID.rawValue), ["sambar", "dal"])
        XCTAssertEqual(soup.first?.chosenAt, t0 + 60)
        XCTAssertEqual(try reopened.choices(forLabels: ["soup", "curry"]).count, 3)
        XCTAssertEqual(try reopened.choices(forLabels: []).count, 0)

        try reopened.forgetChoices()
        XCTAssertTrue(try reopened.choices(forLabels: ["soup", "curry"]).isEmpty)
    }

    func testOldChoicesArePrunedOnWrite() throws {
        try repository.recordChoice(LabelChoice(label: "soup", foodID: FoodID("old"), chosenAt: t0))
        try repository.recordChoice(LabelChoice(label: "soup", foodID: FoodID("new"), chosenAt: t0 + 400 * day))
        XCTAssertEqual(try repository.choices(forLabels: ["soup"]).map(\.foodID.rawValue), ["new"])
    }

    func testChoicesPerLabelAreCapped() throws {
        for i in 0..<(SQLitePersonalMemoryRepository.maxChoicesPerLabel + 5) {
            try repository.recordChoice(LabelChoice(label: "rice", foodID: FoodID("f\(i)"), chosenAt: t0 + Double(i)))
        }
        let kept = try repository.choices(forLabels: ["rice"])
        XCTAssertEqual(kept.count, SQLitePersonalMemoryRepository.maxChoicesPerLabel)
        XCTAssertEqual(kept.first?.foodID.rawValue, "f\(SQLitePersonalMemoryRepository.maxChoicesPerLabel + 4)")
    }

    func testFavorites() throws {
        try repository.setFavorite(FoodID("rice"), true, at: t0)
        try repository.setFavorite(FoodID("dal"), true, at: t0 + 1)
        try repository.setFavorite(FoodID("rice"), true, at: t0 + 2) // already a favorite: keeps its place
        XCTAssertEqual(try repository.favoriteFoodIDs().map(\.rawValue), ["dal", "rice"])
        try repository.setFavorite(FoodID("dal"), false, at: t0 + 3)
        XCTAssertEqual(try repository.favoriteFoodIDs().map(\.rawValue), ["rice"])
    }

    func testTemplatesRoundTripExactly() throws {
        let breakfast = MealTemplate(
            name: "Breakfast",
            items: [
                .init(foodID: FoodID("idli"), foodName: "Idli",
                      amount: .servings(count: 3, servingID: ServingID("piece"))),
                .init(foodID: FoodID("sambar"), foodName: "Sambar", amount: .grams(Decimal(string: "150.5")!)),
            ],
            createdAt: t0
        )
        let lunch = MealTemplate(name: "Lunch", items: [.init(foodID: FoodID("rice"), foodName: "Rice", amount: .grams(200))],
                                 createdAt: t0 + 10)
        try repository.saveTemplate(breakfast)
        try repository.saveTemplate(lunch)
        XCTAssertEqual(try repository.templates(), [lunch, breakfast])

        try repository.deleteTemplate(id: lunch.id)
        XCTAssertEqual(try repository.templates(), [breakfast])
    }
}
