import Foundation
import Testing
import CVDomain
import CVLogFeature
@testable import CVRecognition

/// Personal correction memory re-ranking (ADR-012). TEST VALUES only.
struct PersonalRankingTests {
    private let day: TimeInterval = 24 * 3600
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func food(_ id: String, _ name: String) -> FoodRecord {
        FoodRecord(id: FoodID(id), name: name, kilocaloriesPer100g: 100, proteinPer100g: 1, carbohydratesPer100g: 1,
                   fatPer100g: 1, fiberPer100g: 1, servings: [], sourceProvenance: "TEST VALUE", databaseVersion: "t")
    }

    private var catalog: InMemoryFoodRepository {
        InMemoryFoodRepository(foods: [
            food("dal", "Dal"), food("sambar", "Sambar"), food("soup", "Soup, NFS"), food("rasam", "Rasam"),
            food("veg", "Vegetable curry (sabzi)"), food("chicken", "Chicken curry"),
        ])
    }

    private func report(_ items: [(String, Double)]) -> RecognitionReport {
        RecognitionReport(
            hypotheses: items.map { RecognitionHypothesis(label: $0.0, confidence: $0.1, stageID: "s", modelVersion: "m") },
            outcomes: []
        )
    }

    private func picks(_ label: String, _ foodID: String, daysAgo: [Double]) -> [LabelChoice] {
        daysAgo.map { LabelChoice(label: label, foodID: FoodID(foodID), chosenAt: now.addingTimeInterval(-$0 * day)) }
    }

    private func names(_ result: (suggestions: [FoodSuggestion], recognizedButVague: [String])) -> [String] {
        result.suggestions.map(\.food.name)
    }

    // MARK: Weight and boost

    @Test func choiceWeightHalvesEveryHalfLifeAndStopsAtMaximumAge() {
        let ranking = PersonalRanking()
        #expect(ranking.weight(of: picks("soup", "x", daysAgo: [0]), now: now) == 1)
        #expect(abs(ranking.weight(of: picks("soup", "x", daysAgo: [30]), now: now) - 0.5) < 1e-9)
        #expect(abs(ranking.weight(of: picks("soup", "x", daysAgo: [60]), now: now) - 0.25) < 1e-9)
        #expect(ranking.weight(of: picks("soup", "x", daysAgo: [366]), now: now) == 0)
        // A choice dated in the future (clock change) counts as "now", not more.
        #expect(ranking.weight(of: picks("soup", "x", daysAgo: [-10]), now: now) == 1)
    }

    @Test func boostIsBounded() {
        let ranking = PersonalRanking()
        #expect(ranking.boost(weight: 1) == 0.1)
        #expect(ranking.boost(weight: 50) == 0.3)
    }

    // MARK: Re-ranking

    @Test func withoutMemoryOrderIsTheRecognizers() throws {
        let result = try FoodSuggestionResolver.resolve(report([("soup", 0.76)]), using: catalog, now: now)
        #expect(names(result).prefix(3) == ["Dal", "Sambar", "Soup, NFS"])
        #expect(result.suggestions.allSatisfy { $0.rememberedCount == 0 && $0.score == 0.76 })
    }

    @Test func repeatedChoiceMovesFoodUpWithinALabel() throws {
        let memory = picks("soup", "sambar", daysAgo: [1, 3])
        let result = try FoodSuggestionResolver.resolve(report([("soup", 0.76)]), using: catalog, memory: memory, now: now)
        #expect(names(result).prefix(2) == ["Sambar", "Dal"])
        #expect(result.suggestions[0].rememberedCount == 2)
        // Memory re-orders but never makes a guess look more certain.
        #expect(result.suggestions[0].confidence == 0.76 && result.suggestions[0].strength == .likely)
    }

    @Test func correctionAddsAFoodTheLabelsSearchesDontFind() throws {
        // The user searched and picked Rasam after a "soup" photo.
        let memory = picks("soup", "rasam", daysAgo: [2])
        let result = try FoodSuggestionResolver.resolve(report([("soup", 0.5)]), using: catalog, memory: memory, now: now)
        #expect(names(result).first == "Rasam")
        #expect(result.suggestions.first?.label == "soup")
    }

    @Test func memoryForALabelNotInThisPhotoIsIgnored() throws {
        let memory = picks("curry", "chicken", daysAgo: [1, 1, 1, 1])
        let result = try FoodSuggestionResolver.resolve(report([("soup", 0.6)]), using: catalog, memory: memory, now: now)
        #expect(!names(result).contains("Chicken curry"))
    }

    @Test func rememberedFoodMissingFromCatalogIsNotOffered() throws {
        let memory = picks("soup", "deleted-food", daysAgo: [1])
        let result = try FoodSuggestionResolver.resolve(report([("soup", 0.6)]), using: catalog, memory: memory, now: now)
        #expect(!result.suggestions.contains { $0.food.id == FoodID("deleted-food") })
    }

    @Test func genericLabelsGetNoMemory() throws {
        let memory = picks("food", "dal", daysAgo: [1, 1, 1])
        let result = try FoodSuggestionResolver.resolve(report([("food", 0.9)]), using: catalog, memory: memory, now: now)
        #expect(result.suggestions.isEmpty)
        #expect(result.recognizedButVague == ["food"])
    }

    @Test func boundedBoostCannotLiftAWeakLabelOverAStrongOne() throws {
        // Heavy memory for curry (0.05) must not beat a clear soup (0.76): 0.05 + 0.3 < 0.76.
        let memory = picks("curry", "chicken", daysAgo: Array(repeating: 0, count: 20))
        let result = try FoodSuggestionResolver.resolve(
            report([("soup", 0.76), ("curry", 0.05)]), using: catalog, memory: memory, now: now
        )
        #expect(names(result).first == "Dal")
        #expect(result.suggestions.first { $0.food.name == "Chicken curry" }?.score == 0.35)
    }

    @Test func memoryCanSettleCloseCalls() throws {
        // soup 0.41 vs curry 0.35: the user's usual chicken curry (3 recent picks) wins.
        let memory = picks("curry", "chicken", daysAgo: [1, 2, 3])
        let result = try FoodSuggestionResolver.resolve(
            report([("soup", 0.41), ("curry", 0.35)]), using: catalog, memory: memory, now: now
        )
        #expect(names(result).first == "Chicken curry")
    }

    @Test func oldChoicesFade() throws {
        let fresh = picks("soup", "sambar", daysAgo: [1])
        let stale = picks("soup", "sambar", daysAgo: [200])
        let freshScore = try FoodSuggestionResolver.resolve(report([("soup", 0.5)]), using: catalog, memory: fresh, now: now)
            .suggestions.first { $0.food.name == "Sambar" }!.score
        let staleScore = try FoodSuggestionResolver.resolve(report([("soup", 0.5)]), using: catalog, memory: stale, now: now)
            .suggestions.first { $0.food.name == "Sambar" }!.score
        #expect(freshScore > staleScore && staleScore > 0.5)
    }

    @Test func specificLabelHelper() {
        #expect(FoodLabelMap.isSpecific("curry"))
        #expect(!FoodLabelMap.isSpecific("food"))
        #expect(!FoodLabelMap.isSpecific("dishwasher"))
    }
}
