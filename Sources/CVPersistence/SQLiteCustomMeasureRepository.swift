import CVDomain
import Foundation
import GRDB

/// Stores custom household measures (migration "v5"). Grams are kept as a decimal string so
/// they never pass through `REAL` and round-trip exactly.
public final class SQLiteCustomMeasureRepository: CustomMeasureRepository {
    private let queue: DatabaseQueue

    public init(database: UserDatabase) {
        queue = database.queue
    }

    public func measures(for foodID: FoodID) throws -> [CustomMeasure] {
        try queue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT id, food_id, name, grams, created_at FROM custom_measure WHERE food_id = ? ORDER BY created_at, rowid",
                arguments: [foodID.rawValue]
            )
            return try rows.map { row in
                guard let id = UUID(uuidString: row["id"]),
                      let grams = Decimal(string: row["grams"], locale: Locale(identifier: "en_US_POSIX"))
                else { throw CustomMeasureStorageError.unreadable(row["id"]) }
                return CustomMeasure(
                    id: id, foodID: FoodID(row["food_id"]), name: row["name"], grams: grams,
                    createdAt: Date(millisecondsSince1970: row["created_at"])
                )
            }
        }
    }

    public func save(_ measure: CustomMeasure) throws {
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO custom_measure (id, food_id, name, grams, created_at) VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET name = excluded.name, grams = excluded.grams
                    """,
                arguments: [
                    measure.id.uuidString, measure.foodID.rawValue, measure.name,
                    "\(measure.grams)", measure.createdAt.millisecondsSince1970
                ]
            )
        }
    }

    public func delete(id: UUID) throws {
        try queue.write { db in
            try db.execute(sql: "DELETE FROM custom_measure WHERE id = ?", arguments: [id.uuidString])
        }
    }
}

public enum CustomMeasureStorageError: Error, LocalizedError {
    case unreadable(String)
    public var errorDescription: String? {
        switch self {
        case .unreadable(let id): return "A saved measure could not be read (id \(id))."
        }
    }
}
