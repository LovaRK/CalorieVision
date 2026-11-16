import AppIntents
import CVLogFeature

/// "How many calories have I had today?" Read-only.
struct TodayCaloriesIntent: AppIntent {
    static let title: LocalizedStringResource = "Calories today"
    static let description = IntentDescription("Says how many calories you have logged today.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let text = AppComposition.shared.store.spokenTodaySummary()
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}

/// "Log my last meal again." Always asks first: a voice command must not add calories silently.
struct LogLastMealAgainIntent: AppIntent {
    static let title: LocalizedStringResource = "Log last meal again"
    static let description = IntentDescription("Logs your most recent meal again, after you confirm.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = AppComposition.shared.store
        guard let meal = store.lastMeal else {
            return .result(dialog: IntentDialog(stringLiteral: SpokenSummary.nothingToLog))
        }
        try await requestConfirmation(
            actionName: .add,
            dialog: IntentDialog(stringLiteral: SpokenSummary.confirmLogAgain(meal))
        )
        try store.relog(meal)
        return .result(dialog: IntentDialog(stringLiteral: SpokenSummary.loggedAgain(meal)))
    }
}

struct CalorieVisionShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TodayCaloriesIntent(),
            phrases: ["Calories today in \(.applicationName)", "How many calories today in \(.applicationName)"],
            shortTitle: "Calories today",
            systemImageName: "flame"
        )
        AppShortcut(
            intent: LogLastMealAgainIntent(),
            phrases: ["Log my last meal again in \(.applicationName)", "Repeat my last meal in \(.applicationName)"],
            shortTitle: "Log last meal again",
            systemImageName: "arrow.clockwise"
        )
    }
}
