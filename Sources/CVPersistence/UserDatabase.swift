import Foundation
import GRDB

/// The user's own on-device database (`Application Support/CalorieVision/meals.sqlite`):
/// meal history, foods the user created from labels, and barcode links.
///
/// Migrations are append-only; a shipped migration is never edited.
/// - "v1": `meal_entry` (ADR-003)
/// - "v2": `user_food`, `barcode_link` (ADR-010)
public final class UserDatabase: Sendable {
    let queue: DatabaseQueue

    /// Opens or creates the database, creating the parent directory and applying
    /// pending migrations. The file gets `completeUntilFirstUserAuthentication` protection.
    public init(path: String) throws {
        let directory = (path as NSString).deletingLastPathComponent
        if !directory.isEmpty {
            try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        }
        queue = try DatabaseQueue(path: path)
        try Self.migrator.migrate(queue)
        try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: path
        )
    }

    /// Names of applied migrations, oldest first (for tests and diagnostics).
    public func appliedMigrations() throws -> [String] {
        try queue.read { db in try Self.migrator.appliedMigrations(db) }
    }

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(sql: """
                CREATE TABLE meal_entry (
                    id             TEXT PRIMARY KEY NOT NULL,
                    food_id        TEXT NOT NULL,
                    food_snapshot  TEXT NOT NULL,
                    amount         TEXT NOT NULL,
                    result         TEXT NOT NULL,
                    created_at     INTEGER NOT NULL,
                    schema_version INTEGER NOT NULL
                );
                CREATE INDEX meal_entry_created_at ON meal_entry(created_at);
                """)
        }
        migrator.registerMigration("v2") { db in
            try db.execute(sql: """
                CREATE TABLE user_food (
                    id         TEXT PRIMARY KEY NOT NULL,   -- "user:<uuid>"
                    name       TEXT NOT NULL,
                    food_json  TEXT NOT NULL,               -- FoodRecord JSON (Decimals as text)
                    created_at INTEGER NOT NULL             -- ms since 1970 UTC
                );
                CREATE INDEX user_food_created_at ON user_food(created_at);
                CREATE TABLE barcode_link (
                    gtin       TEXT PRIMARY KEY NOT NULL,   -- GTIN-14
                    food_id    TEXT NOT NULL REFERENCES user_food(id),
                    created_at INTEGER NOT NULL
                );
                """)
        }
        return migrator
    }
}
