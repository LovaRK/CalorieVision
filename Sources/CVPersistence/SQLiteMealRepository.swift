import CVDomain
import Foundation
import GRDB

/// A `MealRepository` backed by a SQLite database via GRDB.
///
/// Storage layout (migration "v1"):
///
/// ```sql
/// CREATE TABLE meal_entry (
///     id            TEXT PRIMARY KEY,
///     food_id       TEXT,
///     food_snapshot TEXT,
///     amount        TEXT,
///     result        TEXT,
///     created_at    INTEGER,
///     schema_version INTEGER
/// )
/// ```
///
/// `food_snapshot`, `amount` and `result` are JSON-encoded in TEXT columns so
/// that `Decimal` values never pass through `REAL`/`Double` and round-trip
/// exactly. `created_at` is stored as INTEGER milliseconds since 1970 UTC.
///
/// The database file lives in
/// `Application Support/CalorieVision/meals.sqlite`; the directory is created
/// if missing, and the file is protected with
/// `NSFileProtectionCompleteUntilFirstUserAuthentication` as soon as it
/// exists.
public final class SQLiteMealRepository: MealRepository {
    private let queue: DatabaseQueue

    /// Uses an already-open user database (shared with `SQLiteUserFoodRepository`).
    public init(database: UserDatabase) {
        queue = database.queue
    }

    /// Opens or creates the user database at `path` (see `UserDatabase`).
    public convenience init(path: String) throws {
        self.init(database: try UserDatabase(path: path))
    }

    public func allMeals() throws -> [MealEntry] {
        try queue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT id, food_snapshot, amount, result, created_at
                    FROM meal_entry
                    ORDER BY created_at DESC, rowid DESC
                    """
            )
            return try rows.map { try Self.meal(from: $0) }
        }
    }

    /// Loads every readable meal; rows that fail to decode are skipped and their ids reported, so one
    /// damaged row never hides the rest of the history (ADR-025). The damaged row stays in the database.
    public func loadMeals() throws -> MealLoadResult {
        try queue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT id, food_snapshot, amount, result, created_at
                    FROM meal_entry
                    ORDER BY created_at DESC, rowid DESC
                    """
            )
            var meals: [MealEntry] = []
            var unreadable: [String] = []
            for row in rows {
                do {
                    meals.append(try Self.meal(from: row))
                } catch {
                    unreadable.append((try? row.decode(String.self, forColumn: "id")) ?? "unknown")
                }
            }
            return MealLoadResult(meals: meals, unreadable: unreadable)
        }
    }

    public func add(_ meal: MealEntry) throws {
        let encoder = JSONEncoder()
        let foodSnapshot = try encoder.encode(meal.food)
        let amount = try encoder.encode(meal.amount)
        let result = try encoder.encode(meal.result)
        let createdAtMs = meal.createdAt.millisecondsSince1970

        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO meal_entry
                        (id, food_id, food_snapshot, amount, result, created_at, schema_version)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [
                    meal.id.uuidString,
                    meal.food.id.rawValue,
                    String(decoding: foodSnapshot, as: UTF8.self),
                    String(decoding: amount, as: UTF8.self),
                    String(decoding: result, as: UTF8.self),
                    createdAtMs,
                    1,
                ]
            )
        }
    }

    public func replace(_ meal: MealEntry) throws {
        let encoder = JSONEncoder()
        let food = String(decoding: try encoder.encode(meal.food), as: UTF8.self)
        let amount = String(decoding: try encoder.encode(meal.amount), as: UTF8.self)
        let result = String(decoding: try encoder.encode(meal.result), as: UTF8.self)
        try queue.write { db in
            try db.execute(sql: "UPDATE meal_entry SET food_id = ?, food_snapshot = ?, amount = ?, result = ? WHERE id = ?",
                           arguments: [meal.food.id.rawValue, food, amount, result, meal.id.uuidString])
            guard db.changesCount == 1 else { throw MealRepositoryError.mealNotFound(meal.id) }
        }
    }

    public func delete(id: UUID) throws {
        try queue.write { db in
            try db.execute(sql: "DELETE FROM meal_entry WHERE id = ?", arguments: [id.uuidString])
            guard db.changesCount == 1 else { throw MealRepositoryError.mealNotFound(id) }
        }
    }

    // MARK: - Decoding

    private static func meal(from row: Row) throws -> MealEntry {
        let id = try row.decode(String.self, forColumn: "id")
        let foodSnapshot = try row.decode(String.self, forColumn: "food_snapshot")
        let amount = try row.decode(String.self, forColumn: "amount")
        let result = try row.decode(String.self, forColumn: "result")
        let createdAtMs = try row.decode(Int64.self, forColumn: "created_at")

        let decoder = JSONDecoder()
        let food = try decoder.decode(FoodRecord.self, from: Data(foodSnapshot.utf8))
        let amountValue = try decoder.decode(NutritionAmount.self, from: Data(amount.utf8))
        let resultValue = try decoder.decode(NutritionResult.self, from: Data(result.utf8))
        guard let uuid = UUID(uuidString: id) else {
            throw SQLiteMealRepositoryError.corruptRow(id: id)
        }

        return MealEntry(
            id: uuid,
            food: food,
            amount: amountValue,
            result: resultValue,
            createdAt: Date(millisecondsSince1970: createdAtMs)
        )
    }
}

/// Errors raised by `SQLiteMealRepository` beyond those GRDB reports.
public enum SQLiteMealRepositoryError: Error, Equatable, LocalizedError {
    /// A stored row could not be turned back into a `MealEntry`.
    case corruptRow(id: String)

    public var errorDescription: String? {
        switch self {
        case .corruptRow(let id):
            return "A saved meal could not be read (id \(id))."
        }
    }
}
