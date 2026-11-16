import SwiftUI
import CVLogFeature

@main
struct CalorieVisionApp: App {
    @State private var store = AppComposition.shared.store
    @State private var health = AppComposition.shared.health

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(health)
                .task { await health.sync(store: store) }
        }
    }
}
