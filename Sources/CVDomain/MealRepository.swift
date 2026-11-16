import Foundation

/// Storage abstraction for meal history. Swappable: in-memory now, SQLite later.
///
/// Both methods are throwing because persistence can fail (disk full, locked file,
/// database unavailable). Callers must surface the error to the user rather than
/// silently treating a failed save as a successful one.
///
/// - Note: `allMeals()` returns meals newest first; equal timestamps -> most recently inserted first.
public protocol MealRepository: AnyObject {
    func allMeals() throws -> [MealEntry]
    /// Like `allMeals()`, but a meal that cannot be read is reported instead of failing the whole load.
    func loadMeals() throws -> MealLoadResult
    func add(_ meal: MealEntry) throws
    func replace(_ meal: MealEntry) throws
    func delete(id: UUID) throws
}

/// The readable meals (newest first) plus the ids of saved meals that could not be read (ADR-025).
public struct MealLoadResult: Sendable, Equatable {
    public let meals: [MealEntry]
    public let unreadable: [String]

    public init(meals: [MealEntry], unreadable: [String] = []) {
        self.meals = meals
        self.unreadable = unreadable
    }
}

extension MealRepository {
    /// Repositories that cannot have partially unreadable rows simply report everything as readable.
    public func loadMeals() throws -> MealLoadResult {
        MealLoadResult(meals: try allMeals())
    }
}

public enum MealRepositoryError: Error, Equatable, LocalizedError {
    case mealNotFound(UUID)

    public var errorDescription: String? {
        switch self {
        case .mealNotFound: return "That meal no longer exists."
        }
    }
}
