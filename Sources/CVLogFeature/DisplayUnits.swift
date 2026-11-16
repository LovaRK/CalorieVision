import Foundation
import CVDomain

public enum EnergyUnit: String, Sendable, Codable, CaseIterable, Equatable {
    case kilocalories, kilojoules

    public var label: String { self == .kilocalories ? "kcal" : "kJ" }
}

public enum WeightUnit: String, Sendable, Codable, CaseIterable, Equatable {
    case grams, ounces

    public var label: String { self == .grams ? "g" : "oz" }
}

/// How amounts are *shown* (ADR-022). Storage and every calculation stay in kcal and grams;
/// these only convert for display. Macro grams are never shown in ounces.
public struct DisplayUnits: Sendable, Codable, Equatable {
    public var energy: EnergyUnit
    public var weight: WeightUnit

    public static let standard = DisplayUnits(energy: .kilocalories, weight: .grams)

    public init(energy: EnergyUnit, weight: WeightUnit) {
        self.energy = energy
        self.weight = weight
    }

    /// 1 kcal = 4.184 kJ (thermochemical calorie, the factor label parsing already uses, ADR-010).
    static let kilojoulesPerKilocalorie = Decimal(string: "4.184")!
    /// 1 oz = 28.349523125 g exactly (international avoirdupois ounce).
    static let gramsPerOunce = Decimal(string: "28.349523125")!

    /// The amount in the chosen energy unit, unrounded (for drawing charts; text uses `energy`).
    public func energyAmount(_ kilocalories: Decimal) -> Decimal {
        energy == .kilojoules ? kilocalories * Self.kilojoulesPerKilocalorie : kilocalories
    }

    /// Whole kcal or whole kJ (half-up), no unit.
    public func energyNumber(_ kilocalories: Decimal) -> String {
        switch energy {
        case .kilocalories:
            return MealFormatting.kcal(kilocalories)
        case .kilojoules:
            return MealFormatting.kcal(Self.rounded(kilocalories * Self.kilojoulesPerKilocalorie, scale: 0))
        }
    }

    /// "456 kcal" or "1,908 kJ".
    public func energy(_ kilocalories: Decimal) -> String {
        energyNumber(kilocalories) + " " + energy.label
    }

    /// A food weight: "27.0 g" or "0.95 oz". Used for amounts of food, not for macros.
    public func foodWeight(_ grams: Decimal) -> String {
        switch weight {
        case .grams:
            return MealFormatting.grams(grams)
        case .ounces:
            let ounces = Self.rounded(grams / Self.gramsPerOunce, scale: 2)
            return ounces.formatted(.number.precision(.fractionLength(2))) + " oz"
        }
    }

    private static func rounded(_ value: Decimal, scale: Int) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, scale, .plain)
        return output
    }
}
