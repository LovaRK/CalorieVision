import Foundation
import Observation
import CVDomain

/// MainActor-bound, observable store the UI reads and writes. Delegates
/// storage to a `MealRepository`, food lookup to a `FoodRepository`, and
/// calculation to a `MealLogger`.
///
/// Storage is throwing: a failed save or load is surfaced in `storeError`
/// rather than silently treated as success.
@MainActor
@Observable
public final class MealStore {
    @ObservationIgnored private let repository: MealRepository
    @ObservationIgnored private let foodRepository: FoodRepository
    @ObservationIgnored private let logger: MealLogger
    @ObservationIgnored private let memory: PersonalMemoryRepository
    @ObservationIgnored private let goals: DailyGoalRepository
    @ObservationIgnored private let eraser: UserDataEraser?
    @ObservationIgnored private let customMeasures: CustomMeasureRepository
    @ObservationIgnored private let importer: UserDataImporter?
    @ObservationIgnored private let now: @Sendable () -> Date

    /// The food catalog (your foods + reference data), for features such as photo
    /// recognition that turn guesses into foods the user can pick.
    public nonisolated var catalog: any FoodRepository { foodRepository }

    public private(set) var meals: [MealEntry]
    public private(set) var storeError: String?
    /// Favorite foods' IDs, most recently added first.
    public private(set) var favoriteIDs: [FoodID] = []
    /// Meal templates, newest first.
    public private(set) var templates: [MealTemplate] = []
    public private(set) var dailyGoal = DailyGoal()
    /// How energy and food weights are shown (ADR-022); calculations never use these.
    public private(set) var displayUnits: DisplayUnits

    /// Called when the user changes units, so the app can persist them.
    @ObservationIgnored public var onDisplayUnitsChanged: (@MainActor (DisplayUnits) -> Void)?

    /// Called after meals or the goal change (log, edit, delete, goal save, reload).
    /// Used to publish to Apple Health and the widget; it never affects saving.
    @ObservationIgnored public var onDataChanged: (@MainActor (MealStore) -> Void)?

