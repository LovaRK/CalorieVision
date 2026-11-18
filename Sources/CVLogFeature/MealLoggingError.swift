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
    /// A meal can't be logged for a time that hasn't happened yet.
    case timeInFuture
    /// Meals older than a year are outside what the app keeps trends for.
    case timeTooOld

    public var errorDescription: String? {
        switch self {
        case .timeInFuture:
            return String(localized: "meal-error.time-in-future", defaultValue: "A meal can't be logged for a time in the future.", bundle: .module)
        case .timeTooOld:
            return String(localized: "meal-error.time-too-old", defaultValue: "Meals can be logged up to a year back.", bundle: .module)
        case .foodNotFound:
            return String(localized: "meal-error.food-not-found", defaultValue: "This food is no longer in the food database, so it can't be logged again. Search for it instead.", bundle: .module)
        case .userFoodsUnavailable:
            return String(localized: "meal-error.user-foods-unavailable", defaultValue: "Foods from labels can't be saved right now.", bundle: .module)
        case .templateNameMissing:
            return String(localized: "meal-error.template-name-missing", defaultValue: "Give the template a name.", bundle: .module)
        case .templateEmpty:
            return String(localized: "meal-error.template-empty", defaultValue: "Choose at least one meal for the template.", bundle: .module)
        case .templateFoodsMissing(let names):
            return String(format: String(localized: "meal-error.template-foods-missing", defaultValue: "Nothing was logged. No longer in the food database: %@. Delete this template and make a new one.", bundle: .module), names.joined(separator: ", "))
        }
    }
}
