import Foundation
import CVDomain

/// In-memory personal memory: tests, previews, and the fallback when the user
/// database can't be opened (nothing survives a restart then, and the app says so).
public final class InMemoryPersonalMemoryRepository: PersonalMemoryRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var choiceLog: [LabelChoice] = []                  // oldest first
    private var favorites: [(FoodID, Date)] = []               // oldest first
    private var templateList: [MealTemplate] = []              // oldest first

    public init() {}

    public func recordChoice(_ choice: LabelChoice) {
        lock.withLock { choiceLog.append(choice) }
    }

    public func choices(forLabels labels: Set<String>) -> [LabelChoice] {
        lock.withLock { choiceLog.reversed().filter { labels.contains($0.label) } }
    }

    public func forgetChoices() {
        lock.withLock { choiceLog.removeAll() }
    }

    public func favoriteFoodIDs() -> [FoodID] {
        lock.withLock { favorites.reversed().map(\.0) }
    }

    public func setFavorite(_ foodID: FoodID, _ isFavorite: Bool, at date: Date) {
        lock.withLock {
            favorites.removeAll { $0.0 == foodID }
            if isFavorite { favorites.append((foodID, date)) }
        }
    }

    public func templates() -> [MealTemplate] {
        lock.withLock { templateList.reversed() }
    }

    public func saveTemplate(_ template: MealTemplate) {
        lock.withLock {
            templateList.removeAll { $0.id == template.id }
            templateList.append(template)
        }
    }

    public func deleteTemplate(id: UUID) {
        lock.withLock { templateList.removeAll { $0.id == id } }
    }
}
