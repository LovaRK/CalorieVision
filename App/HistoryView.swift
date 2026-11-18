import SwiftUI
import CVDomain
import CVLogFeature

struct HistoryView: View {
    @Environment(MealStore.self) private var store
    @State private var alert: (title: String, message: String)?
    @State private var selecting = false
    @State private var selection = Set<UUID>()
    @State private var askTemplateName = false
    @State private var templateName = ""
    @State private var confirmForget = false
    @State private var editingMeal: MealEntry?
    @State private var deletingMeal: MealEntry?

    var body: some View {
        NavigationStack {
            List(store.meals, selection: $selection) { meal in
                HStack {
                    VStack(alignment: .leading) {
                        Text(meal.food.name)
                        let amount = MealFormatting.amount(meal.amount, food: meal.food, units: store.displayUnits)
                        let energy = store.displayUnits.energy(meal.result.kilocalories)
                        Text("\(amount) · \(energy)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Text(MealFormatting.time(meal.createdAt))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    if !selecting {
                        Button("Relog") {
                            do {
                                try store.relog(meal)
                            } catch {
                                alert = ("Could not relog", error.localizedDescription)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Edit") { editingMeal = meal }.tint(.blue)
                    Button("Delete", role: .destructive) { deletingMeal = meal }
                }
            }
            #if !os(macOS)
            .environment(\.editMode, .constant(selecting ? .active : .inactive))
            #endif
            .overlay {
                if store.meals.isEmpty {
                    ContentUnavailableView("No meals yet", systemImage: "fork.knife",
                                           description: Text("Meals you log appear here."))
                }
            }
            .navigationTitle(selecting ? "Choose meals" : "History")
            .toolbar { toolbar }
            .alert("Name this template", isPresented: $askTemplateName) {
                TextField("e.g. Usual breakfast", text: $templateName)
                Button("Save") { saveTemplate() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\(selection.count) \(selection.count == 1 ? "meal" : "meals"). "
                     + "Logging the template later uses the same amounts and today's food data.")
            }
            .confirmationDialog("Forget photo choices?", isPresented: $confirmForget, titleVisibility: .visible) {
                Button("Forget photo choices", role: .destructive) { forgetPhotoChoices() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Photo suggestions will stop putting the foods you picked before first. "
                     + "Your meals, favorites and templates are kept.")
            }
            .alert(alert?.title ?? "", isPresented: .init(
                get: { alert != nil },
                set: { if !$0 { alert = nil } }
            )) {
                Button("OK", role: .cancel) { alert = nil }
            } message: {
                Text(alert?.message ?? "")
            }
            .sheet(item: $editingMeal) { EditMealView(meal: $0) }
            .confirmationDialog("Delete this meal?", isPresented: .init(get: { deletingMeal != nil }, set: { if !$0 { deletingMeal = nil } }), titleVisibility: .visible, presenting: deletingMeal) { meal in
                Button("Delete meal", role: .destructive) {
                    do { try store.delete(meal) } catch { alert = ("Couldn't delete meal", error.localizedDescription) }
                    deletingMeal = nil
                }
                Button("Cancel", role: .cancel) { deletingMeal = nil }
            } message: { _ in Text("This cannot be undone.") }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if selecting {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { endSelection() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save as template") {
                    templateName = ""
                    askTemplateName = true
                }
                .disabled(selection.isEmpty)
            }
        } else {
            #if os(macOS)
            ToolbarItem { moreMenu }
            #else
            ToolbarItem(placement: .topBarTrailing) { moreMenu }
            #endif
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Save meals as a template", systemImage: "square.stack") { selecting = true }
                .disabled(store.meals.isEmpty)
            Button("Forget photo choices", systemImage: "camera.badge.ellipsis", role: .destructive) {
                confirmForget = true
            }
        } label: {
            Label("More", systemImage: "ellipsis.circle")
        }
    }

    private func saveTemplate() {
        let meals = store.meals.filter { selection.contains($0.id) }
        do {
            let template = try store.saveTemplate(name: templateName, meals: meals)
            endSelection()
            alert = ("Template saved", "“\(template.name)” is at the top of the Log screen.")
        } catch {
            alert = ("Couldn't save the template", error.localizedDescription)
        }
    }

    private func forgetPhotoChoices() {
        do {
            try store.forgetPhotoChoices()
            alert = ("Photo choices forgotten", "Suggestions now come from photo recognition alone.")
        } catch {
            alert = ("Couldn't forget photo choices", error.localizedDescription)
        }
    }

    private func endSelection() {
        selecting = false
        selection.removeAll()
    }
}
