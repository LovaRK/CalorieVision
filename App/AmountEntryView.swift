import SwiftUI
import CVDomain
import CVLogFeature

struct AmountEntryView: View {
    let food: FoodRecord
    let onContinue: (NutritionAmount) -> Void

    @Environment(MealStore.self) private var store

    private enum Mode: Hashable {
        case grams
        case servings
    }

    @State private var mode: Mode = .grams
    @State private var gramsText: String = ""
    @State private var servingCount: Int = 1
    @State private var selectedServingID: ServingID?
    @FocusState private var isGramsFocused: Bool

    private var amount: NutritionAmount? {
        switch mode {
        case .grams:
            guard let grams = parseGrams(gramsText) else { return nil }
            return .grams(grams)
        case .servings:
            guard let id = selectedServingID, servingCount > 0 else { return nil }
            return .servings(count: Decimal(servingCount), servingID: id)
        }
    }

    var body: some View {
        Form {
            if !food.servings.isEmpty {
                Picker("Amount", selection: $mode) {
                    Text("Grams").tag(Mode.grams)
                    Text("Servings").tag(Mode.servings)
                }
                .pickerStyle(.segmented)
            }

            switch mode {
            case .grams:
                TextField("Grams", text: $gramsText)
                    .keyboardType(.decimalPad)
                    .focused($isGramsFocused)
            case .servings:
                Picker("Serving", selection: $selectedServingID) {
                    ForEach(food.servings, id: \.id) { serving in
                        Text(serving.name).tag(serving.id as ServingID?)
                    }
                }
                Stepper("Count: \(servingCount)", value: $servingCount, in: 1...99)
            }

            Section {
                if let amount {
                    Button("Continue") {
                        onContinue(amount)
                    }
                } else {
                    Text("Enter a valid amount")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(food.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if selectedServingID == nil, let first = food.servings.first {
                selectedServingID = first.id
            }
        }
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
}
