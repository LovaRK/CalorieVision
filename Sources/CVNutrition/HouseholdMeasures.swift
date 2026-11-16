import Foundation
import CVDomain

/// Indian household measures (katori, ½ cup, tablespoon) derived from a food's own
/// USDA "1 cup" weight (ADR-013). Nothing is estimated: the weight of a katori of dal
/// is USDA's weight of a cup of that dal × (150 ml ÷ 1 US cup). The only convention
/// is the katori size, which the name shows.
public enum HouseholdMeasures {
    /// One US customary cup, as used by USDA FNDDS portion weights.
    public static let cupMilliliters = Decimal(string: "236.5882365")!

    /// IDs are stable and versioned by their volume: if a measure's volume ever
    /// changes it gets a new ID, so saved meals keep their meaning.
    public static let katoriID = ServingID("hm:katori-150ml")
    public static let halfCupID = ServingID("hm:half-cup")
    public static let tablespoonID = ServingID("hm:tbsp-15ml")

    static let measures: [(id: ServingID, name: String, milliliters: Decimal, alreadyPresent: [String])] = [
        (katoriID, "1 katori (150 ml)", 150, ["katori"]),
        (halfCupID, "½ cup", cupMilliliters / 2, ["1/2 cup", "½ cup"]),
        (tablespoonID, "1 tablespoon (15 ml)", 15, ["tbsp", "tablespoon"]),
    ]

    /// The food with household measures appended, when it has a "1 cup" serving.
    /// Returns the food unchanged when it has no cup weight, already has the
    /// measures, or a measure would weigh under 1 g.
    public static func augment(_ food: FoodRecord) -> FoodRecord {
        guard !food.servings.contains(where: { $0.id.rawValue.hasPrefix("hm:") }),
              let cup = food.servings.first(where: { isOneCup($0.name) }),
              cup.grams > 0 else { return food }

        let existingNames = food.servings.map { $0.name.lowercased() }
        var added: [Serving] = []
        for measure in measures {
            if existingNames.contains(where: { name in measure.alreadyPresent.contains { name.contains($0) } }) {
                continue
            }
            let exact = cup.grams * measure.milliliters / cupMilliliters
            // Under 1 g, whole-gram rounding would distort the weight badly (0.6 g → 1 g).
            guard exact >= 1 else { continue }
            let grams = round(exact)
            added.append(Serving(id: measure.id, name: measure.name, grams: grams))
        }
        guard !added.isEmpty else { return food }
        return FoodRecord(
            id: food.id, name: food.name,
            kilocaloriesPer100g: food.kilocaloriesPer100g, proteinPer100g: food.proteinPer100g,
            carbohydratesPer100g: food.carbohydratesPer100g, fatPer100g: food.fatPer100g,
            fiberPer100g: food.fiberPer100g,
            servings: food.servings + added,
            sourceProvenance: food.sourceProvenance, databaseVersion: food.databaseVersion
        )
    }

    /// True for a serving that is one whole cup ("1 cup", "1 cup, cooked",
    /// "1 cup (8 fl oz)"), not "1 cupcake" or "1/2 cup".
    static func isOneCup(_ name: String) -> Bool {
        let lower = name.lowercased()
        guard lower.hasPrefix("1 cup") else { return false }
        let rest = lower.dropFirst("1 cup".count)
        return rest.isEmpty || rest.first == "," || rest.first == " "
    }

    /// Whole grams, half-up: household measures are approximate by nature.
    private static func round(_ value: Decimal) -> Decimal {
        var result = Decimal()
        var input = value
        NSDecimalRound(&result, &input, 0, .plain)
        return result
    }
}
