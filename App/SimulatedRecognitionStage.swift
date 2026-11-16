#if DEBUG && targetEnvironment(simulator)
import Foundation
import CVRecognition

/// Simulator-only stand-in for UI testing. Apple's image classifier can't run in the
/// iOS Simulator ("Failed to create espresso context"), so when the app is launched
/// with CV_SIMULATED_LABELS="soup=0.76,curry=0.03" this stage returns those labels
/// instead (e.g. what the real classifier returned for the same photo on a Mac).
/// Never compiled into device or release builds.
struct SimulatedRecognitionStage: RecognitionStage {
    let id = "simulated-labels"
    let latencyBudget: Duration = .seconds(1)
    let labels: [(String, Double)]

    init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
        guard let spec = environment["CV_SIMULATED_LABELS"] else { return nil }
        labels = spec.split(separator: ",").compactMap { pair in
            let parts = pair.split(separator: "=")
            guard parts.count == 2, let confidence = Double(parts[1]) else { return nil }
            return (String(parts[0]).trimmingCharacters(in: .whitespaces), confidence)
        }
    }

    func recognize(_ input: RecognitionInput) async throws -> [RecognitionHypothesis] {
        labels.map { RecognitionHypothesis(label: $0.0, confidence: $0.1, stageID: id, modelVersion: "simulated") }
    }
}
#endif
