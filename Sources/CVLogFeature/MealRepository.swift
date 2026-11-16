import CVDomain

/// Storage abstraction for meal history. Swappable: in-memory now, SQLite later.
public protocol MealRepository: AnyObject {
    func allMeals() -> [MealEntry]
    func add(_ meal: MealEntry)
}
