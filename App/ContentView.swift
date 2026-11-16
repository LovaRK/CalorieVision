import SwiftUI
import CVLogFeature

struct ContentView: View {
    @Environment(MealStore.self) private var store
    @AppStorage("onboarding.completed") private var onboardingCompleted = false

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "chart.bar.fill") }
            LogFlowView()
                .tabItem { Label("Log", systemImage: "plus.circle") }
            HistoryView()
                .tabItem { Label("History", systemImage: "clock") }
        }
        .fullScreenCover(isPresented: Binding(get: { !onboardingCompleted }, set: { _ in })) {
            OnboardingView { onboardingCompleted = true }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let message = store.storeError {
                StorageWarningBanner(message: message) { store.clearError() }
            }
        }
    }
}

/// One-line warning shown when meals can't be saved or loaded.
private struct StorageWarningBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(message)
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Dismiss", systemImage: "xmark", action: onDismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.thinMaterial)
        .accessibilityElement(children: .combine)
    }
}
