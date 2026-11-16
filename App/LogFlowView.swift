import SwiftUI
import CVDomain
import CVLogFeature

struct LogFlowView: View {
    enum Route: Hashable {
        case amount(FoodRecord)
        case result(food: FoodRecord, amount: NutritionAmount)
    }

    @Environment(MealStore.self) private var store
    @State private var path: [Route] = []
    @State private var searchText = ""
    @State private var results: [FoodRecord] = []
    @State private var showSaved = false
    @State private var showScan = false
    @State private var showRecognize = false

    var body: some View {
        NavigationStack(path: $path) {
            List(results, id: \.id) { food in
                NavigationLink(value: Route.amount(food)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name)
                        Text(MealFormatting.kcal(food.kilocaloriesPer100g) + " kcal per 100 g")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .overlay {
                if results.isEmpty, !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Choose Food")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showRecognize = true
                    } label: {
                        Label("Photo of a meal", systemImage: "camera.viewfinder")
                    }
                    Button {
                        showScan = true
                    } label: {
                        Label("Scan a packet", systemImage: "barcode.viewfinder")
                    }
                }
            }
            .sheet(isPresented: $showScan) {
                ScanView { food in
                    path = [.amount(food)]
                }
            }
            .sheet(isPresented: $showRecognize) {
                RecognizeMealView { food in
                    path = [.amount(food)]
                }
            }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            .task(id: searchText) {
                results = store.searchFoods(searchText)
            }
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
