import Foundation
import XCTest
import CVDomain
import CVLogFeature

/// ADR-016. Food is 100 kcal per 100 g (TEST VALUE), so grams logged = kcal.
@MainActor
final class HealthAndWidgetTests: XCTestCase {
    private let food = FoodRecord(
        id: FoodID("test"), name: "Test food (TEST VALUE)", kilocaloriesPer100g: 100, proteinPer100g: 10,
        carbohydratesPer100g: 10, fatPer100g: 1, fiberPer100g: 1, servings: [],
        sourceProvenance: "TEST VALUE", databaseVersion: "t"
    )
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    private func calendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar
    }

    private func makeStore(at date: Date) -> MealStore {
        let now: @Sendable () -> Date = { date }
        return MealStore(foodRepository: InMemoryFoodRepository(foods: [food]), logger: MealLogger(now: now), now: now)
    }

    func testNewMealsAreWrittenAndNothingIsRemoved() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let plan = store.healthSyncPlan(written: [:], since: start.addingTimeInterval(-60))
        XCTAssertEqual(plan.toWrite.map(\.kilocalories), [200])
        XCTAssertTrue(plan.toRemove.isEmpty)
    }

    func testUnchangedMealIsNotWrittenAgain() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let first = store.healthSyncPlan(written: [:], since: .distantPast)
        let written = Dictionary(uniqueKeysWithValues: first.toWrite.map { ($0.mealID, $0.fingerprint) })
        XCTAssertTrue(store.healthSyncPlan(written: written, since: .distantPast).isEmpty)
    }

    func testEditedMealIsWrittenAgainWithNewValues() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let first = store.healthSyncPlan(written: [:], since: .distantPast)
        let written = Dictionary(uniqueKeysWithValues: first.toWrite.map { ($0.mealID, $0.fingerprint) })
        try store.edit(try XCTUnwrap(store.meals.first), food: food, amount: .grams(300))
        let plan = store.healthSyncPlan(written: written, since: .distantPast)
        XCTAssertEqual(plan.toWrite.map(\.kilocalories), [300])
        XCTAssertEqual(plan.toWrite.first?.mealID, first.toWrite.first?.mealID, "same meal, replaced in Health")
        XCTAssertTrue(plan.toRemove.isEmpty)
    }

    func testDeletedMealIsRemovedFromHealth() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let first = store.healthSyncPlan(written: [:], since: .distantPast)
        let written = Dictionary(uniqueKeysWithValues: first.toWrite.map { ($0.mealID, $0.fingerprint) })
        try store.delete(try XCTUnwrap(store.meals.first))
        let plan = store.healthSyncPlan(written: written, since: .distantPast)
        XCTAssertEqual(plan.toRemove, [first.toWrite[0].mealID])
        XCTAssertTrue(plan.toWrite.isEmpty)
    }

    func testMealsBeforeTheStartDateAreNeverBackFilled() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let plan = store.healthSyncPlan(written: [:], since: start.addingTimeInterval(1))
        XCTAssertTrue(plan.isEmpty, "history from before the user turned sync on is not exported")
    }

    func testMealOlderThanStartAlreadyWrittenIsStillRemovedWhenDeleted() throws {
        // A meal written earlier stays tracked even if `since` later moves; deleting it removes it.
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(200))
        let id = try XCTUnwrap(store.meals.first).id
        try store.delete(try XCTUnwrap(store.meals.first))
        let plan = store.healthSyncPlan(written: [id: "x"], since: start.addingTimeInterval(1))
        XCTAssertEqual(plan.toRemove, [id])
    }

    func testWidgetSnapshotHasTodayAndSevenDays() throws {
        let store = makeStore(at: start)
        try store.saveDailyGoal(DailyGoal(kilocalories: 1800))
        try store.log(food: food, amount: .grams(250))
        let snapshot = store.widgetSnapshot(calendar: calendar())
        XCTAssertEqual(snapshot.todayKilocalories, 250)
        XCTAssertEqual(snapshot.todayMealCount, 1)
        XCTAssertEqual(snapshot.goalKilocalories, 1800)
        XCTAssertEqual(snapshot.days.count, 7)
        XCTAssertEqual(snapshot.days.filter(\.isLogged).count, 1)
    }

    func testWidgetSnapshotRoundTripsAndGoesStaleAfterMidnight() throws {
        let store = makeStore(at: start)
        try store.log(food: food, amount: .grams(250))
        let snapshot = store.widgetSnapshot(calendar: calendar())
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(decoded, snapshot)
        XCTAssertTrue(snapshot.isCurrent(at: start.addingTimeInterval(60), calendar: calendar()))
        XCTAssertFalse(snapshot.isCurrent(at: start.addingTimeInterval(36 * 3600), calendar: calendar()))
    }

    func testStoreReportsChangesToTheObserver() throws {
        let store = makeStore(at: start)
        var count = 0
        store.onDataChanged = { _ in count += 1 }
        try store.log(food: food, amount: .grams(100))
        try store.saveDailyGoal(DailyGoal(kilocalories: 2000))
        XCTAssertEqual(count, 2)
    }
}
