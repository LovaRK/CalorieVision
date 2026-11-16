import Foundation

/// The user confirmed `foodID` for a photo the recognizer labelled `label`
/// (e.g. "soup" → Dal). Used to re-rank future suggestions; never to calculate.
public struct LabelChoice: Sendable, Equatable {
    public let label: String
    public let foodID: FoodID
    public let chosenAt: Date

    public init(label: String, foodID: FoodID, chosenAt: Date) {
        self.label = label
        self.foodID = foodID
        self.chosenAt = chosenAt
    }
}

/// A named group of foods and amounts logged together ("Usual breakfast").
/// Logging a template uses each food's *current* record, like relog.
public struct MealTemplate: Sendable, Codable, Equatable, Identifiable {
    public struct Item: Sendable, Codable, Equatable {
        public let foodID: FoodID
        /// For display if the food is no longer in the catalog.
        public let foodName: String
        public let amount: NutritionAmount

        public init(foodID: FoodID, foodName: String, amount: NutritionAmount) {
            self.foodID = foodID
            self.foodName = foodName
            self.amount = amount
        }
    }

    public let id: UUID
    public let name: String
    public let items: [Item]
    public let createdAt: Date

    public init(id: UUID = UUID(), name: String, items: [Item], createdAt: Date) {
        self.id = id
        self.name = name
        self.items = items
        self.createdAt = createdAt
    }
}

/// The user's personal memory on this device: photo corrections, favorite foods
/// and meal templates. Everything here can be cleared by the user.
public protocol PersonalMemoryRepository: Sendable {
    func recordChoice(_ choice: LabelChoice) throws
    /// Past choices for any of `labels`, newest first.
    func choices(forLabels labels: Set<String>) throws -> [LabelChoice]
    func forgetChoices() throws

    /// Favorite foods, most recently added first.
    func favoriteFoodIDs() throws -> [FoodID]
    func setFavorite(_ foodID: FoodID, _ isFavorite: Bool, at date: Date) throws

    /// Templates, newest first.
    func templates() throws -> [MealTemplate]
    func saveTemplate(_ template: MealTemplate) throws
    func deleteTemplate(id: UUID) throws
}
