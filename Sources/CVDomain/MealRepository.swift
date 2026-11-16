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
    func add(_ meal: MealEntry) throws
    func replace(_ meal: MealEntry) throws
    func delete(id: UUID) throws
}

public enum MealRepositoryError: Error, Equatable, LocalizedError {
    case mealNotFound(UUID)

    public var errorDescription: String? {
        switch self {
        case .mealNotFound: return "That meal no longer exists."
        }
    }
}
