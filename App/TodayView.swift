import SwiftUI
import CVDomain
import CVLogFeature

struct TodayView: View {
    @Environment(MealStore.self) private var store
    @State private var editingGoals = false

    var body: some View {
        NavigationStack {
            let summary = store.todaySummary()
            List {
                Section("Today's total") {
                    total("Calories", summary.kilocalories, store.dailyGoal.kilocalories, unit: "kcal")
                    total("Protein", summary.proteinGrams, store.dailyGoal.proteinGrams)
                    total("Carbs", summary.carbohydratesGrams, store.dailyGoal.carbohydratesGrams)
                    total("Fat", summary.fatGrams, store.dailyGoal.fatGrams)
                    LabeledContent("Fiber", value: MealFormatting.grams(summary.fiberGrams))
                }
                WeeklyTrendSection(trend: store.weeklyTrend(), calorieGoal: store.dailyGoal.kilocalories)
                Section {
                    Text("Totals update as you log, edit, or delete meals.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Today")
            .toolbar { Button("Goals", systemImage: "target") { editingGoals = true } }
            .sheet(isPresented: $editingGoals) { DailyGoalEditor(goal: store.dailyGoal) }
        }
    }

    @ViewBuilder
    private func total(_ title: String, _ value: Decimal, _ goal: Decimal?, unit: String = "g") -> some View {
        LabeledContent(title) {
            if let goal {
                Text("\(MealFormatting.kcal(value)) / \(MealFormatting.kcal(goal)) \(unit)")
            } else {
                Text(unit == "kcal" ? "\(MealFormatting.kcal(value)) kcal" : MealFormatting.grams(value))
            }
        }
    }
}

private struct DailyGoalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(MealStore.self) private var store
    let goal: DailyGoal
    @State private var kcal = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Daily goals") {
                    TextField("Calories (kcal)", text: $kcal).keyboardType(.decimalPad)
                    TextField("Protein (g)", text: $protein).keyboardType(.decimalPad)
                    TextField("Carbs (g)", text: $carbs).keyboardType(.decimalPad)
                    TextField("Fat (g)", text: $fat).keyboardType(.decimalPad)
                }
                if let error {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Daily Goals")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
            .onAppear {
                kcal = goal.kilocalories.map { "\($0)" } ?? ""
                protein = goal.proteinGrams.map { "\($0)" } ?? ""
                carbs = goal.carbohydratesGrams.map { "\($0)" } ?? ""
                fat = goal.fatGrams.map { "\($0)" } ?? ""
            }
        }
    }

    private func value(_ text: String) -> Decimal? {
        text.isEmpty ? nil : parseGrams(text).flatMap { $0 > 0 ? $0 : nil }
    }

    private func save() {
        let fields = [kcal, protein, carbs, fat]
        guard fields.allSatisfy({ $0.isEmpty || value($0) != nil }) else {
            error = "Goals must be positive numbers."
            return
        }
        let goal = DailyGoal(
            kilocalories: value(kcal),
            proteinGrams: value(protein),
            carbohydratesGrams: value(carbs),
            fatGrams: value(fat)
        )
        do {
            try store.saveDailyGoal(goal)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
