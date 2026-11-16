import Foundation
import CVDomain

/// Errors thrown by the meal-logging feature.
public enum MealLoggingError: Error, Sendable, Equatable, LocalizedError {
    case foodNotFound(FoodID)
    case userFoodsUnavailable
    case templateNameMissing
    case templateEmpty
    /// Foods of a template that are no longer in the catalog (names), so nothing was logged.
    case templateFoodsMissing([String])

    public var errorDescription: String? {
        switch self {
        case .foodNotFound:
            return "This food is no longer in the food database, so it can't be logged again. Search for it instead."
        case .userFoodsUnavailable:
            return "Foods from labels can't be saved right now."
        case .templateNameMissing:
            return "Give the template a name."
        case .templateEmpty:
            return "Choose at least one meal for the template."
        case .templateFoodsMissing(let names):
            return "Nothing was logged. No longer in the food database: \(names.joined(separator: ", ")). "
                + "Delete this template and make a new one."
        }
    }
}
