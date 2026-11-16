import Foundation
import CVDomain

/// Sentences Siri and Shortcuts say or show (ADR-019). Plain facts from saved results; no advice.
public enum SpokenSummary {
    public static func today(kilocalories: Decimal, mealCount: Int, goal: Decimal?) -> String {
        guard mealCount > 0 else { return "You haven't logged anything today." }
        let meals = mealCount == 1 ? "1 meal" : "\(mealCount) meals"
        let eaten = MealFormatting.kcal(kilocalories)
        guard let goal else { return "You've had \(eaten) kcal today in \(meals)." }
        var text = "You've had \(eaten) of \(MealFormatting.kcal(goal)) kcal today in \(meals)."
        if kilocalories > goal {
            text += " That's \(MealFormatting.kcal(kilocalories - goal)) kcal over your goal."
        }
        return text
    }

    public static func loggedAgain(_ meal: MealEntry) -> String {
        "Logged \(meal.food.name) again: \(MealFormatting.kcal(meal.result.kilocalories)) kcal."
    }

    public static func confirmLogAgain(_ meal: MealEntry) -> String {
        "Log \(meal.food.name) again (\(MealFormatting.amount(meal.amount, food: meal.food)), "
            + "\(MealFormatting.kcal(meal.result.kilocalories)) kcal)?"
    }

    public static let nothingToLog = "There is no earlier meal to log again."
}
