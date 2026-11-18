import SwiftUI
import CVDomain
import CVLogFeature

struct TodayView: View {
    @Environment(MealStore.self) private var store
    @Environment(HealthKitSync.self) private var health
    @State private var editingGoals = false
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            let summary = store.todaySummary()
            List {
                Section("Today's total") {
                    total("Calories", summary.kilocalories, store.dailyGoal.kilocalories, isEnergy: true)
                    total("Protein", summary.proteinGrams, store.dailyGoal.proteinGrams)
                    total("Carbs", summary.carbohydratesGrams, store.dailyGoal.carbohydratesGrams)
                    total("Fat", summary.fatGrams, store.dailyGoal.fatGrams)
                    LabeledContent("Fiber", value: MealFormatting.grams(summary.fiberGrams))
                }
                WeeklyTrendSection(trend: store.weeklyTrend(), calorieGoal: store.dailyGoal.kilocalories, units: store.displayUnits)
                healthSection
                Section {
                    Text("Totals update as you log, edit, or delete meals.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Today")
            .toolbar {
                #if os(macOS)
                ToolbarItem {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
                ToolbarItem {
                    Button("Goals", systemImage: "target") { editingGoals = true }
                }
                #else
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Goals", systemImage: "target") { editingGoals = true }
                }
                #endif
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $editingGoals) { DailyGoalEditor(goal: store.dailyGoal) }
        }
    }

    @ViewBuilder
    private var healthSection: some View {
        switch health.state {
        case .unavailable:
            EmptyView()
        case .off, .on:
            Section {
                Toggle("Save meals to Apple Health", isOn: Binding(
                    get: { health.state == .on },
                    set: { wantsOn in
                        if wantsOn { Task { await health.enable(store: store) } } else { health.disable() }
                    }
                ))
            } footer: {
                Text("Copies meals you log from now on (calories, protein, carbs, fat, fiber). "
                    + "Edits and deletes are copied too. Nothing is read from Health.")
            }
        case .denied:
            Section {
                Text("Apple Health access is off. Allow CalorieVision to write Dietary data in Settings › Health › Data Access.")
                    .foregroundStyle(.secondary)
            }
        case .failed(let message):
            Section {
                Text("Apple Health sync stopped: \(message)").foregroundStyle(.red)
                Button("Try again") { Task { await health.enable(store: store) } }
            }
        }
    }

    /// One total with, when a goal is set, a progress bar and how much is left (or over).
    /// Energy follows the unit preference; macro grams are always grams (ADR-022).
    @ViewBuilder
    private func total(_ title: String, _ value: Decimal, _ goal: Decimal?, isEnergy: Bool = false) -> some View {
        let units = store.displayUnits
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent(title) {
                if isEnergy {
                    if let goal {
                        Text("\(units.energyNumber(value)) / \(units.energy(goal))")
                    } else {
                        Text(units.energy(value))
                    }
                } else if let goal {
                    // Same precision as the "left" line: grams to one decimal.
                    Text("\(value.formatted(.number.precision(.fractionLength(1)))) / \(MealFormatting.kcal(goal)) g")
                } else {
                    Text(MealFormatting.grams(value))
                }
            }
            if let progress = GoalProgress(value: value, goal: goal) {
                ProgressView(value: progress.fraction)
                    .tint(progress.isOver ? .orange : .accentColor)
                    .accessibilityHidden(true) // the sentence below carries the same information
                Text(remainingText(progress, isEnergy: isEnergy))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func remainingText(_ progress: GoalProgress, isEnergy: Bool) -> String {
        let amount = isEnergy
            ? store.displayUnits.energy(abs(progress.remaining))
            : MealFormatting.grams(abs(progress.remaining))
        return progress.isOver ? "\(amount) over your goal" : "\(amount) left"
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
                    goalField("Calories (kcal)", text: $kcal)
                    goalField("Protein (g)", text: $protein)
                    goalField("Carbs (g)", text: $carbs)
                    goalField("Fat (g)", text: $fat)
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

    private func goalField(_ title: String, text: Binding<String>) -> some View {
        #if os(macOS)
        TextField(title, text: text)
        #else
        TextField(title, text: text).decimalKeyboard()
        #endif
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
