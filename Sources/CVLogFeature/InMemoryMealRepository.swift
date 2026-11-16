import CVDomain
import Foundation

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

    public func replace(_ meal: MealEntry) throws {
        guard let index = storage.firstIndex(where: { $0.id == meal.id }) else {
            throw MealRepositoryError.mealNotFound(meal.id)
        }
        storage[index] = meal
    }

    public func delete(id: UUID) throws {
        guard let index = storage.firstIndex(where: { $0.id == id }) else {
            throw MealRepositoryError.mealNotFound(id)
        }
        storage.remove(at: index)
    }
}
