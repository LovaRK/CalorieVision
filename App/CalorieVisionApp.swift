import SwiftUI
import CVDomain
import CVLogFeature
import CVPersistence

@main
struct CalorieVisionApp: App {
    @State private var store: MealStore
    @State private var health: HealthKitSync

    init() {
        // Composition root.
        // - Meals: SQLite in Application Support; if it cannot be opened, logging
        //   still works in memory and the user is told history won't be kept.
        // - Foods: the bundled, read-only USDA reference database; if it is
        //   missing or unreadable, the picker is empty and the user is told why.
        // - Your foods (scanned labels), barcode links, photo choices, favorites and
        //   templates share the meals database.
        var problems: [String] = []

        let mealRepository: MealRepository
        let userFoods: UserFoodRepository
        let memory: PersonalMemoryRepository
        let goals: DailyGoalRepository
        var eraser: UserDataEraser?
        do {
            let dbURL = URL.applicationSupportDirectory
                .appending(path: "CalorieVision", directoryHint: .isDirectory)
                .appending(path: "meals.sqlite", directoryHint: .notDirectory)
            let database = try UserDatabase(path: dbURL.path(percentEncoded: false))
            mealRepository = SQLiteMealRepository(database: database)
            userFoods = SQLiteUserFoodRepository(database: database)
            memory = SQLitePersonalMemoryRepository(database: database)
            goals = SQLiteDailyGoalRepository(database: database)
            eraser = SQLiteUserDataEraser(database: database)
        } catch {
            mealRepository = InMemoryMealRepository()
            userFoods = InMemoryUserFoodRepository()
            memory = InMemoryPersonalMemoryRepository()
            goals = InMemoryDailyGoalRepository()
            problems.append("Meal history can't be saved on this device right now "
                + "(\(error.localizedDescription)). Meals you log will be lost when the app closes.")
        }

        let referenceFoods: FoodRepository
        do {
            guard let url = Bundle.main.url(forResource: "nutrition", withExtension: "sqlite") else {
                throw CocoaError(.fileNoSuchFile)
            }
            referenceFoods = try SQLiteFoodRepository(path: url.path(percentEncoded: false))
        } catch {
            referenceFoods = InMemoryFoodRepository(foods: [])
            problems.append("The food database could not be loaded (\(error.localizedDescription)).")
        }

        let unitsKey = "display.units"
        let savedUnits = UserDefaults.standard.data(forKey: unitsKey)
            .flatMap { try? JSONDecoder().decode(DisplayUnits.self, from: $0) } ?? .standard

        let store = MealStore(
            repository: mealRepository,
            foodRepository: CombinedFoodRepository(user: userFoods, reference: referenceFoods),
            memory: memory,
            goals: goals,
            eraser: eraser,
            displayUnits: savedUnits
        )
        store.onDisplayUnitsChanged = { units in
            if let data = try? JSONEncoder().encode(units) { UserDefaults.standard.set(data, forKey: unitsKey) }
        }
        if !problems.isEmpty {
            store.reportPersistenceFailure(problems.joined(separator: " "))
        }
        // Publish to the widget and Apple Health after every change. Neither can affect saving.
        let healthSync = HealthKitSync()
        store.onDataChanged = { store in
            WidgetPublisher.publish(store.widgetSnapshot())
            Task { await healthSync.sync(store: store) }
        }
        WidgetPublisher.publish(store.widgetSnapshot())
        _store = State(initialValue: store)
        _health = State(initialValue: healthSync)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(health)
                .task { await health.sync(store: store) }
        }
    }
}
