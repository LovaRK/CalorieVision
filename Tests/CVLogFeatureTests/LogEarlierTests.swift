import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-020. Food is 100 kcal per 100 g (TEST VALUE), so grams logged = kcal.
@MainActor
final class LogEarlierTests: XCTestCase {
    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )
    /// 16 Nov 2026 12:00 in Asia/Kolkata.
    private let noon = Date(timeIntervalSince1970: 1_794_810_600)
    private let hour: TimeInterval = 3600
    private let day: TimeInterval = 24 * 3600

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar
    }

    private func makeStore() -> MealStore {
        let date = noon
        let now: @Sendable () -> Date = { date }
        return MealStore(foodRepository: InMemoryFoodRepository(foods: [food]), logger: MealLogger(now: now), now: now)
    }

    func testDefaultIsNow() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(100))
        XCTAssertEqual(store.meals.first?.createdAt, noon)
    }

    func testEarlierTodayCountsTowardToday() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(300), at: noon - 5 * hour)
        XCTAssertEqual(store.meals.first?.createdAt, noon - 5 * hour)
        XCTAssertEqual(store.todaySummary(calendar: calendar).kilocalories, 300)
    }

    func testPreviousDayLandsOnThatDayInTheTrendNotToday() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(400), at: noon - day)
        XCTAssertEqual(store.todaySummary(calendar: calendar).kilocalories, 0)
        let trend = store.weeklyTrend(calendar: calendar)
        XCTAssertEqual(trend.days[5].summary.kilocalories, 400) // yesterday
        XCTAssertFalse(trend.days[6].isLogged)
    }

    func testFutureTimeIsRejectedAndNothingIsSaved() {
        let store = makeStore()
        XCTAssertThrowsError(try store.log(food: food, amount: .grams(100), at: noon + hour)) {
            XCTAssertEqual($0 as? MealLoggingError, .timeInFuture)
        }
        XCTAssertTrue(store.meals.isEmpty)
    }

    func testSmallClockDriftIsTreatedAsNow() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(100), at: noon + 30)
        XCTAssertEqual(store.meals.first?.createdAt, noon, "never stored in the future")
    }

    func testMoreThanAYearBackIsRejected() {
        let store = makeStore()
        XCTAssertThrowsError(try store.log(food: food, amount: .grams(100), at: noon - 400 * day)) {
            XCTAssertEqual($0 as? MealLoggingError, .timeTooOld)
        }
        XCTAssertNoThrow(try store.log(food: food, amount: .grams(100), at: noon - 360 * day))
    }

    func testEditMovesMealToAnotherDayAndKeepsIdentity() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(250))
        let original = try XCTUnwrap(store.meals.first)
        try store.edit(original, food: food, amount: .grams(250), at: noon - 2 * day)
        let edited = try XCTUnwrap(store.meals.first)
        XCTAssertEqual(edited.id, original.id)
        XCTAssertEqual(edited.createdAt, noon - 2 * day)
        XCTAssertEqual(store.todaySummary(calendar: calendar).kilocalories, 0)
        XCTAssertEqual(store.weeklyTrend(calendar: calendar).days[4].summary.kilocalories, 250)
    }

    func testAMealThatAgedPastTheLimitStaysEditableButCannotBeMovedToAnotherOldTime() throws {
        let clock = TestClock(noon)
        let now: @Sendable () -> Date = { clock.value }
        let store = MealStore(foodRepository: InMemoryFoodRepository(foods: [food]), logger: MealLogger(now: now), now: now)
        try store.log(food: food, amount: .grams(100), at: noon - 360 * day)
        let old = try XCTUnwrap(store.meals.first)

        clock.value = noon + 30 * day // the meal is now 390 days old
        try store.edit(old, food: food, amount: .grams(150))
        XCTAssertEqual(store.meals.first?.createdAt, old.createdAt)
        XCTAssertEqual(store.meals.first?.result.kilocalories, 150)
        try store.edit(old, food: food, amount: .grams(160), at: old.createdAt)
        XCTAssertEqual(store.meals.first?.result.kilocalories, 160)
        XCTAssertThrowsError(try store.edit(old, food: food, amount: .grams(160), at: noon - 380 * day)) {
            XCTAssertEqual($0 as? MealLoggingError, .timeTooOld)
        }
    }

    func testEditToAFutureTimeFailsAndLeavesTheMealUntouched() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(100))
        let meal = try XCTUnwrap(store.meals.first)
        XCTAssertThrowsError(try store.edit(meal, food: food, amount: .grams(500), at: noon + day))
        XCTAssertEqual(store.meals.first, meal)
    }

    func testTimeChangeIsSeenByHealthSyncPlan() throws {
        let store = makeStore()
        try store.log(food: food, amount: .grams(100))
        let first = store.healthSyncPlan(written: [:], since: .distantPast)
        let written = Dictionary(uniqueKeysWithValues: first.toWrite.map { ($0.mealID, $0.fingerprint) })
        try store.edit(try XCTUnwrap(store.meals.first), food: food, amount: .grams(100), at: noon - hour)
        XCTAssertEqual(store.healthSyncPlan(written: written, since: .distantPast).toWrite.count, 1)
    }
}

/// A clock the test can move forward.
private final class TestClock: @unchecked Sendable {
    var value: Date
    init(_ value: Date) { self.value = value }
}
