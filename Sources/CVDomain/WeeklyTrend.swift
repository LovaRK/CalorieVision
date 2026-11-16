import Foundation

/// One local calendar day in a trend (ADR-015).
public struct DaySummary: Sendable, Equatable, Identifiable {
    /// Start of the day in the calendar used to build the trend.
    public let day: Date
    public let mealCount: Int
    public let summary: DailyNutritionSummary

    public var id: Date { day }

    /// A day with no meals is "not logged", which is different from eating 0 kcal.
    public var isLogged: Bool { mealCount > 0 }
}

/// The last `dayCount` local calendar days, oldest first, ending with the day of
/// `now`. Totals are sums of each meal's saved, already-calculated result, so a
/// trend never changes when the food catalog changes.
public struct WeeklyTrend: Sendable, Equatable {
    public let days: [DaySummary]

    public init(meals: [MealEntry], endingOn now: Date, dayCount: Int = 7, calendar: Calendar) {
        let today = calendar.startOfDay(for: now)
        var days: [DaySummary] = []
        for offset in stride(from: dayCount - 1, through: 0, by: -1) {
            // Adding calendar days (not 24-hour blocks) keeps daylight-saving weeks correct.
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayMeals = meals.filter { calendar.isDate($0.createdAt, inSameDayAs: day) }
            days.append(DaySummary(day: day, mealCount: dayMeals.count, summary: DailyNutritionSummary(meals: dayMeals)))
        }
        self.days = days
    }

    public var loggedDays: [DaySummary] { days.filter(\.isLogged) }

    public var totalKilocalories: Decimal {
        days.reduce(0) { $0 + $1.summary.kilocalories }
    }

    /// Average kilocalories over days with at least one meal, whole kcal, half-up.
    /// `nil` when nothing was logged: an empty week has no average, not an average of 0.
    public var averageKilocaloriesPerLoggedDay: Decimal? {
        let logged = loggedDays
        guard !logged.isEmpty else { return nil }
        var average = logged.reduce(Decimal(0)) { $0 + $1.summary.kilocalories } / Decimal(logged.count)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &average, 0, .plain)
        return rounded
    }
}
