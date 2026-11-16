import CVDomain

/// Non-persistent in-memory meal repository (resets on process exit).
public final class InMemoryMealRepository: MealRepository {
    private var storage: [MealEntry] = []

    public init() {}

    public func allMeals() throws -> [MealEntry] {
        storage.enumerated()
            .sorted { a, b in
                a.element.createdAt != b.element.createdAt
                    ? a.element.createdAt > b.element.createdAt
                    : a.offset > b.offset
            }
            .map(\.element)
    }

    public func add(_ meal: MealEntry) throws {
        storage.append(meal)
    }
}