import SwiftUI
import CVDomain
import CVLogFeature
import CVPersistence

@main
struct CalorieVisionApp: App {
    @State private var store: MealStore

    init() {
        // Composition root.
        // - Meals: SQLite in Application Support; if it cannot be opened, logging
        //   still works in memory and the user is told history won't be kept.
        // - Foods: the bundled, read-only USDA reference database; if it is
        //   missing or unreadable, the picker is empty and the user is told why.
        var problems: [String] = []

        let mealRepository: MealRepository
        do {
            let dbURL = URL.applicationSupportDirectory
                .appending(path: "CalorieVision", directoryHint: .isDirectory)
                .appending(path: "meals.sqlite", directoryHint: .notDirectory)
            mealRepository = try SQLiteMealRepository(path: dbURL.path(percentEncoded: false))
        } catch {
            mealRepository = InMemoryMealRepository()
            problems.append("Meal history can't be saved on this device right now "
                + "(\(error.localizedDescription)). Meals you log will be lost when the app closes.")
        }

        let foodRepository: FoodRepository
        do {
            guard let url = Bundle.main.url(forResource: "nutrition", withExtension: "sqlite") else {
                throw CocoaError(.fileNoSuchFile)
            }
            foodRepository = try SQLiteFoodRepository(path: url.path(percentEncoded: false))
        } catch {
            foodRepository = InMemoryFoodRepository(foods: [])
            problems.append("The food database could not be loaded (\(error.localizedDescription)).")
        }

        let store = MealStore(repository: mealRepository, foodRepository: foodRepository)
        if !problems.isEmpty {
            store.reportPersistenceFailure(problems.joined(separator: " "))
        }
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
