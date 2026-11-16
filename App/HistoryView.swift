import SwiftUI
import CVLogFeature

struct HistoryView: View {
    @Environment(MealStore.self) private var store
    @State private var relogErrorMessage: String?

    var body: some View {
        NavigationStack {
            List(store.meals) { meal in
                HStack {
                    VStack(alignment: .leading) {
                        Text(meal.food.name)
                        Text(
                            MealFormatting.amount(meal.amount, food: meal.food)
                                + " · " + MealFormatting.kcal(meal.result.kilocalories) + " kcal"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Text(MealFormatting.time(meal.createdAt))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Button("Relog") {
                        do {
                            try store.relog(meal)
                        } catch {
                            relogErrorMessage = error.localizedDescription
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .navigationTitle("History")
            .alert("Could not relog", isPresented: .init(
                get: { relogErrorMessage != nil },
                set: { if !$0 { relogErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { relogErrorMessage = nil }
            } message: {
                Text(relogErrorMessage ?? "")
            }
        }
    }
}
