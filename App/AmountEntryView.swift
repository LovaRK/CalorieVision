import SwiftUI
import CVDomain
import CVLogFeature
import CVNutrition

struct AmountEntryView: View {
    /// The food as it came in; `food` adds the user's own measures after one is added or removed.
    let baseFood: FoodRecord
    let initialAmount: NutritionAmount?
    let onContinue: (NutritionAmount) -> Void

    @Environment(MealStore.self) private var store

    private enum Mode: Hashable {
        case grams
        case servings
    }

    @State private var mode: Mode = .grams
    @State private var gramsText: String = ""
    /// Serving count in halves (3 = 1½), so half a roti or dosa can be logged.
    @State private var halfCount: Int = 2
    @State private var selectedServingID: ServingID?
    @State private var lastAmount: NutritionAmount?
    @State private var refreshedFood: FoodRecord?
    @State private var myMeasures: [CustomMeasure] = []
    @State private var addingMeasure = false
    @State private var measureError: String?
    @State private var didSetUp = false
    @FocusState private var isGramsFocused: Bool

    init(food: FoodRecord, initialAmount: NutritionAmount? = nil, onContinue: @escaping (NutritionAmount) -> Void) {
        self.baseFood = food
        self.initialAmount = initialAmount
        self.onContinue = onContinue
    }

    private var food: FoodRecord { refreshedFood ?? baseFood }

    private var count: Decimal { Decimal(halfCount) / 2 }

    private var amount: NutritionAmount? {
        switch mode {
        case .grams:
            guard let grams = parseGrams(gramsText) else { return nil }
            return .grams(grams)
        case .servings:
            guard let id = selectedServingID, halfCount > 0 else { return nil }
            return .servings(count: count, servingID: id)
        }
    }

    private var hasHouseholdMeasures: Bool {
        food.servings.contains { $0.id.rawValue.hasPrefix("hm:") }
    }

    var body: some View {
        Form {
            if !food.servings.isEmpty {
                Picker("Amount", selection: $mode) {
                    Text("Servings").tag(Mode.servings)
                    Text("Grams").tag(Mode.grams)
                }
                .pickerStyle(.segmented)
            }

            switch mode {
            case .grams:
                TextField("Grams", text: $gramsText)
                    .decimalKeyboard()
                    .focused($isGramsFocused)
            case .servings:
                Section {
                    Picker("Serving", selection: $selectedServingID) {
                        ForEach(food.servings, id: \.id) { serving in
                            Text("\(serving.name) · \(store.displayUnits.foodWeight(serving.grams))")
                                .tag(serving.id as ServingID?)
                        }
                    }
                    Stepper("Count: \(MealFormatting.count(count))", value: $halfCount, in: 1...200)
                } footer: {
                    if hasHouseholdMeasures {
                        Text("Katori, ½ cup and tablespoon weights are worked out from USDA's cup weight for this food (1 katori = 150 ml). Use grams if your bowl is a different size.")
                    }
                }
            }

            Section {
                ForEach(myMeasures) { measure in
                    LabeledContent(measure.name, value: store.displayUnits.foodWeight(measure.grams))
                        .swipeActions {
                            Button("Delete", role: .destructive) { remove(measure) }
                        }
                }
                Button("Add my own measure", systemImage: "plus") { addingMeasure = true }
                if let measureError {
                    Text(measureError).foregroundStyle(.red)
                }
            } header: {
                Text("My measures")
            } footer: {
                Text("Save your own katori, bowl or spoon for this food, for example \"my katori = 180 g\". "
                    + "Meals you logged with it keep their numbers if you delete it.")
            }

            Section {
                if let amount, let result = store.preview(food: food, amount: amount) {
                    LabeledContent("This amount") {
                        Text("\(store.displayUnits.foodWeight(result.gramsUsed)) · \(store.displayUnits.energy(result.kilocalories))")
                    }
                    Button("Continue") {
                        onContinue(amount)
                    }
                } else {
                    Text("Enter a valid amount")
                        .foregroundStyle(.secondary)
                }
            } footer: {
                if let lastAmount, amount == lastAmount {
                    Text(initialAmount == nil ? "Same amount as last time." : "Current amount for this meal.")
                }
            }
        }
        .navigationTitle(food.name)
        .inlineNavigationTitle()
        .onAppear(perform: setUp)
        .sheet(isPresented: $addingMeasure) {
            AddMeasureSheet(food: food) { measure in
                reloadMeasures()
                mode = .servings
                selectedServingID = measure.serving.id
            }
        }
        .toolbar {
            #if os(macOS)
            ToolbarItem {
                let isFavorite = store.isFavorite(food.id)
                Button {
                    store.setFavorite(food, !isFavorite)
                } label: {
                    Label(isFavorite ? "Remove from favorites" : "Add to favorites",
                          systemImage: isFavorite ? "star.fill" : "star")
                }
            }
            #else
            ToolbarItem(placement: .topBarTrailing) {
                let isFavorite = store.isFavorite(food.id)
                Button {
                    store.setFavorite(food, !isFavorite)
                } label: {
                    Label(isFavorite ? "Remove from favorites" : "Add to favorites",
                          systemImage: isFavorite ? "star.fill" : "star")
                }
            }
            #endif
            #if os(iOS)
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isGramsFocused = false }
            }
            #endif
        }
    }

    /// Starts from the amount used last time for this food; otherwise from its first
    /// serving (pieces, cups) when it has one, else grams.
    private func setUp() {
        guard !didSetUp else { return }
        didSetUp = true
        reloadMeasures()
        selectedServingID = food.servings.first?.id
        mode = food.servings.isEmpty ? .grams : .servings

        lastAmount = initialAmount ?? store.lastAmount(for: food)
        switch lastAmount {
        case .grams(let grams)?:
            mode = .grams
            gramsText = "\(grams)"
        case .servings(let count, let servingID)?:
            mode = .servings
            selectedServingID = servingID
            halfCount = max(1, NSDecimalNumber(decimal: count * 2).intValue)
        case nil:
            break
        }
    }
}

extension AmountEntryView {
    /// Re-reads the food with the user's measures so the picker and the calculation see them.
    fileprivate func reloadMeasures() {
        refreshedFood = store.refreshedFood(baseFood)
        myMeasures = store.customMeasures(for: baseFood)
    }

    fileprivate func remove(_ measure: CustomMeasure) {
        do {
            try store.deleteCustomMeasure(measure)
            measureError = nil
            if selectedServingID == measure.serving.id { selectedServingID = nil }
            reloadMeasures()
            if selectedServingID == nil { selectedServingID = food.servings.first?.id }
            if food.servings.isEmpty { mode = .grams }
        } catch {
            measureError = error.localizedDescription
        }
    }
}

/// Name + weight for a new measure; every rule is in `CustomMeasureRules` (ADR-023).
private struct AddMeasureSheet: View {
    @Environment(MealStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let food: FoodRecord
    let saved: (CustomMeasure) -> Void

    @State private var name = ""
    @State private var gramsText = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, e.g. my katori", text: $name)
                    TextField("Weight in grams", text: $gramsText).decimalKeyboard()
                } footer: {
                    Text("Weigh the food once on a kitchen scale and enter what one of your measure holds (1 to 5,000 g).")
                }
                if let error {
                    Text(error).foregroundStyle(.red)
                }
            }
            .navigationTitle("My measure")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
        }
    }

    private func save() {
        guard let grams = parseGrams(gramsText) else {
            error = "Enter the weight as a number of grams."
            return
        }
        do {
            let measure = try store.addCustomMeasure(name: name, grams: grams, to: food)
            saved(measure)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
