import Foundation
import CVDomain

/// Shared, consistent number/amount/time formatting for meal display.
public enum MealFormatting {
    public static func kcal(_ value: Decimal) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }

    public static func grams(_ value: Decimal) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + " g"
    }

    public static func amount(_ amount: NutritionAmount, food: FoodRecord) -> String {
        switch amount {
        case .grams(let grams):
            return grams.formatted(.number.precision(.fractionLength(1))) + " g"
        case .servings(let count, let servingID):
            let name = food.servings.first { $0.id == servingID }?.name ?? servingID.rawValue
            return count.formatted(.number.precision(.fractionLength(0))) + " x " + name
        }
    }

    public static func time(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
