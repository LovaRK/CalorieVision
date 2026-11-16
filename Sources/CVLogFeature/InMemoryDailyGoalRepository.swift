import CVDomain

/// Non-persistent goal storage for previews and persistence fallbacks.
public final class InMemoryDailyGoalRepository: DailyGoalRepository, @unchecked Sendable {
    private var goal = DailyGoal()
    public init() {}
    public func dailyGoal() throws -> DailyGoal { goal }
    public func saveDailyGoal(_ goal: DailyGoal) throws { self.goal = goal }
}
