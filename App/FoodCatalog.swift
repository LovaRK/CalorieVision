import Foundation
import CVDomain

/// Hard-coded TEST VALUE food catalog for Capability 2.
/// All nutrition numbers are TEST VALUES, not real nutrition data.
enum FoodCatalog {
    static let foods: [FoodRecord] = [
        FoodRecord(
            id: FoodID("test-roti"),
            name: "Roti (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "300")!,
            proteinPer100g: Decimal(string: "9")!,
            carbohydratesPer100g: Decimal(string: "46.5")!,
            fatPer100g: Decimal(string: "1.6")!,
            fiberPer100g: Decimal(string: "4.8")!,
            servings: [Serving(id: "roti", name: "One Roti (TEST VALUE)", grams: Decimal(string: "50")!)],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        ),
        FoodRecord(
            id: FoodID("test-cooked-rice"),
            name: "Cooked Rice (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "130")!,
            proteinPer100g: Decimal(string: "2.7")!,
            carbohydratesPer100g: Decimal(string: "28")!,
            fatPer100g: Decimal(string: "0.3")!,
            fiberPer100g: Decimal(string: "0.4")!,
            servings: [Serving(id: "cup", name: "One Cup (TEST VALUE)", grams: Decimal(string: "150")!)],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        ),
        FoodRecord(
            id: FoodID("test-chana-masala"),
            name: "Chana Masala (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "210")!,
            proteinPer100g: Decimal(string: "8.4")!,
            carbohydratesPer100g: Decimal(string: "18")!,
            fatPer100g: Decimal(string: "11")!,
            fiberPer100g: Decimal(string: "6.5")!,
            servings: [],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        ),
        FoodRecord(
            id: FoodID("test-peanut-butter"),
            name: "Peanut Butter (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "588")!,
            proteinPer100g: Decimal(string: "25")!,
            carbohydratesPer100g: Decimal(string: "20")!,
            fatPer100g: Decimal(string: "50")!,
            fiberPer100g: Decimal(string: "6")!,
            servings: [Serving(id: "tbsp", name: "Tablespoon (TEST VALUE)", grams: Decimal(string: "16")!)],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        ),
        FoodRecord(
            id: FoodID("test-chicken"),
            name: "Raw Chicken Breast (TEST VALUE)",
            kilocaloriesPer100g: Decimal(string: "165")!,
            proteinPer100g: Decimal(string: "31")!,
            carbohydratesPer100g: Decimal(string: "0")!,
            fatPer100g: Decimal(string: "3.6")!,
            fiberPer100g: Decimal(string: "0")!,
            servings: [],
            sourceProvenance: "TEST VALUE",
            databaseVersion: "test-1.0.0"
        )
    ]
}
