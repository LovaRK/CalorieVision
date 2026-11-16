import CVDomain
import Foundation
import GRDB

/// Photo corrections, favorites and meal templates in the user database
/// (migration "v3", ADR-012).
public struct SQLitePersonalMemoryRepository: PersonalMemoryRepository {
    /// Choices older than this are deleted when a new one is recorded.
    public static let choiceRetention: TimeInterval = 365 * 24 * 3600
    /// At most this many choices are kept per label (newest win).
    public static let maxChoicesPerLabel = 200

    private let queue: DatabaseQueue

    public init(database: UserDatabase) {
        queue = database.queue
    }

    // MARK: - Photo corrections

    public func recordChoice(_ choice: LabelChoice) throws {
        let at = choice.chosenAt.millisecondsSince1970
        let cutoff = choice.chosenAt.addingTimeInterval(-Self.choiceRetention).millisecondsSince1970
        try queue.write { db in
            try db.execute(
                sql: "INSERT INTO label_choice (label, food_id, chosen_at) VALUES (?, ?, ?)",
                arguments: [choice.label, choice.foodID.rawValue, at]
            )
            try db.execute(sql: "DELETE FROM label_choice WHERE chosen_at < ?", arguments: [cutoff])
            try db.execute(
                sql: """
                    DELETE FROM label_choice WHERE label = ? AND id NOT IN (
                        SELECT id FROM label_choice WHERE label = ? ORDER BY chosen_at DESC, id DESC LIMIT ?
                    )
                    """,
                arguments: [choice.label, choice.label, Self.maxChoicesPerLabel]
            )
        }
    }

    public func choices(forLabels labels: Set<String>) throws -> [LabelChoice] {
        guard !labels.isEmpty else { return [] }
        let sortedLabels = labels.sorted()
        let placeholders = Array(repeating: "?", count: sortedLabels.count).joined(separator: ", ")
        return try queue.read { db in
            try Row.fetchAll(
                db,
                sql: """
                    SELECT label, food_id, chosen_at FROM label_choice
                    WHERE label IN (\(placeholders)) ORDER BY chosen_at DESC, id DESC
                    """,
                arguments: StatementArguments(sortedLabels)
            ).map { row in
                LabelChoice(
                    label: row["label"],
                    foodID: FoodID(row["food_id"]),
                    chosenAt: Date(millisecondsSince1970: row["chosen_at"])
                )
            }
        }
    }

    public func forgetChoices() throws {
        try queue.write { db in try db.execute(sql: "DELETE FROM label_choice") }
    }

    // MARK: - Favorites

    public func favoriteFoodIDs() throws -> [FoodID] {
        try queue.read { db in
            try String.fetchAll(db, sql: "SELECT food_id FROM favorite_food ORDER BY created_at DESC, rowid DESC")
                .map(FoodID.init)
        }
    }

    public func setFavorite(_ foodID: FoodID, _ isFavorite: Bool, at date: Date) throws {
        try queue.write { db in
            if isFavorite {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO favorite_food (food_id, created_at) VALUES (?, ?)",
                    arguments: [foodID.rawValue, date.millisecondsSince1970]
                )
            } else {
                try db.execute(sql: "DELETE FROM favorite_food WHERE food_id = ?", arguments: [foodID.rawValue])
            }
        }
    }

    // MARK: - Templates

    public func templates() throws -> [MealTemplate] {
        try queue.read { db in
            try Row.fetchAll(
                db, sql: "SELECT id, name, items_json, created_at FROM meal_template ORDER BY created_at DESC, rowid DESC"
            ).map { row in
                guard let id = UUID(uuidString: row["id"]) else {
                    throw SQLitePersonalMemoryError.corruptTemplateID(row["id"])
                }
                let json: String = row["items_json"]
                return MealTemplate(
                    id: id,
                    name: row["name"],
                    items: try JSONDecoder().decode([MealTemplate.Item].self, from: Data(json.utf8)),
                    createdAt: Date(millisecondsSince1970: row["created_at"])
                )
            }
        }
    }

    public func saveTemplate(_ template: MealTemplate) throws {
        let json = String(decoding: try JSONEncoder().encode(template.items), as: UTF8.self)
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO meal_template (id, name, items_json, created_at) VALUES (?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET name = excluded.name, items_json = excluded.items_json
                    """,
                arguments: [template.id.uuidString, template.name, json, template.createdAt.millisecondsSince1970]
            )
        }
    }

    public func deleteTemplate(id: UUID) throws {
        try queue.write { db in
            try db.execute(sql: "DELETE FROM meal_template WHERE id = ?", arguments: [id.uuidString])
        }
    }
}

public enum SQLitePersonalMemoryError: Error, Equatable, LocalizedError {
    case corruptTemplateID(String)

    public var errorDescription: String? {
        switch self {
        case .corruptTemplateID(let id): return "A saved meal template is damaged (\(id))."
        }
    }
}
