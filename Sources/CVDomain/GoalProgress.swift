import Foundation

/// How a day's total compares with one goal (ADR-021). All amounts stay `Decimal`;
/// `fraction` exists only to draw a bar.
public struct GoalProgress: Sendable, Equatable {
    public let value: Decimal
    public let goal: Decimal

    /// `nil` when there is no goal or it is not positive: an unset goal is not a goal of zero.
    public init?(value: Decimal, goal: Decimal?) {
        guard let goal, goal > 0 else { return nil }
        self.value = value
        self.goal = goal
    }

    /// Goal minus total; negative when over.
    public var remaining: Decimal { goal - value }

    public var isOver: Bool { value > goal }

    /// 0...1 for a progress bar; stays full when over (the text says by how much).
    public var fraction: Double {
        let ratio = NSDecimalNumber(decimal: value / goal).doubleValue
        return min(max(ratio, 0), 1)
    }
}
