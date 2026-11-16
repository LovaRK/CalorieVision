import CoreGraphics
import Foundation
import ImageIO

/// One photo to recognize.
public struct RecognitionInput: @unchecked Sendable {
    public let image: CGImage
    public let orientation: CGImagePropertyOrientation

    public init(image: CGImage, orientation: CGImagePropertyOrientation = .up) {
        self.image = image
        self.orientation = orientation
    }
}

/// A stage's guess. A hypothesis is never a meal entry: only a food the user picks
/// and confirms reaches the nutrition calculator (PRD §11 rule).
public struct RecognitionHypothesis: Sendable, Equatable {
    /// Stable label id from the stage's vocabulary (e.g. "curry").
    public var label: String
    /// 0...1, as reported by the stage (not calibrated across stages).
    public var confidence: Double
    /// Which stage produced it (provenance).
    public var stageID: String
    /// Which model/version inside that stage produced it (provenance).
    public var modelVersion: String

    public init(label: String, confidence: Double, stageID: String, modelVersion: String) {
        self.label = label
        self.confidence = confidence
        self.stageID = stageID
        self.modelVersion = modelVersion
    }
}

/// One step of the recognition cascade (PRD §11.1). Stages may decline by returning [].
public protocol RecognitionStage: Sendable {
    var id: String { get }
    /// Upper bound before the coordinator gives up on this stage.
    var latencyBudget: Duration { get }
    func recognize(_ input: RecognitionInput) async throws -> [RecognitionHypothesis]
}

/// What happened to one stage in a run (PRD §11.3 state machine end states).
public struct StageOutcome: Sendable, Equatable {
    public enum Status: String, Sendable, Equatable {
        case success, timeout, cancelled, failure
    }

    public var stageID: String
    public var status: Status
    public var hypothesisCount: Int
    public var duration: Duration
    public var errorDescription: String?
}

/// The merged result of a run.
public struct RecognitionReport: Sendable, Equatable {
    /// Best first; one entry per label (highest confidence kept).
    public var hypotheses: [RecognitionHypothesis]
    public var outcomes: [StageOutcome]

    /// True when at least one stage actually looked at the photo. When false, an
    /// empty result means "recognition didn't run", not "this isn't food".
    public var anyStageSucceeded: Bool { outcomes.contains { $0.status == .success } }
}

/// Runs stages in order, each under its latency budget. A failing or slow stage is
/// recorded and skipped; it never blocks the rest or the manual path.
public struct RecognitionCoordinator: Sendable {
    public let stages: [any RecognitionStage]

    public init(stages: [any RecognitionStage]) {
        self.stages = stages
    }

    public func run(_ input: RecognitionInput) async -> RecognitionReport {
        var merged: [String: RecognitionHypothesis] = [:]
        var order: [String] = []
        var outcomes: [StageOutcome] = []
        let clock = ContinuousClock()

        for stage in stages {
            if Task.isCancelled {
                outcomes.append(StageOutcome(stageID: stage.id, status: .cancelled, hypothesisCount: 0, duration: .zero))
                continue
            }
            let start = clock.now
            do {
                let hypotheses = try await Self.withBudget(stage.latencyBudget) {
                    try await stage.recognize(input)
                }
                for hypothesis in hypotheses {
                    if let existing = merged[hypothesis.label] {
                        if hypothesis.confidence > existing.confidence { merged[hypothesis.label] = hypothesis }
                    } else {
                        merged[hypothesis.label] = hypothesis
                        order.append(hypothesis.label)
                    }
                }
                outcomes.append(StageOutcome(stageID: stage.id, status: .success,
                                             hypothesisCount: hypotheses.count, duration: clock.now - start))
            } catch is StageTimeout {
                outcomes.append(StageOutcome(stageID: stage.id, status: .timeout, hypothesisCount: 0,
                                             duration: clock.now - start))
            } catch is CancellationError {
                outcomes.append(StageOutcome(stageID: stage.id, status: .cancelled, hypothesisCount: 0,
                                             duration: clock.now - start))
            } catch {
                outcomes.append(StageOutcome(stageID: stage.id, status: .failure, hypothesisCount: 0,
                                             duration: clock.now - start, errorDescription: String(describing: error)))
            }
        }

        let ranked = order.enumerated().compactMap { index, label in merged[label].map { (index, $0) } }
            .sorted { lhs, rhs in
                lhs.1.confidence != rhs.1.confidence ? lhs.1.confidence > rhs.1.confidence : lhs.0 < rhs.0
            }
            .map(\.1)
        return RecognitionReport(hypotheses: ranked, outcomes: outcomes)
    }

    struct StageTimeout: Error {}

    /// Returns the operation's result, or throws `StageTimeout` after `budget`.
    static func withBudget<T: Sendable>(
        _ budget: Duration, _ operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: budget)
                throw StageTimeout()
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw StageTimeout() }
            return first
        }
    }
}
