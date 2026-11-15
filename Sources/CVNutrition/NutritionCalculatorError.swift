/// Errors thrown by `NutritionCalculator` for invalid input.
public enum NutritionCalculatorError: Error, Sendable, Equatable {
    case negativeAmount
    case nonPositiveServingCount
    case unknownServingID(String)
    case nonPositiveServingGrams(String)
    case invalidFoodRecord(String)
}

public extension NutritionCalculatorError {
    /// Stable, human-readable code for the error family (ignores associated values).
    var errorCode: String {
        switch self {
        case .negativeAmount: return "negativeAmount"
        case .nonPositiveServingCount: return "nonPositiveServingCount"
        case .unknownServingID: return "unknownServingID"
        case .nonPositiveServingGrams: return "nonPositiveServingGrams"
        case .invalidFoodRecord: return "invalidFoodRecord"
        }
    }
}
