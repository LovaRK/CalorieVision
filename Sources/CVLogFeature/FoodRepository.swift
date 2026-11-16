import CVDomain

/// Lookup for the current canonical food by id (used when relogging so the
/// live data is used instead of the saved snapshot).
public protocol FoodRepository: Sendable {
    func food(id: FoodID) -> FoodRecord?
}

/// Non-persistent in-memory food lookup.
public struct InMemoryFoodRepository: FoodRepository {
    private let foods: [FoodRecord]

    public init(foods: [FoodRecord]) {
        self.foods = foods
    }

    public func food(id: FoodID) -> FoodRecord? {
        foods.first { $0.id == id }
    }
}
