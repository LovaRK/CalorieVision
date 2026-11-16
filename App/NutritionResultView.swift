import SwiftUI
import CVDomain
import CVLogFeature

struct NutritionResultView: View {
    @Environment(MealStore.self) private var store

    let food: FoodRecord
    let amount: NutritionAmount
    let onSaved: () -> Void

    @State private var saveError: String?
    /// "When did you eat this?" Defaults to now; the picker only allows the past (up to a year back).
    @State private var eatenAt = Date.now

    private var result: NutritionResult? {
        store.preview(food: food, amount: amount)
    }

    /// `nil` (= now) unless the user moved the time back by more than a minute.
    private var loggedTime: Date? {
        eatenAt < Date.now.addingTimeInterval(-60) ? eatenAt : nil
    }

    var body: some View {
        Form {
            if let result {
                LabeledContent(store.displayUnits.energy == .kilojoules ? "Kilojoules" : "Kilocalories", value: store.displayUnits.energyNumber(result.kilocalories))
                LabeledContent("Protein", value: MealFormatting.grams(result.proteinGrams))
                LabeledContent("Carbs", value: MealFormatting.grams(result.carbohydratesGrams))
                LabeledContent("Fat", value: MealFormatting.grams(result.fatGrams))
                LabeledContent("Fiber", value: MealFormatting.grams(result.fiberGrams))
                LabeledContent("Weight", value: store.displayUnits.foodWeight(result.gramsUsed))
            } else {
                Text("Unable to calculate nutrition for this amount.")
            }

            Section {
                DatePicker("When", selection: $eatenAt, in: ...Date.now.addingTimeInterval(60))
            } footer: {
                Text("Change this to log a meal you ate earlier. It counts toward that day.")
            }

            if let saveError {
                Text(saveError)
                    .foregroundStyle(.red)
            }

            Button("Save Meal") {
                do {
                    try store.log(food: food, amount: amount, at: loggedTime)
                    onSaved()
                } catch {
                    saveError = error.localizedDescription
                }
            }
            .disabled(result == nil)
        }
        .navigationTitle("Nutrition")
    }
}
