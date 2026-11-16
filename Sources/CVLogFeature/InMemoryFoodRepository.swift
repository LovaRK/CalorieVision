import Foundation
import CVDomain

/// Non-persistent in-memory food catalog (tests, previews, and the fallback
/// when the bundled nutrition database cannot be opened).
public struct InMemoryFoodRepository: FoodRepository {
    private let foods: [FoodRecord]

    public init(foods: [FoodRecord]) {
        self.foods = foods
    }

    public func food(id: FoodID) -> FoodRecord? {
        foods.first { $0.id == id }
    }

    /// Case- and diacritic-insensitive substring match on the name, in list order.
    public func search(_ query: String, limit: Int) -> [FoodRecord] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = needle.isEmpty
            ? foods
            : foods.filter {
                $0.name.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        return Array(matches.prefix(max(0, limit)))
    }
}
