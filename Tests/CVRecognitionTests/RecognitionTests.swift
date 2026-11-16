import CoreGraphics
import Foundation
import Testing
import Vision
import CVDomain
import CVLogFeature
@testable import CVRecognition

// MARK: - Fakes

private struct FakeStage: RecognitionStage {
    var id: String
    var latencyBudget: Duration = .seconds(1)
    var delay: Duration = .zero
    var result: Result<[(String, Double)], TestError>

    struct TestError: Error {}

    func recognize(_ input: RecognitionInput) async throws -> [RecognitionHypothesis] {
        if delay > .zero { try await Task.sleep(for: delay) }
        return try result.get().map { RecognitionHypothesis(label: $0.0, confidence: $0.1, stageID: id, modelVersion: "fake/1") }
    }
}

private func blankImage(width: Int = 64, height: Int = 64) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}

// MARK: - Coordinator

struct RecognitionCoordinatorTests {
    let input = RecognitionInput(image: blankImage())

    @Test func mergesStagesKeepingHighestConfidencePerLabelBestFirst() async {
        let coordinator = RecognitionCoordinator(stages: [
            FakeStage(id: "a", result: .success([("curry", 0.4), ("rice", 0.3)])),
            FakeStage(id: "b", result: .success([("rice", 0.7), ("naan", 0.2)])),
        ])
        let report = await coordinator.run(input)
        #expect(report.hypotheses.map(\.label) == ["rice", "curry", "naan"])
        #expect(report.hypotheses[0].stageID == "b") // provenance of the winning guess
        #expect(report.outcomes.map(\.status) == [.success, .success])
    }

    @Test func failingStageIsRecordedAndOthersStillRun() async {
        let coordinator = RecognitionCoordinator(stages: [
            FakeStage(id: "broken", result: .failure(.init())),
            FakeStage(id: "ok", result: .success([("naan", 0.9)])),
        ])
        let report = await coordinator.run(input)
        #expect(report.hypotheses.map(\.label) == ["naan"])
        #expect(report.outcomes.map(\.status) == [.failure, .success])
        #expect(report.outcomes[0].errorDescription != nil)
        #expect(report.anyStageSucceeded)
    }

    /// "Recognition didn't run" must be distinguishable from "not food".
    @Test func allStagesFailingIsReportedAsNotRun() async {
        let coordinator = RecognitionCoordinator(stages: [FakeStage(id: "broken", result: .failure(.init()))])
        let report = await coordinator.run(input)
        #expect(report.hypotheses.isEmpty)
        #expect(!report.anyStageSucceeded)
    }

    @Test func slowStageTimesOutWithoutBlocking() async {
        let coordinator = RecognitionCoordinator(stages: [
            FakeStage(id: "slow", latencyBudget: .milliseconds(50), delay: .seconds(5), result: .success([("curry", 0.9)])),
            FakeStage(id: "fast", result: .success([("rice", 0.5)])),
        ])
        let clock = ContinuousClock()
        let start = clock.now
        let report = await coordinator.run(input)
        #expect(clock.now - start < .seconds(2))
        #expect(report.outcomes.map(\.status) == [.timeout, .success])
        #expect(report.hypotheses.map(\.label) == ["rice"])
    }

    @Test func equalConfidenceKeepsStageOrder() async {
        let coordinator = RecognitionCoordinator(stages: [
            FakeStage(id: "a", result: .success([("naan", 0.5), ("rice", 0.5)])),
        ])
        #expect(await coordinator.run(input).hypotheses.map(\.label) == ["naan", "rice"])
    }

    @Test func noStagesMeansNoHypotheses() async {
        let report = await RecognitionCoordinator(stages: []).run(input)
        #expect(report.hypotheses.isEmpty && report.outcomes.isEmpty)
    }
}

// MARK: - Classifier stage and label map

struct AppleClassifierStageTests {
    @Test func keepsOnlyAllowListedFoodAboveThresholdBestFirst() {
        let hypotheses = AppleImageClassifierStage.foodHypotheses(
            from: [("dishwasher", 0.9), ("curry", 0.3), ("angelfish", 0.8), ("rice", 0.6), ("naan", 0.02), ("food", 0.5)],
            minimumConfidence: 0.05, maximumLabels: 5, modelVersion: "v"
        )
        #expect(hypotheses.map(\.label) == ["rice", "food", "curry"])
        #expect(hypotheses.allSatisfy { $0.stageID == AppleImageClassifierStage.stageID })
    }

    @Test func respectsMaximumLabels() {
        let hypotheses = AppleImageClassifierStage.foodHypotheses(
            from: [("rice", 0.5), ("curry", 0.4), ("naan", 0.3)], minimumConfidence: 0, maximumLabels: 2, modelVersion: "v"
        )
        #expect(hypotheses.count == 2)
    }

    /// Guards against typos and OS vocabulary changes: every mapped label must be a
    /// label Apple's classifier can actually return on this OS.
    @Test func everyMappedLabelExistsInAppleClassifierVocabulary() throws {
        let supported = Set(ClassifyImageRequest().supportedIdentifiers)
        let missing = FoodLabelMap.knownIdentifiers.subtracting(supported)
        #expect(missing.isEmpty, "not in Apple's vocabulary: \(missing.sorted())")
    }

    @Test func nonFoodLabelsAreNotMapped() {
        for id in ["angelfish", "dishwasher", "teapot", "fishbowl", "peacock", "rice_field", "coffee_bean"] {
            #expect(FoodLabelMap.label(for: id) == nil, "\(id)")
        }
    }

