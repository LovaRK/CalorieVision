import Foundation
import Vision

/// Recognition stage using Apple's built-in on-device image classifier (Vision
/// `ClassifyImageRequest`, 1,303 labels). Free, offline, no model download; a
/// general-purpose model, so it suggests food *types* (curry, naan, rice), not
/// specific dishes. A food-specific Core ML model can be added as another stage.
public struct AppleImageClassifierStage: RecognitionStage {
    public static let stageID = "apple-vision-classify-image"

    public let id = Self.stageID
    public let latencyBudget: Duration
    /// Classifier labels below this confidence are ignored.
    public let minimumConfidence: Double
    /// At most this many food labels are returned.
    public let maximumLabels: Int

    public init(latencyBudget: Duration = .seconds(2), minimumConfidence: Double = 0.05, maximumLabels: Int = 5) {
        self.latencyBudget = latencyBudget
        self.minimumConfidence = minimumConfidence
        self.maximumLabels = maximumLabels
    }

    public func recognize(_ input: RecognitionInput) async throws -> [RecognitionHypothesis] {
        let request = ClassifyImageRequest()
        let observations = try await request.perform(on: input.image, orientation: input.orientation)
        let version = "ClassifyImageRequest/\(request.revision)"
        return Self.foodHypotheses(
            from: observations.map { ($0.identifier, Double($0.confidence)) },
            minimumConfidence: minimumConfidence, maximumLabels: maximumLabels, modelVersion: version
        )
    }

    /// Keeps allow-listed food labels above the threshold, best first.
    static func foodHypotheses(
        from classifications: [(identifier: String, confidence: Double)],
        minimumConfidence: Double, maximumLabels: Int, modelVersion: String
    ) -> [RecognitionHypothesis] {
        classifications
            .filter { $0.confidence >= minimumConfidence && FoodLabelMap.label(for: $0.identifier) != nil }
            .sorted { $0.confidence > $1.confidence }
            .prefix(maximumLabels)
            .map { RecognitionHypothesis(label: $0.identifier, confidence: $0.confidence,
                                         stageID: stageID, modelVersion: modelVersion) }
    }
}
