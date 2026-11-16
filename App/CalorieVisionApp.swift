import SwiftUI
import CVDomain
import CVLogFeature
import CVPersistence

@main
struct CalorieVisionApp: App {
    @State private var store: MealStore

    init() {
        // Composition root: SQLite is the real store; if it cannot be opened,
        // logging still works in memory and the user is told history won't be kept.
        let repository: MealRepository
        var openFailure: String?
        do {
            let dbURL = URL.applicationSupportDirectory
                .appending(path: "CalorieVision", directoryHint: .isDirectory)
                .appending(path: "meals.sqlite", directoryHint: .notDirectory)
            repository = try SQLiteMealRepository(path: dbURL.path(percentEncoded: false))
        } catch {
            repository = InMemoryMealRepository()
            openFailure = "Meal history can't be saved on this device right now "
                + "(\(error.localizedDescription)). Meals you log will be lost when the app closes."
        }

        let store = MealStore(
            repository: repository,
            foodRepository: InMemoryFoodRepository(foods: FoodCatalog.foods)
        )
        if let openFailure {
            store.reportPersistenceFailure(openFailure)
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