    /// PRD §19 budget: basic recognition P95 < 2 s. Measured after a warm-up run.
    @Test func realClassifierRunsWithinLatencyBudgetAndIgnoresNonFood() async throws {
        let stage = AppleImageClassifierStage()
        let input = RecognitionInput(image: blankImage(width: 640, height: 480))
        _ = try await stage.recognize(input) // warm-up (model load)
        let clock = ContinuousClock()
        let start = clock.now
        let hypotheses = try await stage.recognize(input)
        #expect(clock.now - start < .seconds(2))
        #expect(hypotheses.allSatisfy { FoodLabelMap.label(for: $0.label) != nil })
    }
}

// MARK: - Suggestions

struct FoodSuggestionResolverTests {
    // TEST VALUES only.
    private func food(_ id: String, _ name: String) -> FoodRecord {
        FoodRecord(id: FoodID(id), name: name, kilocaloriesPer100g: 100, proteinPer100g: 1, carbohydratesPer100g: 1,
                   fatPer100g: 1, fiberPer100g: 1, servings: [], sourceProvenance: "TEST VALUE", databaseVersion: "t")
    }

    private var catalog: InMemoryFoodRepository {
        InMemoryFoodRepository(foods: [
            food("1", "Vegetable curry (sabzi)"), food("2", "Chicken curry"), food("3", "Dal"),
            food("4", "Rice, white, cooked"), food("5", "Pulao (rice pilaf)"), food("6", "Naan"), food("7", "Roti / Chapati"),
        ])
    }

    private func report(_ items: [(String, Double)]) -> RecognitionReport {
        RecognitionReport(
            hypotheses: items.map { RecognitionHypothesis(label: $0.0, confidence: $0.1, stageID: "s", modelVersion: "m") },
            outcomes: []
        )
    }

    @Test func curryExpandsIntoTheDishesItUsuallyIs() throws {
        let result = try FoodSuggestionResolver.resolve(report([("curry", 0.6)]), using: catalog)
        #expect(result.suggestions.map(\.food.name) == ["Vegetable curry (sabzi)", "Chicken curry", "Dal"])
        #expect(result.suggestions.allSatisfy { $0.label == "curry" && $0.strength == .likely && $0.provenance == "s m" })
    }

    @Test func labelsInConfidenceOrderWithoutDuplicates() throws {
        let result = try FoodSuggestionResolver.resolve(report([("naan", 0.3), ("tortilla", 0.1)]), using: catalog)
        // naan -> Naan, Roti; tortilla -> Roti (already suggested) is not repeated
        #expect(result.suggestions.map(\.food.name) == ["Naan", "Roti / Chapati"])
        #expect(result.suggestions.map(\.strength) == [.possible, .possible])
    }

    @Test func vagueLabelsAreReportedNotSuggested() throws {
        let result = try FoodSuggestionResolver.resolve(report([("fruit", 0.8), ("food", 0.5)]), using: catalog)
        #expect(result.suggestions.isEmpty)
        #expect(result.recognizedButVague == ["fruit", "food"])
    }

    @Test func limitIsRespected() throws {
        let result = try FoodSuggestionResolver.resolve(report([("curry", 0.9), ("rice", 0.8)]), using: catalog, limit: 2)
        #expect(result.suggestions.count == 2)
    }

    @Test func strengthBands() {
        var s = FoodSuggestion(food: food("x", "x"), label: "x", labelDisplayName: "x", confidence: 0.5, provenance: "")
        #expect(s.strength == .likely)
        s.confidence = 0.2
        #expect(s.strength == .possible)
        s.confidence = 0.19
        #expect(s.strength == .maybe)
    }
}

// MARK: - Benchmark (opt-in)

/// Frozen-benchmark runner (PRD §20 "ML evaluation"). Opt-in: set CV_BENCHMARK_DIR to a
/// folder of photos named "<expected_label>__<anything>.jpg" (expected_label from
/// FoodLabelMap, e.g. "curry__lunch1.jpg"). Prints top-1 / top-3 accuracy and latency.
struct RecognitionBenchmark {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CV_BENCHMARK_DIR"] != nil))
    func runBenchmark() async throws {
        let dir = URL(fileURLWithPath: ProcessInfo.processInfo.environment["CV_BENCHMARK_DIR"]!)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
        let stage = AppleImageClassifierStage(minimumConfidence: 0.01, maximumLabels: 5)
        var top1 = 0, top3 = 0, durations: [Duration] = []
        let clock = ContinuousClock()
        for file in files {
            let expected = String(file.lastPathComponent.split(separator: "__").first ?? "")
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            let start = clock.now
            let all = try await stage.recognize(RecognitionInput(image: image))
            durations.append(clock.now - start)
            // Score only specific labels: broad ones ("food", "vegetable") never become suggestions.
            let labels = all.map(\.label).filter { !(FoodLabelMap.label(for: $0)?.catalogQueries.isEmpty ?? true) }
            if labels.first == expected { top1 += 1 }
            if labels.prefix(3).contains(expected) { top3 += 1 }
            let scores = all.map { "\($0.label)=\(String(format: "%.2f", $0.confidence))" }
            print("BENCH \(file.lastPathComponent): expected=\(expected) specific=\(labels) all=\(scores)")
        }
        let sorted = durations.sorted()
        let p95 = sorted.isEmpty ? .zero : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
        print("BENCH images=\(files.count) top1=\(top1) top3=\(top3) p95=\(p95)")
    }
}
