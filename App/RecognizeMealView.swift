import OSLog
import PhotosUI
import SwiftUI
import UIKit
import CVDomain
import CVLogFeature
import CVRecognition

/// Photo of a meal -> suggested foods from on-device image recognition. The user
/// picks the food and the amount; calories always come from the food database
/// (PRD: AI proposes, deterministic code calculates, the user confirms).
struct RecognizeMealView: View {
    /// A recognized label the user's choice can be remembered for (ADR-012).
    struct PhotoLabel {
        let id: String
        let displayName: String
    }

    /// The user picked a suggestion; `label` is what the photo looked like.
    let onFood: (FoodRecord, PhotoLabel?) -> Void
    /// The user will search instead; `label` is the photo's strongest specific
    /// label, so the food they then save can be remembered for it.
    let onSearchInstead: (PhotoLabel?) -> Void

    @Environment(MealStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Phase {
        case choose
        case reading(UIImage)
        case results(UIImage, [FoodSuggestion], vague: [String], topLabel: PhotoLabel?)
        case failed(String)
    }

    @State private var phase: Phase = .choose
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotos = false
    @State private var showCamera = false

    private let coordinator = RecognitionCoordinator(stages: Self.stages)

    private static var stages: [any RecognitionStage] {
        #if DEBUG && targetEnvironment(simulator)
        if let simulated = SimulatedRecognitionStage() { return [simulated] }
        #endif
        return [AppleImageClassifierStage()]
    }
    private static let log = Logger(subsystem: "com.plovark.calorievision", category: "recognition")
    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("What's on the plate?")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                showCamera = false
                if let image { Task { await recognize(image) } }
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .choose:
            List {
                Section {
                    if cameraAvailable {
                        Button { showCamera = true } label: { Label("Take a photo", systemImage: "camera") }
                    }
                    Button { showPhotos = true } label: { Label("Choose from Photos", systemImage: "photo.on.rectangle") }
                } footer: {
                    Text("Take the photo from above, with the whole plate in view. Recognition runs on this iPhone; nothing is uploaded.")
                }
            }
        case .reading(let image):
            VStack(spacing: 16) {
                photo(image)
                ProgressView("Looking at the photo…")
            }
            .padding()
            .frame(maxHeight: .infinity, alignment: .top)
        case .results(let image, let suggestions, let vague, let topLabel):
            results(image: image, suggestions: suggestions, vague: vague, topLabel: topLabel)
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't look at the photo", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Search instead") { dismiss() }
                Button("Try again") { phase = .choose; photoItem = nil }
            }
        }
    }

    private func results(image: UIImage, suggestions: [FoodSuggestion], vague: [String], topLabel: PhotoLabel?) -> some View {
        List {
            Section { photo(image).listRowInsets(EdgeInsets()) }
            if suggestions.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("No specific food recognised", systemImage: "fork.knife")
                    } description: {
                        Text(vague.isEmpty
                             ? "This photo didn't look like a food the app knows. Search for it instead."
                             : "It looks like \(vague.joined(separator: " or ")), but not which one. Search for it instead.")
                    }
                }
            } else {
                Section {
                    ForEach(suggestions) { suggestion in
                        Button {
                            dismiss()
                            onFood(suggestion.food, PhotoLabel(id: suggestion.label, displayName: suggestion.labelDisplayName))
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(suggestion.food.name)
                                Text(detail(for: suggestion))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Tap the food on your plate")
                } footer: {
                    Text("Suggestions come from on-device image recognition and can be wrong. You choose the food and the amount; calories come from the food database.")
                }
            }
            Section {
                Button("Not here — search instead") {
                    dismiss()
                    onSearchInstead(topLabel)
                }
                Button("Try another photo") { phase = .choose; photoItem = nil }
            }
        }
    }

    private func detail(for suggestion: FoodSuggestion) -> String {
        var parts = [suggestion.strength.rawValue, "looks like \(suggestion.labelDisplayName)"]
        if suggestion.rememberedCount > 0 {
            parts.append(suggestion.rememberedCount == 1 ? "you chose this before" : "you chose this \(suggestion.rememberedCount)×")
        }
        parts.append(store.displayUnits.energy(suggestion.food.kilocaloriesPer100g) + " per 100 g")
        return parts.joined(separator: " · ")
    }

    private func photo(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 220)
            .accessibilityLabel("Your meal photo")
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                phase = .failed("That photo couldn't be opened.")
                return
            }
            await recognize(image)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func recognize(_ image: UIImage) async {
        phase = .reading(image)
        guard let cgImage = image.cgImage else {
            phase = .failed("That photo couldn't be read.")
            return
        }
        let report = await coordinator.run(RecognitionInput(image: cgImage, orientation: image.cgOrientation))
        for outcome in report.outcomes {
            Self.log.info("stage \(outcome.stageID, privacy: .public): \(outcome.status.rawValue, privacy: .public), \(outcome.hypothesisCount) labels, \(outcome.duration, privacy: .public) \(outcome.errorDescription ?? "", privacy: .public)")
        }
        guard report.anyStageSucceeded else {
            phase = .failed("Photo recognition isn't working on this device right now. Search for the food instead.")
            return
        }
        do {
            let labels = Set(report.hypotheses.map(\.label))
            let resolved = try FoodSuggestionResolver.resolve(
                report, using: store.catalog, memory: store.photoChoices(forLabels: labels)
            )
            let top = report.hypotheses.first { FoodLabelMap.isSpecific($0.label) }.flatMap { hypothesis in
                FoodLabelMap.label(for: hypothesis.label).map { PhotoLabel(id: hypothesis.label, displayName: $0.displayName) }
            }
            phase = .results(image, resolved.suggestions, vague: resolved.recognizedButVague, topLabel: top)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
