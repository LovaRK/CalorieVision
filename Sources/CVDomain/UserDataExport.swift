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

    /// Human-readable, stable JSON: sorted keys, ISO 8601 dates with milliseconds.
    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(Self.dateStyle))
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
