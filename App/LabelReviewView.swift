import SwiftUI
import CVCapture
import CVDomain
import CVLogFeature

/// Review what was read from a nutrition label. Every value is editable, values
/// the scan couldn't read are empty and marked, and nothing is saved until the
/// user taps Save (PRD: AI proposes, the user confirms).
struct LabelReviewView: View {
    let barcode: GTIN?
    let barcodeChecked: Bool
    let onSaved: (FoodRecord) -> Void

    @Environment(MealStore.self) private var store

    private enum Field: String, CaseIterable, Identifiable {
        case kcal = "Energy (kcal)"
        case protein = "Protein (g)"
        case carbohydrates = "Carbohydrate (g)"
        case fat = "Total fat (g)"
        case fiber = "Fibre (g)"
        var id: String { rawValue }
    }

    @State private var name = ""
    @State private var basis: ParsedNutritionLabel.Basis
    @State private var servingText: String
    @State private var values: [Field: String]
    private let readFields: Set<Field>
    private let kcalFromKilojoules: Bool
    @State private var errorMessage: String?

    init(label: ParsedNutritionLabel?, barcode: GTIN?, barcodeChecked: Bool = true, onSaved: @escaping (FoodRecord) -> Void) {
        self.barcode = barcode
        self.barcodeChecked = barcodeChecked
        self.onSaved = onSaved
        let parsed = label ?? ParsedNutritionLabel(basis: .per100g)
        let read: [Field: Decimal?] = [
            .kcal: parsed.kilocalories, .protein: parsed.protein, .carbohydrates: parsed.carbohydrates,
            .fat: parsed.fat, .fiber: parsed.fiber,
        ]
        _basis = State(initialValue: parsed.basis)
        _servingText = State(initialValue: parsed.servingSizeGrams.map { "\($0)" } ?? "")
        _values = State(initialValue: read.compactMapValues { $0.map { "\($0)" } })
        readFields = Set(read.compactMap { $0.value == nil ? nil : $0.key })
        kcalFromKilojoules = parsed.kilocaloriesFromKilojoules
    }

    var body: some View {
        Form {
            Section {
                TextField("Product name (e.g. Brand Marie biscuits)", text: $name)
                    #if !os(macOS)
                    .textInputAutocapitalization(.words)
                    #endif
                if let barcode {
                    LabeledContent("Barcode", value: barcode.description)
                }
            } footer: {
                if barcode != nil {
                    Text("Next time you scan this barcode, this food opens directly.")
                } else if !barcodeChecked {
                    Text("Barcodes can't be read on this device (for example the Simulator), so this food won't be linked to one.")
                }
            }

            Section {
                Picker("Values are", selection: $basis) {
                    Text("Per 100 g").tag(ParsedNutritionLabel.Basis.per100g)
                    Text("Per serving").tag(ParsedNutritionLabel.Basis.perServing)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("Serving size (g)")
                    Spacer()
                    TextField(basis == .perServing ? "Required" : "Optional", text: $servingText)
                        .decimalKeyboard()
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 140)
                }
            } header: {
                Text("As printed on the label")
            }

            Section {
                ForEach(Field.allCases) { field in
                    HStack {
                        Text(field.rawValue)
                        Spacer()
                        TextField(readFields.contains(field) ? "" : "Not read — enter", text: binding(for: field))
                            .decimalKeyboard()
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 140)
                    }
                    .listRowBackground(readFields.contains(field) ? nil : Color.orange.opacity(0.12))
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Check every number against the label before saving.")
                    if kcalFromKilojoules {
                        Text("Energy was printed in kJ only; kcal was calculated as kJ ÷ 4.184.")
                    }
                }
            }

            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(.red) }
            }

            Section {
                Button("Save and log this food", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Check the label")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { hideKeyboard() }
            }
        }
    }

    private func binding(for field: Field) -> Binding<String> {
        Binding(get: { values[field] ?? "" }, set: { values[field] = $0 })
    }

    private func save() {
        errorMessage = nil
        func number(_ field: Field) -> Decimal? { values[field].flatMap(parseGrams) }
        let missing = Field.allCases.filter { number($0) == nil }
        guard missing.isEmpty, let kcal = number(.kcal), let protein = number(.protein),
              let carbs = number(.carbohydrates), let fat = number(.fat), let fiber = number(.fiber)
        else {
            errorMessage = "Enter a valid number for: " + missing.map(\.rawValue).joined(separator: ", ")
            return
        }
        let serving = servingText.trimmingCharacters(in: .whitespaces).isEmpty ? nil : parseGrams(servingText)
        if !servingText.trimmingCharacters(in: .whitespaces).isEmpty, serving == nil {
            errorMessage = "Enter the serving size as a number of grams."
            return
        }
        do {
            let food = try LabelFoodBuilder.makeFood(
                name: name,
                values: ConfirmedLabelValues(
                    basis: basis, servingSizeGrams: serving, kilocalories: kcal,
                    protein: protein, carbohydrates: carbs, fat: fat, fiber: fiber
                ),
                barcode: barcode,
                createdAt: Date()
            )
            try store.saveUserFood(food, barcode: barcode)
            onSaved(food)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func hideKeyboard() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}
