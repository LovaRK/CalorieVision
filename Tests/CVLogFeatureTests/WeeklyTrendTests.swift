import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-015. Food is 100 kcal per 100 g (TEST VALUE), so grams logged = kcal.
final class WeeklyTrendTests: XCTestCase {
    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )

    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ text: String, _ zone: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: zone)!
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)!
    }

    private func meal(kcal: Decimal, at date: Date) throws -> MealEntry {
        try MealLogger(now: { date }).makeMeal(food: food, amount: .grams(kcal))
    }

    private let india = "Asia/Kolkata"

    func testSevenDaysOldestFirstEndingToday() {
        let cal = calendar(india)
        let trend = WeeklyTrend(meals: [], endingOn: date("2026-11-16 17:00", india), calendar: cal)
        XCTAssertEqual(trend.days.count, 7)
        XCTAssertEqual(trend.days.first?.day, date("2026-11-10 00:00", india))
        XCTAssertEqual(trend.days.last?.day, date("2026-11-16 00:00", india))
        XCTAssertTrue(trend.days.allSatisfy { !$0.isLogged && $0.summary.kilocalories == 0 })
        XCTAssertNil(trend.averageKilocaloriesPerLoggedDay, "an empty week has no average")
    }

    func testMealsGroupByLocalDayAtMidnightBoundary() throws {
        let cal = calendar(india)
        let meals = [
            try meal(kcal: 300, at: date("2026-11-15 23:59", india)),
            try meal(kcal: 200, at: date("2026-11-16 00:01", india)),
            try meal(kcal: 100, at: date("2026-11-16 13:00", india)),
        ]
        let trend = WeeklyTrend(meals: meals, endingOn: date("2026-11-16 17:00", india), calendar: cal)
        XCTAssertEqual(trend.days[5].summary.kilocalories, 300) // 15 Nov
        XCTAssertEqual(trend.days[6].summary.kilocalories, 300) // 16 Nov: 200 + 100
        XCTAssertEqual(trend.days[6].mealCount, 2)
        XCTAssertEqual(trend.totalKilocalories, 600)
    }

    func testMealsOutsideTheWindowAreIgnored() throws {
        let cal = calendar(india)
        let meals = [
            try meal(kcal: 999, at: date("2026-11-09 23:59", india)), // 8th day back
            try meal(kcal: 111, at: date("2026-11-10 00:00", india)), // first day of window
            try meal(kcal: 777, at: date("2026-11-17 08:00", india)), // tomorrow
        ]
        let trend = WeeklyTrend(meals: meals, endingOn: date("2026-11-16 17:00", india), calendar: cal)
        XCTAssertEqual(trend.totalKilocalories, 111)
        XCTAssertEqual(trend.loggedDays.map(\.day), [date("2026-11-10 00:00", india)])
    }

    func testAverageCountsOnlyLoggedDaysAndRoundsHalfUp() throws {
        let cal = calendar(india)
        let meals = [
            try meal(kcal: 100, at: date("2026-11-12 09:00", india)),
            try meal(kcal: 201, at: date("2026-11-14 09:00", india)),
        ]
        let trend = WeeklyTrend(meals: meals, endingOn: date("2026-11-16 17:00", india), calendar: cal)
        // (100 + 201) / 2 logged days = 150.5 → 151 — not 301 / 7 days.
        XCTAssertEqual(trend.averageKilocaloriesPerLoggedDay, 151)
        XCTAssertEqual(trend.loggedDays.count, 2)
    }

    /// US clocks go back on 1 Nov 2026: that day has 25 hours.
    func testDaylightSavingWeekStillHasSevenDistinctDays() throws {
        let zone = "America/New_York"
        let cal = calendar(zone)
        let meals = [
            try meal(kcal: 100, at: date("2026-11-01 23:30", zone)),
            try meal(kcal: 200, at: date("2026-11-02 00:30", zone)),
        ]
        let trend = WeeklyTrend(meals: meals, endingOn: date("2026-11-04 12:00", zone), calendar: cal)
        XCTAssertEqual(trend.days.count, 7)
        XCTAssertEqual(Set(trend.days.map(\.day)).count, 7)
        XCTAssertEqual(trend.days.map { cal.component(.day, from: $0.day) }, [29, 30, 31, 1, 2, 3, 4])
        XCTAssertEqual(trend.days[3].summary.kilocalories, 100) // 1 Nov
        XCTAssertEqual(trend.days[4].summary.kilocalories, 200) // 2 Nov
    }

    @MainActor
    func testStoreTrendFollowsEditsAndDeletes() throws {
        let today = date("2026-11-16 12:00", india)
        let store = MealStore(
            foodRepository: InMemoryFoodRepository(foods: [food]),
            logger: MealLogger(now: { today }),
            now: { today }
        )
        try store.log(food: food, amount: .grams(250))
        XCTAssertEqual(store.weeklyTrend(calendar: calendar(india)).days.last?.summary.kilocalories, 250)
        try store.edit(try XCTUnwrap(store.meals.first), food: food, amount: .grams(400))
        XCTAssertEqual(store.weeklyTrend(calendar: calendar(india)).days.last?.summary.kilocalories, 400)
        try store.delete(try XCTUnwrap(store.meals.first))
        XCTAssertFalse(try XCTUnwrap(store.weeklyTrend(calendar: calendar(india)).days.last).isLogged)
    }
}
