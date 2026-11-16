import CVDomain
import Foundation
import GRDB

/// Deletes all user data in one transaction: either everything goes or nothing does.
public final class SQLiteUserDataEraser: UserDataEraser {
    private let queue: DatabaseQueue

    /// Every table the user's data lives in. A new table must be added here (a test checks it).
    /// Order matters: `barcode_link` points at `user_food`, so it is emptied first.
    public static let erasedTables = [
        "meal_entry", "barcode_link", "user_food", "label_choice",
        "favorite_food", "meal_template", "daily_goal", "custom_measure"
    ]

    public init(database: UserDatabase) {
        queue = database.queue
    }

    public func eraseAll() throws {
        try queue.write { db in
            for table in Self.erasedTables {
                try db.execute(sql: "DELETE FROM \(table)")
            }
        }
        // Reclaim the space so deleted rows are not left readable in free pages.
        try queue.vacuum()
    }
}
