import CVDomain
import Foundation
import GRDB

/// Applies an import plan in a single transaction: a failure part-way rolls everything back.
public final class SQLiteUserDataImporter: UserDataImporter {
    private let queue: DatabaseQueue

    public init(database: UserDatabase) {
        queue = database.queue
    }

    public func apply(_ plan: UserDataImportPlan) throws {
        let encoder = JSONEncoder()
        // Encode first so an encoding problem cannot leave a half-written import.
        // The export lists meals newest first and the app orders ties by insertion; insert oldest first
        // so meals with the same timestamp keep their order after a restore.
        let meals = try plan.meals.reversed().map { meal in
            (
                meal,
                String(decoding: try encoder.encode(meal.food), as: UTF8.self),
                String(decoding: try encoder.encode(meal.amount), as: UTF8.self),
                String(decoding: try encoder.encode(meal.result), as: UTF8.self)
            )
        }
        let templates = try plan.templates.map {
            ($0, String(decoding: try encoder.encode($0.items), as: UTF8.self))
        }
        let goalJSON = try plan.dailyGoal.map { String(decoding: try encoder.encode($0), as: UTF8.self) }

        try queue.write { db in
            // Plain INSERTs on purpose: an id that appeared since the preview aborts the whole import.
            for (meal, food, amount, result) in meals {
                try db.execute(
                    sql: """
                        INSERT INTO meal_entry (id, food_id, food_snapshot, amount, result, created_at, schema_version)
                        VALUES (?, ?, ?, ?, ?, ?, 1)
                        """,
                    arguments: [
                        meal.id.uuidString, meal.food.id.rawValue, food, amount, result,
                        meal.createdAt.millisecondsSince1970
                    ]
                )
            }
            for (template, items) in templates {
                try db.execute(
                    sql: "INSERT INTO meal_template (id, name, items_json, created_at) VALUES (?, ?, ?, ?)",
                    arguments: [template.id.uuidString, template.name, items, template.createdAt.millisecondsSince1970]
                )
            }
            for id in plan.favoriteFoodIDs {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO favorite_food (food_id, created_at) VALUES (?, ?)",
                    arguments: [id.rawValue, Date().millisecondsSince1970]
                )
            }
            if let goalJSON {
                try db.execute(
                    sql: "INSERT INTO daily_goal (id, goal_json) VALUES (1, ?) ON CONFLICT(id) DO NOTHING",
                    arguments: [goalJSON]
                )
            }
        }
    }
}
