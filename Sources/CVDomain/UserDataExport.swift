import Foundation

/// Everything a user can take out of the app as one JSON file (ADR-017).
/// Numbers are the saved results, written exactly as stored; nothing is recalculated.
public struct UserDataExport: Sendable, Codable, Equatable {
    public static let currentFormatVersion = 1

    public let formatVersion: Int
    public let exportedAt: Date
    public let meals: [MealEntry]
    public let templates: [MealTemplate]
    public let favoriteFoodIDs: [FoodID]
    public let dailyGoal: DailyGoal

    public init(
        exportedAt: Date, meals: [MealEntry], templates: [MealTemplate],
        favoriteFoodIDs: [FoodID], dailyGoal: DailyGoal
    ) {
        formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.meals = meals
        self.templates = templates
        self.favoriteFoodIDs = favoriteFoodIDs
        self.dailyGoal = dailyGoal
    }

    /// ISO 8601 with milliseconds (the precision meals are stored with), so no time is lost.
    private static let dateStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// "2026-11-16T22:23:25.260Z": whole milliseconds, rounded (not truncated) so no time drifts by 1 ms.
    static func timestamp(_ date: Date) -> String {
        let milliseconds = Int64((date.timeIntervalSince1970 * 1000).rounded())
        let wholeSeconds = Date(timeIntervalSince1970: Double(milliseconds.floorDiv(1000)))
        let fraction = Int(milliseconds - milliseconds.floorDiv(1000) * 1000)
        let base = wholeSeconds.formatted(Date.ISO8601FormatStyle()) // "...:25Z"
        return String(base.dropLast()) + "." + String(format: "%03d", fraction) + "Z"
    }

    /// Human-readable, stable JSON: sorted keys, ISO 8601 dates with milliseconds.
    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.timestamp(date))
        }
        return try encoder.encode(self)
    }

    public static func decode(_ data: Data) throws -> UserDataExport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            return try Date(text, strategy: Self.dateStyle)
        }
        return try decoder.decode(UserDataExport.self, from: data)
    }
}

/// Removes every piece of the user's own data (meals, their foods, barcode links, memory,
/// templates, goals). The bundled food reference data is not touched.
public protocol UserDataEraser: Sendable {
    func eraseAll() throws
}

private extension Int64 {
    /// Division that rounds toward negative infinity (times before 1970 stay correct).
    func floorDiv(_ divisor: Int64) -> Int64 {
        let quotient = self / divisor
        return (self % divisor != 0 && (self < 0) != (divisor < 0)) ? quotient - 1 : quotient
    }
}
