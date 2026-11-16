import Foundation
import CVDomain
import CVNutrition

/// One catalog for the app: the user's own foods (labels they scanned) first, then
/// the read-only reference data. Saves and barcode links go to the user side only,
/// so canonical USDA records are never modified. Reference foods get household
/// measures (katori, ½ cup, tablespoon) derived from their cup weight (ADR-013).
public struct CombinedFoodRepository: UserFoodRepository {
    private let user: any UserFoodRepository
    private let reference: any FoodRepository

    public init(user: any UserFoodRepository, reference: any FoodRepository) {
        self.user = user
        self.reference = reference
    }

    public func food(id: FoodID) throws -> FoodRecord? {
        id.isUserFood ? try user.food(id: id) : try reference.food(id: id).map(HouseholdMeasures.augment)
    }

    /// User matches first (newest first), then reference matches, without duplicates.
    public func search(_ query: String, limit: Int) throws -> [FoodRecord] {
        let limit = max(0, limit)
        let mine = try user.search(query, limit: limit)
        let rest = try reference.search(query, limit: limit).map(HouseholdMeasures.augment)
        var seen = Set<FoodID>()
        return Array((mine + rest).filter { seen.insert($0.id).inserted }.prefix(limit))
    }

    public func save(_ food: FoodRecord, barcode: GTIN?) throws {
        try user.save(food, barcode: barcode)
    }

    public func food(forBarcode barcode: GTIN) throws -> FoodRecord? {
        try user.food(forBarcode: barcode)
    }
}

/// In-memory user foods: tests, previews, and the fallback when the user database
/// can't be opened (nothing survives a restart then, and the app says so).
public final class InMemoryUserFoodRepository: UserFoodRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var foods: [FoodRecord] = []          // newest last
    private var links: [GTIN: FoodID] = [:]

    public init() {}

    public func save(_ food: FoodRecord, barcode: GTIN?) throws {
        guard food.id.isUserFood else { throw InMemoryUserFoodError.notAUserFood }
        lock.withLock {
            foods.removeAll { $0.id == food.id }
            foods.append(food)
            if let barcode { links[barcode] = food.id }
        }
    }

    public func food(forBarcode barcode: GTIN) -> FoodRecord? {
        lock.withLock { links[barcode].flatMap { id in foods.first { $0.id == id } } }
    }

    public func food(id: FoodID) -> FoodRecord? {
        lock.withLock { foods.first { $0.id == id } }
    }

    public func search(_ query: String, limit: Int) -> [FoodRecord] {
        let words = query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        return lock.withLock {
            Array(foods.reversed().filter { food in
                let name = food.name.lowercased()
                return words.allSatisfy { name.contains($0) }
            }.prefix(max(0, limit)))
        }
    }
}

public enum InMemoryUserFoodError: Error, Equatable {
    case notAUserFood
}
