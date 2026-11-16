import Foundation
import CVDomain

/// Errors thrown by the meal-logging feature.
public enum MealLoggingError: Error, Sendable, Equatable, LocalizedError {
    case foodNotFound(FoodID)
    case userFoodsUnavailable

    public var errorDescription: String? {
        switch self {
        case .foodNotFound:
            return "This food is no longer in the food database, so it can't be logged again. Search for it instead."
        case .userFoodsUnavailable:
            return "Foods from labels can't be saved right now."
        }
    }
}
