import Foundation
import CVDomain

/// A catalog food suggested for a photo, with why it was suggested.
public struct FoodSuggestion: Sendable, Equatable, Identifiable {
    public var food: FoodRecord
    /// The recognized label that led here ("curry").
    public var label: String
    public var labelDisplayName: String
    /// The recognizer's confidence for `label` (never changed by personal memory).
    public var confidence: Double
    /// "<stageID> <modelVersion>" for diagnostics/provenance.
    public var provenance: String
    /// How many times the user confirmed this food for this label (within the
    /// memory window). 0 when the suggestion comes from the recognizer alone.
    public var rememberedCount: Int
    /// Ranking score: `confidence` plus a bounded personal-memory boost.
    public var score: Double

    public var id: FoodID { food.id }

    public init(
        food: FoodRecord, label: String, labelDisplayName: String, confidence: Double, provenance: String,
        rememberedCount: Int = 0, score: Double? = nil
    ) {
        self.food = food
        self.label = label
        self.labelDisplayName = labelDisplayName
        self.confidence = confidence
        self.provenance = provenance
        self.rememberedCount = rememberedCount
        self.score = score ?? confidence
    }

    /// Plain-language strength for the UI; deliberately coarse because classifier
    /// scores are not calibrated probabilities. Based on the recognizer alone, so
    /// memory can re-order suggestions but never makes one look more certain.
    public var strength: Strength {
        confidence >= 0.5 ? .likely : (confidence >= 0.2 ? .possible : .maybe)
    }

    public enum Strength: String, Sendable {
        case likely = "Likely", possible = "Possible", maybe = "Maybe"
    }
}

/// How past choices re-rank suggestions (ADR-012).
public struct PersonalRanking: Sendable, Equatable {
    /// A choice counts half as much after this long.
    public var halfLife: TimeInterval
    /// Choices older than this are ignored.
    public var maximumAge: TimeInterval
    /// Boost per (fresh) choice, added to the recognizer confidence.
    public var boostPerChoice: Double
    /// Upper bound of the boost, however often a food was chosen.
    public var maximumBoost: Double

    public init(
        halfLife: TimeInterval = 30 * 24 * 3600,
        maximumAge: TimeInterval = 365 * 24 * 3600,
        boostPerChoice: Double = 0.1,
        maximumBoost: Double = 0.3
    ) {
        self.halfLife = halfLife
        self.maximumAge = maximumAge
        self.boostPerChoice = boostPerChoice
        self.maximumBoost = maximumBoost
    }

    /// Sum of exponentially decayed choices (a choice made now weighs 1).
    public func weight(of choices: [LabelChoice], now: Date) -> Double {
        choices.reduce(0) { total, choice in
            let age = max(0, now.timeIntervalSince(choice.chosenAt))
            guard age <= maximumAge else { return total }
            return total + pow(0.5, age / halfLife)
        }
    }

    public func boost(weight: Double) -> Double {
        min(maximumBoost, boostPerChoice * weight)
    }
}

/// Turns recognized labels into catalog foods the user can pick from, re-ranked by
/// the user's past corrections.
///
/// Guardrails (ADR-012):
/// - memory only applies to labels the recognizer produced for *this* photo; it
///   never adds a label, and generic labels ("food", "fruit") get no memory;
/// - a remembered food is offered only if it is still in the catalog;
/// - the boost is bounded and decays with age;
/// - `confidence`/`strength` stay the recognizer's own.
public enum FoodSuggestionResolver {
    public static func resolve(
        _ report: RecognitionReport,
        using catalog: any FoodRepository,
        memory: [LabelChoice] = [],
        ranking: PersonalRanking = PersonalRanking(),
        now: Date = Date(),
        limit: Int = 10
    ) throws -> (suggestions: [FoodSuggestion], recognizedButVague: [String]) {
        var best: [FoodID: FoodSuggestion] = [:]
        var order: [FoodID] = []
        var vague: [String] = []

        for hypothesis in report.hypotheses {
            guard let label = FoodLabelMap.label(for: hypothesis.label) else { continue }
            guard !label.catalogQueries.isEmpty else {
                vague.append(label.displayName)
                continue
            }
            // The best match of each search, so "curry" offers dal, sabzi, chicken curry…
            var foods = try label.catalogQueries.compactMap { try catalog.search($0, limit: 1).first }

            // Foods the user confirmed for this label before (newest first), even if
            // the label's own searches don't find them ("soup" → rasam).
            let picks = memory.filter {
                $0.label == hypothesis.label && now.timeIntervalSince($0.chosenAt) <= ranking.maximumAge
            }
            var rememberedIDs: [FoodID] = []
            for pick in picks.sorted(by: { $0.chosenAt > $1.chosenAt }) where !rememberedIDs.contains(pick.foodID) {
                rememberedIDs.append(pick.foodID)
            }
            for id in rememberedIDs where !foods.contains(where: { $0.id == id }) {
                if let food = try catalog.food(id: id) { foods.append(food) }
            }

            for food in foods {
                let foodPicks = picks.filter { $0.foodID == food.id }
                let suggestion = FoodSuggestion(
                    food: food, label: hypothesis.label, labelDisplayName: label.displayName,
                    confidence: hypothesis.confidence,
                    provenance: "\(hypothesis.stageID) \(hypothesis.modelVersion)",
                    rememberedCount: foodPicks.count,
                    score: hypothesis.confidence + ranking.boost(weight: ranking.weight(of: foodPicks, now: now))
                )
                if let existing = best[food.id] {
                    if suggestion.score > existing.score { best[food.id] = suggestion }
                } else {
                    best[food.id] = suggestion
                    order.append(food.id)
                }
            }
        }

        // Highest score first; ties keep first appearance (label confidence, then query order).
        let ranked = order.enumerated()
            .sorted { lhs, rhs in
                let l = best[lhs.element]!.score, r = best[rhs.element]!.score
                return l != r ? l > r : lhs.offset < rhs.offset
            }
            .map { best[$0.element]! }
        return (Array(ranked.prefix(max(0, limit))), vague)
    }
}
