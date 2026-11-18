import Foundation
import CVDomain

/// Sentences Siri and Shortcuts say or show (ADR-019). Plain facts from saved results; no advice.
public enum SpokenSummary {
    static func localizedForTesting(_ key: String, locale: Locale) -> String {
        String(localized: String.LocalizationValue(key), bundle: .module, locale: locale)
    }

    public static func today(kilocalories: Decimal, mealCount: Int, goal: Decimal?) -> String {
        guard mealCount > 0 else { return String(localized: "spoken.none-today", defaultValue: "You haven't logged anything today.", bundle: .module) }
        let meals = String.localizedStringWithFormat(String(localized: mealCount == 1 ? "spoken.meal.one" : "spoken.meal.many", defaultValue: mealCount == 1 ? "%d meal" : "%d meals", bundle: .module), mealCount)
        let eaten = MealFormatting.kcal(kilocalories)
        guard let goal else { return String(format: String(localized: "spoken.today.no-goal", defaultValue: "You've had %@ kcal today in %@.", bundle: .module), eaten, meals) }
        var text = String(format: String(localized: "spoken.today.goal", defaultValue: "You've had %@ of %@ kcal today in %@.", bundle: .module), eaten, MealFormatting.kcal(goal), meals)
        if kilocalories > goal {
            text += String(format: String(localized: "spoken.today.over", defaultValue: " That's %@ kcal over your goal.", bundle: .module), MealFormatting.kcal(kilocalories - goal))
        }
        return text
    }

    public static func loggedAgain(_ meal: MealEntry) -> String {
        String(format: String(localized: "spoken.logged-again", defaultValue: "Logged %@ again: %@ kcal.", bundle: .module), meal.food.name, MealFormatting.kcal(meal.result.kilocalories))
    }

    public static func confirmLogAgain(_ meal: MealEntry) -> String {
        String(format: String(localized: "spoken.confirm-again", defaultValue: "Log %@ again (%@, %@ kcal)?", bundle: .module), meal.food.name, MealFormatting.amount(meal.amount, food: meal.food), MealFormatting.kcal(meal.result.kilocalories))
    }

    public static let nothingToLog = String(localized: "spoken.nothing-to-log", defaultValue: "There is no earlier meal to log again.", bundle: .module)
}
