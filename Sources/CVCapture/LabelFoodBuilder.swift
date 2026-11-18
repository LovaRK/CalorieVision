import Foundation
import CVDomain

/// Values the user confirmed on the label review screen, in the label's own basis.
public struct ConfirmedLabelValues: Sendable, Equatable {
    public var basis: ParsedNutritionLabel.Basis
    /// Required when `basis` is `.perServing`; optional (adds a serving) for `.per100g`.
    public var servingSizeGrams: Decimal?
    public var kilocalories: Decimal
    public var protein: Decimal
    public var carbohydrates: Decimal
    public var fat: Decimal
    public var fiber: Decimal

    public init(
        basis: ParsedNutritionLabel.Basis, servingSizeGrams: Decimal?, kilocalories: Decimal,
        protein: Decimal, carbohydrates: Decimal, fat: Decimal, fiber: Decimal
    ) {
        self.basis = basis
        self.servingSizeGrams = servingSizeGrams
        self.kilocalories = kilocalories
        self.protein = protein
        self.carbohydrates = carbohydrates
        self.fat = fat
        self.fiber = fiber
    }
}

public enum LabelFoodError: Error, Equatable, LocalizedError {
    case emptyName
    case missingServingSize
    case negativeValue
    case servingTooLarge

    public var errorDescription: String? {
        switch self {
        case .emptyName: return String(localized: "label-error.empty-name", defaultValue: "Enter a name for this food.", bundle: .module)
        case .missingServingSize: return String(localized: "label-error.missing-serving-size", defaultValue: "Enter the serving size in grams printed on the label.", bundle: .module)
        case .negativeValue: return String(localized: "label-error.negative-value", defaultValue: "Values can't be negative.", bundle: .module)
        case .servingTooLarge: return String(localized: "label-error.serving-too-large", defaultValue: "The serving size looks too large (over 5000 g).", bundle: .module)
        }
    }
}

/// Turns confirmed label values into a user `FoodRecord` (per 100 g, like every
/// other food) so the deterministic `NutritionCalculator` handles it unchanged.
public enum LabelFoodBuilder {
    /// Per-serving values are scaled to 100 g and rounded half-up to 2 decimals.
    public static func makeFood(
        name rawName: String,
        values: ConfirmedLabelValues,
        barcode: GTIN?,
        id: UUID = UUID(),
        createdAt: Date
    ) throws -> FoodRecord {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LabelFoodError.emptyName }
        let all = [values.kilocalories, values.protein, values.carbohydrates, values.fat, values.fiber]
        guard all.allSatisfy({ $0 >= 0 }) else { throw LabelFoodError.negativeValue }
        if let grams = values.servingSizeGrams {
            guard grams > 0 else { throw LabelFoodError.missingServingSize }
            guard grams <= 5000 else { throw LabelFoodError.servingTooLarge }
        }

        let factor: Decimal
        switch values.basis {
        case .per100g:
            factor = 1
        case .perServing:
            guard let grams = values.servingSizeGrams else { throw LabelFoodError.missingServingSize }
            factor = 100 / grams
        }
        func per100(_ value: Decimal) -> Decimal { (value * factor).rounded(scale: 2) }

        let servings = values.servingSizeGrams.map {
            [Serving(id: "label-serving", name: "1 serving (from label, \($0) g)", grams: $0)]
        } ?? []
        var provenance = "user-label:\(createdAt.millisecondsSince1970)"
        if let barcode { provenance += ":gtin:\(barcode.gtin14)" }

        return FoodRecord(
            id: FoodID(FoodID.userPrefix + id.uuidString),
            name: name,
            kilocaloriesPer100g: per100(values.kilocalories),
            proteinPer100g: per100(values.protein),
            carbohydratesPer100g: per100(values.carbohydrates),
            fatPer100g: per100(values.fat),
            fiberPer100g: per100(values.fiber),
            servings: servings,
            sourceProvenance: provenance,
            databaseVersion: "user"
        )
    }
}
