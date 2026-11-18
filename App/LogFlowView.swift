import SwiftUI
import CVDomain
import CVLogFeature

struct LogFlowView: View {
    enum Route: Hashable {
        case amount(FoodRecord)
        case result(food: FoodRecord, amount: NutritionAmount)
    }

    /// The photo the user is logging a food for. The food they save is remembered
    /// for that photo's label (ADR-012). Expires so an unrelated later meal isn't
    /// attributed to an old photo.
    struct PhotoContext {
        static let lifetime: TimeInterval = 15 * 60
        let label: String
        let labelDisplayName: String
        let startedAt: Date
        var isFresh: Bool { Date().timeIntervalSince(startedAt) < Self.lifetime }
    }

    @Environment(MealStore.self) private var store
    @State private var path: [Route] = []
    @State private var searchText = ""
    @State private var results: [FoodRecord] = []
    @State private var showSaved = false
    @State private var showScan = false
    @State private var showRecognize = false
    @State private var photoContext: PhotoContext?
    @State private var templateToLog: MealTemplate?
    @State private var errorMessage: String?

    private var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let photoContext, photoContext.isFresh, path.isEmpty {
                    Section {
                        PhotoContextRow(context: photoContext) { self.photoContext = nil }
                    }
                }
                if !isSearching {
                    if !store.templates.isEmpty {
                        Section("Templates") {
                            ForEach(store.templates) { template in
                                Button { templateToLog = template } label: { TemplateRow(template: template) }
                                    .buttonStyle(.plain)
                                    .swipeActions {
                                        Button("Delete", role: .destructive) { delete(template) }
                                    }
                            }
                        }
                    }
                    let favorites = store.favoriteFoods()
                    if !favorites.isEmpty {
                        Section("Favorites") { foodRows(favorites) }
                    }
                    let recents = store.recentFoods()
                    if !recents.isEmpty {
                        Section("Recent") { foodRows(recents) }
                    }
                    if favorites.isEmpty && recents.isEmpty && store.templates.isEmpty {
                        Section { foodRows(results) }
                    } else {
                        Section("Common foods") { foodRows(results) }
                    }
                } else {
                    foodRows(results)
                }
            }
            .overlay {
                if results.isEmpty, isSearching {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Choose Food")
            .toolbar {
                #if os(macOS)
                ToolbarItem {
                    Button {
                        photoContext = nil
                        showRecognize = true
                    } label: {
                        Label("Photo of a meal", systemImage: "camera.viewfinder")
                    }
                }
                ToolbarItem {
                    Button {
                        photoContext = nil
                        showScan = true
                    } label: {
                        Label("Scan a packet", systemImage: "barcode.viewfinder")
                    }
                }
                #else
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        photoContext = nil
                        showRecognize = true
                    } label: {
                        Label("Photo of a meal", systemImage: "camera.viewfinder")
                    }
                    Button {
                        photoContext = nil
                        showScan = true
                    } label: {
                        Label("Scan a packet", systemImage: "barcode.viewfinder")
                    }
                }
                #endif
            }
            .sheet(isPresented: $showScan) {
                ScanView { food in
                    path = [.amount(food)]
                }
            }
            .sheet(isPresented: $showRecognize) {
                RecognizeMealView(
                    onFood: { food, label in
                        photoContext = label.map { PhotoContext(label: $0.id, labelDisplayName: $0.displayName, startedAt: Date()) }
                        path = [.amount(food)]
                    },
                    onSearchInstead: { label in
                        photoContext = label.map { PhotoContext(label: $0.id, labelDisplayName: $0.displayName, startedAt: Date()) }
                    }
                )
            }
            #if os(macOS)
            .searchable(text: $searchText, prompt: "Search foods")
            #else
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            #endif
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
                        if let photoContext, photoContext.isFresh {
                            store.rememberPhotoChoice(label: photoContext.label, food: food)
                        }
                        photoContext = nil
                        path.removeAll()
                        flashSaved()
                    }
                }
            }
            .confirmationDialog(
                templateToLog.map { "Log \($0.name)?" } ?? "",
                isPresented: .init(get: { templateToLog != nil }, set: { if !$0 { templateToLog = nil } }),
                titleVisibility: .visible,
                presenting: templateToLog
            ) { template in
                Button("Log \(template.items.count) \(template.items.count == 1 ? "item" : "items")") { log(template) }
                Button("Cancel", role: .cancel) {}
            } message: { template in
                Text(templateSummary(template))
            }
            .alert("Couldn't do that", isPresented: .init(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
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

    @ViewBuilder
    private func foodRows(_ foods: [FoodRecord]) -> some View {
        ForEach(foods, id: \.id) { food in
            NavigationLink(value: Route.amount(food)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name)
                    Text(store.displayUnits.energy(food.kilocaloriesPer100g) + " per 100 g")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func templateSummary(_ template: MealTemplate) -> String {
        let foods = template.items.map(\.foodName).joined(separator: ", ")
        guard let kcal = store.templateKilocalories(template) else {
            return foods + "\nSome foods are no longer in the food database."
        }
        let energy = store.displayUnits.energy(kcal)
        return "\(foods)\n\(energy) with today's food data"
    }

    private func log(_ template: MealTemplate) {
        do {
            try store.logTemplate(template)
            flashSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ template: MealTemplate) {
        do {
            try store.deleteTemplate(template)
        } catch {
            errorMessage = error.localizedDescription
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

private struct PhotoContextRow: View {
    let context: LogFlowView.PhotoContext
    let onCancel: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "camera.viewfinder")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("Finding the food from your photo (it looked like \(context.labelDisplayName)). "
                 + "The food you save will be suggested first next time.")
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Don't remember", systemImage: "xmark", action: onCancel)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TemplateRow: View {
    @Environment(MealStore.self) private var store
    let template: MealTemplate

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(template.name)
                Text(template.items.map(\.foodName).joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if let kcal = store.templateKilocalories(template) {
                Text(store.displayUnits.energy(kcal))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}
