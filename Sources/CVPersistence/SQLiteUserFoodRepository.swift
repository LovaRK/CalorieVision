import CVDomain
import Foundation
import GRDB

/// Foods the user created (e.g. from a scanned label) and their barcode links,
/// stored in the user database (migration "v2"). Never touches the USDA reference data.
public struct SQLiteUserFoodRepository: UserFoodRepository {
    private let queue: DatabaseQueue

    public init(database: UserDatabase) {
        queue = database.queue
    }

    public func save(_ food: FoodRecord, barcode: GTIN?) throws {
        guard food.id.isUserFood else { throw SQLiteUserFoodRepositoryError.notAUserFood(food.id.rawValue) }
        let json = String(decoding: try JSONEncoder().encode(food), as: UTF8.self)
        let now = Date().millisecondsSince1970
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO user_food (id, name, food_json, created_at) VALUES (?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET name = excluded.name, food_json = excluded.food_json
                    """,
                arguments: [food.id.rawValue, food.name, json, now]
            )
            if let barcode {
                try db.execute(
                    sql: """
                        INSERT INTO barcode_link (gtin, food_id, created_at) VALUES (?, ?, ?)
                        ON CONFLICT(gtin) DO UPDATE SET food_id = excluded.food_id, created_at = excluded.created_at
                        """,
                    arguments: [barcode.gtin14, food.id.rawValue, now]
                )
            }
        }
    }

    public func food(forBarcode barcode: GTIN) throws -> FoodRecord? {
        try queue.read { db in
            let json = try String.fetchOne(
                db,
                sql: """
                    SELECT f.food_json FROM barcode_link b JOIN user_food f ON f.id = b.food_id
                    WHERE b.gtin = ?
                    """,
                arguments: [barcode.gtin14]
            )
            return try json.map(Self.decode)
        }
    }

    public func food(id: FoodID) throws -> FoodRecord? {
        try queue.read { db in
            try String.fetchOne(db, sql: "SELECT food_json FROM user_food WHERE id = ?", arguments: [id.rawValue])
                .map(Self.decode)
        }
    }

    /// Newest first. Every word must appear in the name (case-insensitive);
    /// an empty query lists recent user foods.
    public func search(_ query: String, limit: Int) throws -> [FoodRecord] {
        let words = query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .prefix(8)
        let conditions = words.map { _ in "lower(name) LIKE ? ESCAPE '\\'" }
        let whereClause = conditions.isEmpty ? "" : "WHERE " + conditions.joined(separator: " AND ")
        var arguments: [any DatabaseValueConvertible] = words.map { "%" + Self.likeEscaped($0) + "%" }
        arguments.append(max(0, limit))
        return try queue.read { db in
            try String.fetchAll(
                db,
                sql: "SELECT food_json FROM user_food \(whereClause) ORDER BY created_at DESC, rowid DESC LIMIT ?",
                arguments: StatementArguments(arguments)
            ).map(Self.decode)
        }
    }

    private static func decode(_ json: String) throws -> FoodRecord {
        try JSONDecoder().decode(FoodRecord.self, from: Data(json.utf8))
    }

    private static func likeEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}

public enum SQLiteUserFoodRepositoryError: Error, Equatable, LocalizedError {
    case notAUserFood(String)

    public var errorDescription: String? {
        switch self {
        case .notAUserFood(let id): return "Only foods you created can be saved here (\(id))."
        }
    }
}
