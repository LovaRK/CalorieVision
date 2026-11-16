import SwiftUI
import CVDomain
import CVLogFeature

@main
struct CalorieVisionApp: App {
    @State private var store = MealStore(
        foodRepository: InMemoryFoodRepository(foods: FoodCatalog.foods)
    )

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
