import CVDomain

/// A catalog food suggested for a photo, with why it was suggested.
public struct FoodSuggestion: Sendable, Equatable, Identifiable {
    public var food: FoodRecord
    /// The recognized label that led here ("curry").
    public var label: String
    public var labelDisplayName: String
    public var confidence: Double
    /// "<stageID> <modelVersion>" for diagnostics/provenance.
    public var provenance: String

    public var id: FoodID { food.id }

    /// Plain-language strength for the UI; deliberately coarse because classifier
    /// scores are not calibrated probabilities.
    public var strength: Strength {
        confidence >= 0.5 ? .likely : (confidence >= 0.2 ? .possible : .maybe)
    }

    public enum Strength: String, Sendable {
        case likely = "Likely", possible = "Possible", maybe = "Maybe"
    }
}

/// Turns recognized labels into catalog foods the user can pick from.
public enum FoodSuggestionResolver {
    /// Generic labels ("food", "fruit") produce no foods; they are returned in
    /// `recognizedButVague` so the UI can say "looks like fruit — search for it".
    public static func resolve(
        _ report: RecognitionReport,
        using catalog: any FoodRepository,
        limit: Int = 10
    ) throws -> (suggestions: [FoodSuggestion], recognizedButVague: [String]) {
        var suggestions: [FoodSuggestion] = []
        var seen = Set<FoodID>()
        var vague: [String] = []
        for hypothesis in report.hypotheses {
            guard let label = FoodLabelMap.label(for: hypothesis.label) else { continue }
            guard !label.catalogQueries.isEmpty else {
                vague.append(label.displayName)
                continue
            }
            // The best match of each search, so "curry" offers dal, sabzi, chicken curry…
            let foods = try label.catalogQueries.compactMap { try catalog.search($0, limit: 1).first }
            for food in foods where seen.insert(food.id).inserted {
                suggestions.append(FoodSuggestion(
                    food: food, label: hypothesis.label, labelDisplayName: label.displayName,
                    confidence: hypothesis.confidence,
                    provenance: "\(hypothesis.stageID) \(hypothesis.modelVersion)"
                ))
            }
            if suggestions.count >= limit { break }
        }
        return (Array(suggestions.prefix(limit)), vague)
    }
}
