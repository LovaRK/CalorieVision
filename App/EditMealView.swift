import SwiftUI
import CVDomain
import CVLogFeature

/// Edit or delete a logged meal. Saving recalculates nutrition from the chosen food
/// and amount; the meal keeps its identity and original time (ADR-014).
struct EditMealView: View {
    @Environment(MealStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let meal: MealEntry

    @State private var food: FoodRecord
    @State private var amount: NutritionAmount
    @State private var eatenAt: Date
    @State private var pickFood = false
    @State private var pickAmount = false
    @State private var confirmDelete = false
    @State private var error: String?

    init(meal: MealEntry) {
        self.meal = meal
        _food = State(initialValue: meal.food)
        _amount = State(initialValue: meal.amount)
        _eatenAt = State(initialValue: meal.createdAt)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Meal") {
                    Button {
                        pickFood = true
                    } label: {
                        LabeledContent("Food", value: food.name)
                    }
                    Button {
                        pickAmount = true
                    } label: {
                        LabeledContent("Amount", value: MealFormatting.amount(amount, food: food, units: store.displayUnits))
                    }
                    DatePicker("When", selection: $eatenAt, in: ...Date.now.addingTimeInterval(60))
                    if let result = store.preview(food: food, amount: amount) {
                        LabeledContent("Calories", value: store.displayUnits.energy(result.kilocalories))
                    }
                }
                if let error {
                    Text(error)
                        .foregroundStyle(.red)
                }
                Section {
                    Button("Delete meal", role: .destructive) {
                        confirmDelete = true
                    }
                }
            }
            .navigationTitle("Edit Meal")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .sheet(isPresented: $pickFood) {
                FoodPicker { selected in
                    food = selected
                    // A serving of the old food may not exist on the new one; keep the grams.
                    if case .servings = amount {
                        amount = .grams(meal.result.gramsUsed)
                    }
                    pickFood = false
                }
            }
            .sheet(isPresented: $pickAmount) {
                NavigationStack {
                    AmountEntryView(food: food, initialAmount: amount) { newAmount in
                        amount = newAmount
                        pickAmount = false
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { pickAmount = false }
                        }
                    }
                }
            }
            .confirmationDialog("Delete this meal?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete meal", role: .destructive) { delete() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func save() {
        do {
            try store.edit(meal, food: food, amount: amount, at: eatenAt)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func delete() {
        do {
            try store.delete(meal)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct FoodPicker: View {
    @Environment(MealStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let choose: (FoodRecord) -> Void

    @State private var query = ""
    @State private var foods: [FoodRecord] = []

    var body: some View {
        NavigationStack {
            List(foods, id: \.id) { food in
                Button(food.name) {
                    choose(food)
                    dismiss()
                }
            }
            .navigationTitle("Choose Food")
            .searchable(text: $query)
            .task(id: query) {
                foods = store.searchFoods(query)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
