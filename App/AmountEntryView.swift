import SwiftUI
import CVDomain
import CVLogFeature
import CVNutrition

struct AmountEntryView: View {
    let food: FoodRecord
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
    @State private var didSetUp = false
    @FocusState private var isGramsFocused: Bool

    init(food: FoodRecord, initialAmount: NutritionAmount? = nil, onContinue: @escaping (NutritionAmount) -> Void) {
        self.food = food
        self.initialAmount = initialAmount
        self.onContinue = onContinue
    }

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
                    .keyboardType(.decimalPad)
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
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: setUp)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let isFavorite = store.isFavorite(food.id)
                Button {
                    store.setFavorite(food, !isFavorite)
                } label: {
                    Label(isFavorite ? "Remove from favorites" : "Add to favorites",
                          systemImage: isFavorite ? "star.fill" : "star")
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isGramsFocused = false }
            }
        }
    }

    /// Starts from the amount used last time for this food; otherwise from its first
    /// serving (pieces, cups) when it has one, else grams.
    private func setUp() {
        guard !didSetUp else { return }
        didSetUp = true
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
