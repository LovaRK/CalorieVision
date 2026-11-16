import CVDomain

/// Non-persistent in-memory meal repository (resets on process exit).
public final class InMemoryMealRepository: MealRepository {
    private var storage: [MealEntry] = []

    public init() {}

    public func allMeals() -> [MealEntry] {
        storage
    }

    public func add(_ meal: MealEntry) {
        storage.append(meal)
    }
}
