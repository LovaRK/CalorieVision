import CVDomain
import Foundation
import GRDB

/// The bundled, read-only nutrition reference database built by
/// `tools/etl/build_nutrition_db.py` from USDA FoodData Central (CC0).
///
/// - Values are stored per 100 g as decimal TEXT and parsed straight into
///   `Decimal`, so nothing passes through `Double`.
/// - Search uses the FTS5 index `food_fts` (name, aliases, USDA description)
///   with deterministic ranking: exact alias match, then curated foods, then
///   name-prefix matches, then dataset (FNDDS, Foundation, SR Legacy), then
///   bm25 relevance, then shorter names.
public struct SQLiteFoodRepository: FoodRepository {
    private let queue: DatabaseQueue
    /// `db_meta.database_version`, stamped on every `FoodRecord` for provenance.
    public let databaseVersion: String

    /// Opens the database read-only.
    public init(path: String) throws {
        var configuration = Configuration()
        configuration.readonly = true
        queue = try DatabaseQueue(path: path, configuration: configuration)
        let version = try queue.read { db in
            try String.fetchOne(db, sql: "SELECT value FROM db_meta WHERE key = 'database_version'")
        }
        guard let version else { throw SQLiteFoodRepositoryError.missingDatabaseVersion }
        databaseVersion = version
    }

    public func food(id: FoodID) throws -> FoodRecord? {
        try queue.read { db in
            let rows = try Row.fetchAll(
                db, sql: "SELECT \(Self.columns) FROM food f WHERE f.id = ?", arguments: [id.rawValue]
            )
            return try records(from: rows, db: db).first
        }
    }

    public func search(_ query: String, limit: Int) throws -> [FoodRecord] {
        let limit = max(0, limit)
        let tokens = Self.tokens(in: query)
        return try queue.read { db in
            if tokens.isEmpty {
                let rows = try Row.fetchAll(
                    db,
                    sql: """
                        SELECT \(Self.columns) FROM food f
                        WHERE f.curated_rank IS NOT NULL
                        ORDER BY f.curated_rank
                        LIMIT ?
                        """,
                    arguments: [limit]
                )
                return try records(from: rows, db: db)
            }
            let phrase = tokens.joined(separator: " ")
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT \(Self.columns) FROM food_fts
                    JOIN food f ON f.id = food_fts.food_id
                    WHERE food_fts MATCH :match
                    ORDER BY
                        EXISTS (SELECT 1 FROM food_alias a WHERE a.food_id = f.id AND a.alias = :phrase) DESC,
                        f.curated_rank IS NULL,
                        lower(f.name) LIKE :prefix ESCAPE '\\' DESC,
                        f.dataset_rank,
                        bm25(food_fts, 0.0, 10.0, 8.0, 1.0),
                        length(f.name),
                        f.id
                    LIMIT :limit
                    """,
                arguments: [
                    "match": Self.matchExpression(tokens),
                    "phrase": phrase,
                    "prefix": Self.likeEscaped(phrase) + "%",
                    "limit": limit,
                ]
            )
            return try records(from: rows, db: db)
        }
    }

    // MARK: - Query building

    /// Lower-cased letter/digit runs; everything else (quotes, operators,
    /// punctuation) is a separator, so user text can never inject FTS syntax.
    static func tokens(in query: String) -> [String] {
        query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .prefix(8)
            .map { $0 }
    }

    /// Every token must match; the last one as a prefix (the user is still typing).
    static func matchExpression(_ tokens: [String]) -> String {
        tokens.enumerated().map { index, token in
            index == tokens.count - 1 ? "\"\(token)\"*" : "\"\(token)\""
        }.joined(separator: " ")
    }

    private static func likeEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    // MARK: - Decoding

    private static let columns = """
        f.id, f.fdc_id, f.name, f.source_id, f.kcal_per_100g, f.protein_per_100g,
        f.carbohydrate_per_100g, f.fat_per_100g, f.fiber_per_100g
        """

    private func records(from rows: [Row], db: Database) throws -> [FoodRecord] {
        guard !rows.isEmpty else { return [] }
        let ids: [String] = rows.map { $0["id"] }
        let servingsByFood = try servings(for: ids, db: db)
        return try rows.map { row in
            let id: String = row["id"]
            let fdcID: Int64 = row["fdc_id"]
            let sourceID: String = row["source_id"]
            return FoodRecord(
                id: FoodID(id),
                name: row["name"],
                kilocaloriesPer100g: try Self.decimal(row, "kcal_per_100g", food: id),
                proteinPer100g: try Self.decimal(row, "protein_per_100g", food: id),
                carbohydratesPer100g: try Self.decimal(row, "carbohydrate_per_100g", food: id),
                fatPer100g: try Self.decimal(row, "fat_per_100g", food: id),
                fiberPer100g: try Self.decimal(row, "fiber_per_100g", food: id),
                servings: servingsByFood[id] ?? [],
                sourceProvenance: "\(sourceID):\(fdcID)",
                databaseVersion: databaseVersion
            )
        }
    }

    private func servings(for foodIDs: [String], db: Database) throws -> [String: [Serving]] {
        let placeholders = Array(repeating: "?", count: foodIDs.count).joined(separator: ",")
        let rows = try Row.fetchAll(
            db,
            sql: """
                SELECT food_id, id, name, grams FROM serving
                WHERE food_id IN (\(placeholders))
                ORDER BY food_id, sort_order
                """,
            arguments: StatementArguments(foodIDs)
        )
        var result: [String: [Serving]] = [:]
        for row in rows {
            let foodID: String = row["food_id"]
            let id: String = row["id"]
            let serving = Serving(
                id: ServingID(id),
                name: row["name"],
                grams: try Self.decimal(row, "grams", food: foodID)
            )
            result[foodID, default: []].append(serving)
        }
        return result
    }

    private static let posix = Locale(identifier: "en_US_POSIX")

    private static func decimal(_ row: Row, _ column: String, food: String) throws -> Decimal {
        let text: String? = row[column]
        guard let text, let value = Decimal(string: text, locale: posix) else {
            throw SQLiteFoodRepositoryError.invalidNumber(food: food, column: column)
        }
        return value
    }
}

/// Errors raised by `SQLiteFoodRepository` beyond those GRDB reports.
public enum SQLiteFoodRepositoryError: Error, Equatable, LocalizedError {
    case missingDatabaseVersion
    case invalidNumber(food: String, column: String)

    public var errorDescription: String? {
        switch self {
        case .missingDatabaseVersion:
            return "The food database is missing its version information."
        case .invalidNumber(let food, let column):
            return "The food database has an unreadable value (\(column) for \(food))."
        }
    }
}
