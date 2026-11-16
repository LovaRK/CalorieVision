import CVDomain

/// Errors thrown by the meal-logging feature.
public enum MealLoggingError: Error, Sendable, Equatable {
    case foodNotFound(FoodID)
}
