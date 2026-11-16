import CVDomain
import Foundation
import GRDB

/// One local set of targets shared by all calendar days (migration v4).
public struct SQLiteDailyGoalRepository: DailyGoalRepository {
    private let queue: DatabaseQueue
    public init(database: UserDatabase) { queue = database.queue }

    public func dailyGoal() throws -> DailyGoal {
        try queue.read { db in
            guard let json = try String.fetchOne(db, sql: "SELECT goal_json FROM daily_goal WHERE id = 1") else {
                return DailyGoal()
            }
            return try JSONDecoder().decode(DailyGoal.self, from: Data(json.utf8))
        }
    }

    public func saveDailyGoal(_ goal: DailyGoal) throws {
        let json = String(decoding: try JSONEncoder().encode(goal), as: UTF8.self)
        try queue.write { db in
            try db.execute(sql: "INSERT INTO daily_goal (id, goal_json) VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET goal_json = excluded.goal_json", arguments: [json])
        }
    }
}