    public init(
        repository: MealRepository = InMemoryMealRepository(),
        foodRepository: FoodRepository,
        memory: PersonalMemoryRepository = InMemoryPersonalMemoryRepository(),
        goals: DailyGoalRepository = InMemoryDailyGoalRepository(),
        eraser: UserDataEraser? = nil,
        customMeasures: CustomMeasureRepository = InMemoryCustomMeasureRepository(),
        importer: UserDataImporter? = nil,
        displayUnits: DisplayUnits = .standard,
        logger: MealLogger = MealLogger(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.repository = repository
        self.foodRepository = foodRepository
        self.memory = memory
        self.goals = goals
        self.eraser = eraser
        self.customMeasures = customMeasures
        self.importer = importer
        self.displayUnits = displayUnits
        self.logger = logger
        self.now = now
        do {
            let loaded = try repository.loadMeals()
            self.meals = loaded.meals
            self.storeError = Self.unreadableMessage(loaded.unreadable)
        } catch {
            self.meals = []
            self.storeError = error.localizedDescription
        }
        do {
            self.favoriteIDs = try memory.favoriteFoodIDs()
            self.templates = try memory.templates()
        } catch {
            self.storeError = error.localizedDescription
        }
        do {
            self.dailyGoal = try goals.dailyGoal()
        } catch {
            self.storeError = error.localizedDescription
        }
    }

    /// Reports a persistence failure that happened before the store existed
    /// (e.g. the SQLite database could not be opened at app launch).
    public func reportPersistenceFailure(_ message: String) {
        storeError = message
    }

    /// How far back a meal may be logged, and how far ahead of "now" counts as now (clock drift).
    static let maximumBackdating: TimeInterval = 366 * 24 * 3600
    static let futureTolerance: TimeInterval = 60

    /// Checks a user-chosen meal time (ADR-020). `nil` means "now".
    private func validatedTime(_ time: Date?) throws -> Date? {
        guard let time else { return nil }
        let current = now()
        if time > current.addingTimeInterval(Self.futureTolerance) { throw MealLoggingError.timeInFuture }
        if time < current.addingTimeInterval(-Self.maximumBackdating) { throw MealLoggingError.timeTooOld }
        return min(time, current)
    }

    /// Logs a meal now, or at `time` (earlier today or a previous day, up to a year back).
    public func log(food: FoodRecord, amount: NutritionAmount, at time: Date? = nil) throws {
        let chosen = try validatedTime(time)
        let meal = try chosen.map { try logger.makeMeal(food: food, amount: amount, id: UUID(), createdAt: $0) }
            ?? logger.makeMeal(food: food, amount: amount)
        do {
            try repository.add(meal)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    public func relog(_ meal: MealEntry) throws {
        guard let currentFood = try foodRepository.food(id: meal.food.id) else {
            throw MealLoggingError.foodNotFound(meal.food.id)
        }
        let newMeal = try logger.makeMeal(food: currentFood, amount: meal.amount)
        do {
            try repository.add(newMeal)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    /// Replaces an existing meal while preserving its identity; the logged time is kept unless a new
    /// `time` is given. Its nutrition is always recalculated from the chosen food and amount.
    public func edit(_ meal: MealEntry, food: FoodRecord, amount: NutritionAmount, at time: Date? = nil) throws {
        // An unchanged time is always accepted (an old meal stays editable); only a new time is validated.
        var createdAt = meal.createdAt
        if let time, time != meal.createdAt { createdAt = try validatedTime(time) ?? meal.createdAt }
        let replacement = try logger.makeMeal(food: food, amount: amount, id: meal.id, createdAt: createdAt)
        do {
            try repository.replace(replacement)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    public func delete(_ meal: MealEntry) throws {
        do {
            try repository.delete(id: meal.id)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    /// Totals saved meals for `now` in the supplied local calendar.
    public func todaySummary(calendar: Calendar = .current) -> DailyNutritionSummary {
        DailyNutritionSummary(meals: meals.filter { calendar.isDate($0.createdAt, inSameDayAs: now()) })
    }

    /// What Siri says about today (ADR-019).
    public func spokenTodaySummary(calendar: Calendar = .current) -> String {
        let today = meals.filter { calendar.isDate($0.createdAt, inSameDayAs: now()) }
        return SpokenSummary.today(
            kilocalories: DailyNutritionSummary(meals: today).kilocalories,
            mealCount: today.count,
            goal: dailyGoal.kilocalories
        )
    }

    /// The most recently logged meal, if any (newest first).
    public var lastMeal: MealEntry? { meals.first }

    /// The last seven local calendar days ending today, oldest first (ADR-015).
    public func weeklyTrend(calendar: Calendar = .current) -> WeeklyTrend {
        WeeklyTrend(meals: meals, endingOn: now(), calendar: calendar)
    }

    /// What the Today widget shows right now (ADR-016).
    public func widgetSnapshot(calendar: Calendar = .current) -> WidgetSnapshot {
        WidgetSnapshot(trend: weeklyTrend(calendar: calendar), goal: dailyGoal, generatedAt: now())
    }

    /// Plan for syncing meals to Apple Health; see `HealthSyncPlan`.
    public func healthSyncPlan(written: [UUID: String], since: Date) -> HealthSyncPlan {
        HealthSyncPlan(meals: meals, written: written, since: since)
    }

    // MARK: - Custom household measures (ADR-023)

    /// The food as the catalog has it now, including the user's own measures; `food` itself if the
    /// catalog no longer has it.
    public func refreshedFood(_ food: FoodRecord) -> FoodRecord {
        (try? foodRepository.food(id: food.id)) ?? food
    }

    /// This food's custom measures, oldest first (empty on a storage failure).
    public func customMeasures(for food: FoodRecord) -> [CustomMeasure] {
        (try? customMeasures.measures(for: food.id)) ?? []
    }

    @discardableResult
    public func addCustomMeasure(name: String, grams: Decimal, to food: FoodRecord) throws -> CustomMeasure {
        let existing = try customMeasures.measures(for: food.id).map(\.name) + food.servings.map(\.name)
        let cleaned = try CustomMeasureRules.validate(name: name, grams: grams, existingNames: existing)
        let measure = CustomMeasure(foodID: food.id, name: cleaned, grams: grams, createdAt: now().roundedToMilliseconds)
        do {
            try customMeasures.save(measure)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        return measure
    }

    public func deleteCustomMeasure(_ measure: CustomMeasure) throws {
        do {
            try customMeasures.delete(id: measure.id)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
    }

    public func setDisplayUnits(_ units: DisplayUnits) {
        guard units != displayUnits else { return }
        displayUnits = units
        onDisplayUnitsChanged?(units)
    }

    /// Everything the user can export, as JSON (ADR-017).
    public func exportData() throws -> Data {
        try UserDataExport(
            exportedAt: now(), meals: meals, templates: templates,
            favoriteFoodIDs: favoriteIDs, dailyGoal: dailyGoal
        ).jsonData()
    }

    // MARK: - Import (ADR-024)

    public var canImportData: Bool { importer != nil }

    /// Reads an export file and works out what importing it would add. Changes nothing.
    public func previewImport(_ data: Data) throws -> UserDataImportPlan {
        guard importer != nil else { throw UserDataImportError.unavailable }
        return try previewImport(try UserDataExport.parse(data))
    }

    /// Same, for an export already read and checked (the Settings screen does that off the main actor).
    public func previewImport(_ export: UserDataExport) throws -> UserDataImportPlan {
        guard importer != nil else { throw UserDataImportError.unavailable }
        return UserDataImportPlan(
            export: export,
            existingMealIDs: Set(meals.map(\.id)),
            existingTemplateIDs: Set(templates.map(\.id)),
            existingFavorites: Set(favoriteIDs),
            hasGoal: dailyGoal != DailyGoal()
        )
    }

    /// Adds the previewed data, all or nothing, then reloads everything the screens show.
    public func applyImport(_ plan: UserDataImportPlan) throws {
        guard let importer else { throw UserDataImportError.unavailable }
        do {
            try importer.apply(plan)
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        do {
            let loaded = try repository.loadMeals()
            meals = loaded.meals
            favoriteIDs = try memory.favoriteFoodIDs()
            templates = try memory.templates()
            dailyGoal = try goals.dailyGoal()
            storeError = Self.unreadableMessage(loaded.unreadable)
        } catch {
            storeError = error.localizedDescription
        }
        onDataChanged?(self)
    }

    /// Whether this store can erase everything (false when storage could not be opened).
    public var canEraseAllData: Bool { eraser != nil }

    /// Permanently deletes all of the user's data, all or nothing.
    public func eraseAllData() throws {
        guard let eraser else { throw UserDataEraseError.unavailable }
        do {
            try eraser.eraseAll()
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        meals = []
        favoriteIDs = []
        templates = []
        dailyGoal = DailyGoal()
        storeError = nil
        onDataChanged?(self)
    }

    public func saveDailyGoal(_ goal: DailyGoal) throws {
        try goal.validate()
        do {
            try goals.saveDailyGoal(goal)
            dailyGoal = try goals.dailyGoal()
        } catch {
            storeError = error.localizedDescription
            throw error
        }
        onDataChanged?(self)
    }

    public func preview(food: FoodRecord, amount: NutritionAmount) -> NutritionResult? {
        logger.preview(food: food, amount: amount)
    }

    /// Foods matching `query` (featured foods when empty). A catalog failure
    /// is surfaced in `storeError` and yields no results instead of crashing.
    public func searchFoods(_ query: String, limit: Int = 50) -> [FoodRecord] {
        do {
            return try foodRepository.search(query, limit: limit)
        } catch {
            storeError = error.localizedDescription
            return []
        }
    }

    // MARK: - Packaged foods (barcode / label)

    /// The food the user previously linked to `barcode`, if any.
    public func food(forBarcode barcode: GTIN) -> FoodRecord? {
        guard let userFoods = foodRepository as? any UserFoodRepository else { return nil }
        do {
            return try userFoods.food(forBarcode: barcode)
        } catch {
            storeError = error.localizedDescription
            return nil
        }
    }

    /// Saves a food created from a label (and links its barcode) so the next scan
    /// resolves offline. Throws if this store has no user-food storage.
    public func saveUserFood(_ food: FoodRecord, barcode: GTIN?) throws {
        guard let userFoods = foodRepository as? any UserFoodRepository else {
            throw MealLoggingError.userFoodsUnavailable
        }
        try userFoods.save(food, barcode: barcode)
    }

    // MARK: - Portion memory (ADR-013)

    /// The amount used the last time this food was logged, if it still fits the
    /// food (a serving that no longer exists is not offered).
    public func lastAmount(for food: FoodRecord) -> NutritionAmount? {
        guard let amount = meals.first(where: { $0.food.id == food.id })?.amount else { return nil }
        if case .servings(_, let servingID) = amount, !food.servings.contains(where: { $0.id == servingID }) {
            return nil
        }
        return amount
    }

    // MARK: - Recent and favorite foods

    /// Foods from recent meals, newest first, one entry per food, using each food's
    /// current record. Foods no longer in the catalog are left out.
    public func recentFoods(limit: Int = 8) -> [FoodRecord] {
        var seen = Set<FoodID>()
        var foods: [FoodRecord] = []
        for meal in meals where foods.count < limit && seen.insert(meal.food.id).inserted {
            if let food = currentFood(meal.food.id) { foods.append(food) }
        }
        return foods
    }

    /// Favorite foods (current records), most recently added first.
    public func favoriteFoods() -> [FoodRecord] {
        favoriteIDs.compactMap(currentFood)
    }

    public func isFavorite(_ id: FoodID) -> Bool {
        favoriteIDs.contains(id)
    }

    public func setFavorite(_ food: FoodRecord, _ isFavorite: Bool) {
        do {
            try memory.setFavorite(food.id, isFavorite, at: now())
            favoriteIDs = try memory.favoriteFoodIDs()
        } catch {
            storeError = error.localizedDescription
        }
    }

    // MARK: - Photo corrections (ADR-012)

    /// Remembers that the user confirmed `food` for a photo labelled `label`.
    /// Call only after the meal is saved (the user confirmed it).
    public func rememberPhotoChoice(label: String, food: FoodRecord) {
        do {
            try memory.recordChoice(LabelChoice(label: label, foodID: food.id, chosenAt: now()))
        } catch {
            storeError = error.localizedDescription
        }
    }

    /// Past photo choices for these labels, newest first (empty on failure).
    public func photoChoices(forLabels labels: Set<String>) -> [LabelChoice] {
        do {
            return try memory.choices(forLabels: labels)
        } catch {
            storeError = error.localizedDescription
            return []
        }
    }

    public func forgetPhotoChoices() throws {
        try memory.forgetChoices()
    }

    // MARK: - Meal templates

    /// Saves the foods and amounts of `meals` (oldest first) as a named template.
    @discardableResult
    public func saveTemplate(name: String, meals selected: [MealEntry]) throws -> MealTemplate {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw MealLoggingError.templateNameMissing }
        guard !selected.isEmpty else { throw MealLoggingError.templateEmpty }
        let items = selected.sorted { $0.createdAt < $1.createdAt }.map {
            MealTemplate.Item(foodID: $0.food.id, foodName: $0.food.name, amount: $0.amount)
        }
        let template = MealTemplate(name: name, items: items, createdAt: now().roundedToMilliseconds)
        try memory.saveTemplate(template)
        templates = try memory.templates()
        return template
    }

    public func deleteTemplate(_ template: MealTemplate) throws {
        try memory.deleteTemplate(id: template.id)
        templates = try memory.templates()
    }

    /// Total kilocalories of a template with today's food records; nil if a food
    /// is missing or an amount no longer fits the food.
    public func templateKilocalories(_ template: MealTemplate) -> Decimal? {
        var total = Decimal(0)
        for item in template.items {
            guard let food = currentFood(item.foodID),
                  let result = logger.preview(food: food, amount: item.amount) else { return nil }
            total += result.kilocalories
        }
        return total
    }

    /// Logs every item of `template` with each food's current record. All or
    /// nothing: if any food is missing or can't be calculated, nothing is logged.
    public func logTemplate(_ template: MealTemplate) throws {
        guard !template.items.isEmpty else { throw MealLoggingError.templateEmpty }
        var missing: [String] = []
        var planned: [(FoodRecord, NutritionAmount)] = []
        for item in template.items {
            guard let food = try foodRepository.food(id: item.foodID) else {
                missing.append(item.foodName)
                continue
            }
            planned.append((food, item.amount))
        }
        guard missing.isEmpty else { throw MealLoggingError.templateFoodsMissing(missing) }
        let entries = try planned.map { try logger.makeMeal(food: $0.0, amount: $0.1) }
        do {
            for entry in entries { try repository.add(entry) }
        } catch {
            refresh() // show whatever was saved before the failure
            storeError = error.localizedDescription
            throw error
        }
        refresh()
    }

    private func currentFood(_ id: FoodID) -> FoodRecord? {
        do {
            return try foodRepository.food(id: id)
        } catch {
            storeError = error.localizedDescription
            return nil
        }
    }

    /// Shown when some saved meals could not be read; the rest of the history is intact (ADR-025).
    public static func unreadableMessage(_ ids: [String]) -> String? {
        guard !ids.isEmpty else { return nil }
        let count = ids.count == 1 ? "1 saved meal" : "\(ids.count) saved meals"
        return "\(count) could not be read and \(ids.count == 1 ? "is" : "are") not shown. "
            + "The rest of your history is safe. (id: \(ids[0])\(ids.count > 1 ? ", …" : ""))"
    }

    /// Reloads meals from the repository. Clears `storeError` on success.
    public func refresh() {
        do {
            let loaded = try repository.loadMeals()
            meals = loaded.meals
            storeError = Self.unreadableMessage(loaded.unreadable)
        } catch {
            storeError = error.localizedDescription
        }
        onDataChanged?(self)
    }

    public func clearError() {
        storeError = nil
    }
}

public enum UserDataEraseError: Error, Equatable, LocalizedError {
    case unavailable
    public var errorDescription: String? {
        "Your data can't be erased because it isn't being saved on this device right now."
    }
}
