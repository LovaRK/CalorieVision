import SwiftUI
import CVDomain
import CVLogFeature

struct NutritionResultView: View {
    @Environment(MealStore.self) private var store

    let food: FoodRecord
    let amount: NutritionAmount
    let onSaved: () -> Void

    @State private var saveError: String?

    private var result: NutritionResult? {
        store.preview(food: food, amount: amount)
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

            if let saveError {
                Text(saveError)
                    .foregroundStyle(.red)
            }

            Button("Save Meal") {
                do {
                    try store.log(food: food, amount: amount)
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
