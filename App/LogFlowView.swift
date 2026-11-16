import SwiftUI
import CVDomain

struct LogFlowView: View {
    enum Route: Hashable {
        case amount(FoodRecord)
        case result(food: FoodRecord, amount: NutritionAmount)
    }

    @State private var path: [Route] = []
    @State private var searchText = ""
    @State private var showSaved = false

    private var filteredFoods: [FoodRecord] {
        guard !searchText.isEmpty else { return FoodCatalog.foods }
        return FoodCatalog.foods.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List(filteredFoods, id: \.id) { food in
                NavigationLink(value: Route.amount(food)) {
                    Text(food.name)
                }
            }
            .navigationTitle("Choose Food")
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .amount(let food):
                    AmountEntryView(food: food) { amount in
                        path.append(.result(food: food, amount: amount))
                    }
                case .result(let food, let amount):
                    NutritionResultView(food: food, amount: amount) {
                        path.removeAll()
                        flashSaved()
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if showSaved {
                    Text("Saved")
                        .font(.headline)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 24)
                }
            }
        }
    }

    private func flashSaved() {
        showSaved = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            showSaved = false
        }
    }
}
