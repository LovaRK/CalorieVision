import Foundation

public enum UserDataImportError: Error, Equatable, LocalizedError {
    case unreadable
    case unsupportedVersion(Int)
    case unavailable
    case tooLarge

    public var errorDescription: String? {
        switch self {
        case .unreadable:
            return "This file isn't a CalorieVision export, or it is damaged. Nothing was imported."
        case .unsupportedVersion(let version):
            return "This export is from a newer version of CalorieVision (format \(version)). Update the app and try again. Nothing was imported."
        case .unavailable:
            return "Your data isn't being saved on this device right now, so nothing can be imported."
        case .tooLarge:
            return "This file is much larger than a CalorieVision export can be, so it was not opened. Nothing was imported."
        }
    }
}

extension UserDataExport {
    /// Limits applied before anything is decoded or stored (hostile or damaged files). A real export of
    /// 10 years at 10 meals a day is ~36,500 meals and well under 40 MB.
    public static let maxImportBytes = 50 * 1024 * 1024
    public static let maxImportMeals = 100_000
    public static let maxImportTemplates = 2_000
    public static let maxImportFavorites = 50_000

    /// Reads an export file. Anything that is not a version this app understands is rejected whole.
    public static func parse(_ data: Data) throws -> UserDataExport {
        guard data.count <= maxImportBytes else { throw UserDataImportError.tooLarge }
        let probe: Int
        do {
            probe = try JSONDecoder().decode(VersionProbe.self, from: data).formatVersion
        } catch {
            throw UserDataImportError.unreadable
        }
        guard probe == currentFormatVersion else { throw UserDataImportError.unsupportedVersion(probe) }
        let export: UserDataExport
        do {
            export = try decode(data)
        } catch {
            throw UserDataImportError.unreadable
        }
        guard export.meals.count <= maxImportMeals, export.templates.count <= maxImportTemplates,
              export.favoriteFoodIDs.count <= maxImportFavorites
        else { throw UserDataImportError.tooLarge }
        return export
    }

    /// Reads a chosen file without loading more than the size limit; safe to call off the main actor.
    public static func readImportFile(at url: URL) throws -> UserDataExport {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= maxImportBytes else { throw UserDataImportError.tooLarge }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        // One byte past the limit catches a file that grew or lied about its size.
        let data = try handle.read(upToCount: maxImportBytes + 1) ?? Data()
        return try parse(data)
    }

    private struct VersionProbe: Decodable { let formatVersion: Int }
}

/// What importing an export would change (ADR-024). Built without touching storage, shown to the user,
/// and applied only after they confirm. Saved results are used as they are; nothing is recalculated.
public struct UserDataImportPlan: Sendable, Equatable {
    public let meals: [MealEntry]
    public let templates: [MealTemplate]
    public let favoriteFoodIDs: [FoodID]
    /// Set only when the user has no goal yet.
    public let dailyGoal: DailyGoal?
    /// Meals already in the app (same id), left untouched.
    public let alreadyPresentMeals: Int
    /// Names of meals that were skipped because their saved numbers are not usable.
    public let skippedMeals: [String]

    public init(
        meals: [MealEntry], templates: [MealTemplate], favoriteFoodIDs: [FoodID], dailyGoal: DailyGoal?,
        alreadyPresentMeals: Int = 0, skippedMeals: [String] = []
    ) {
        self.meals = meals
        self.templates = templates
        self.favoriteFoodIDs = favoriteFoodIDs
        self.dailyGoal = dailyGoal
        self.alreadyPresentMeals = alreadyPresentMeals
        self.skippedMeals = skippedMeals
    }

    public init(
        export: UserDataExport, existingMealIDs: Set<UUID>, existingTemplateIDs: Set<UUID>,
        existingFavorites: Set<FoodID>, hasGoal: Bool
    ) {
        var seenMeals = Set<UUID>()
        var meals: [MealEntry] = []
        var present = 0
        var skipped: [String] = []
        for meal in export.meals {
            if existingMealIDs.contains(meal.id) { present += 1; continue }
            guard seenMeals.insert(meal.id).inserted else { continue } // repeated inside the file
            if Self.isUsable(meal) { meals.append(meal) } else { skipped.append(meal.food.name) }
        }
        var seenTemplates = Set<UUID>()
        let templates = export.templates.filter {
            !existingTemplateIDs.contains($0.id) && seenTemplates.insert($0.id).inserted
        }
        var seenFavorites = Set<FoodID>()
        let favorites = export.favoriteFoodIDs.filter {
            !existingFavorites.contains($0) && seenFavorites.insert($0).inserted
        }
        let goal: DailyGoal? = (!hasGoal && (try? export.dailyGoal.validate()) != nil && export.dailyGoal != DailyGoal())
            ? export.dailyGoal : nil
        self.init(
            meals: meals, templates: templates, favoriteFoodIDs: favorites, dailyGoal: goal,
            alreadyPresentMeals: present, skippedMeals: skipped
        )
    }

    /// Saved numbers must be sane: no negatives, a positive weight, a named food.
    static func isUsable(_ meal: MealEntry) -> Bool {
        let result = meal.result
        let values = [result.kilocalories, result.proteinGrams, result.carbohydratesGrams, result.fatGrams, result.fiberGrams]
        return !meal.food.name.trimmingCharacters(in: .whitespaces).isEmpty
            && values.allSatisfy { $0 >= 0 && $0 <= 100_000 }
            && result.gramsUsed > 0 && result.gramsUsed <= 100_000
    }

    public var isEmpty: Bool {
        meals.isEmpty && templates.isEmpty && favoriteFoodIDs.isEmpty && dailyGoal == nil
    }

    /// "12 meals, 2 templates, 1 favorite, your goal. 3 meals are already here."
    public var summary: String {
        func count(_ n: Int, _ one: String, _ many: String) -> String { "\(n) \(n == 1 ? one : many)" }
        var parts: [String] = []
        if !meals.isEmpty { parts.append(count(meals.count, "meal", "meals")) }
        if !templates.isEmpty { parts.append(count(templates.count, "template", "templates")) }
        if !favoriteFoodIDs.isEmpty { parts.append(count(favoriteFoodIDs.count, "favorite", "favorites")) }
        if dailyGoal != nil { parts.append("your goal") }
        var text = parts.isEmpty ? "Nothing new to import." : "Will add " + parts.joined(separator: ", ") + "."
        if alreadyPresentMeals > 0 {
            text += " \(count(alreadyPresentMeals, "meal is", "meals are")) already here and stay unchanged."
        }
        if !skippedMeals.isEmpty {
            text += " Skipped \(count(skippedMeals.count, "meal", "meals")) with unusable numbers: "
                + skippedMeals.prefix(3).joined(separator: ", ") + (skippedMeals.count > 3 ? ", …" : "") + "."
        }
        return text
    }
}

/// Adds the planned data in one step: either everything is added or nothing is.
public protocol UserDataImporter: Sendable {
    func apply(_ plan: UserDataImportPlan) throws
}
