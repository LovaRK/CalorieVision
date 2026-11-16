import Foundation

/// The few numbers the Today widget shows. The app writes it; the widget only reads it,
/// so the widget never opens the meal database (ADR-016).
public struct WidgetSnapshot: Sendable, Codable, Equatable {
    public struct Day: Sendable, Codable, Equatable {
        public let day: Date
        public let kilocalories: Decimal
        public let isLogged: Bool
    }

    public let generatedAt: Date
    public let todayKilocalories: Decimal
    public let todayMealCount: Int
    public let goalKilocalories: Decimal?
    /// Seven local days, oldest first, ending with the day of `generatedAt`.
    public let days: [Day]

    public init(trend: WeeklyTrend, goal: DailyGoal, generatedAt: Date) {
        self.generatedAt = generatedAt
        let today = trend.days.last
        todayKilocalories = today?.summary.kilocalories ?? 0
        todayMealCount = today?.mealCount ?? 0
        goalKilocalories = goal.kilocalories
        days = trend.days.map { Day(day: $0.day, kilocalories: $0.summary.kilocalories, isLogged: $0.isLogged) }
    }

    /// A snapshot is about a specific day. After midnight, an old one must not be shown
    /// as "today"; the widget shows "Open CalorieVision" until the app refreshes it.
    public func isCurrent(at date: Date, calendar: Calendar) -> Bool {
        calendar.isDate(generatedAt, inSameDayAs: date)
    }
}
