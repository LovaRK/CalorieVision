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
}