import Foundation

/// The amount of a food to calculate nutrition for.
public enum NutritionAmount: Sendable, Equatable, Hashable {
    case grams(Decimal)
    case servings(count: Decimal, servingID: ServingID)
}

extension NutritionAmount: Codable {
    private enum CodingKeys: String, CodingKey {
        case grams
        case servings
    }

    private struct ServingPayload: Codable {
        let count: Decimal
        let servingID: ServingID
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let grams = try container.decodeIfPresent(Decimal.self, forKey: .grams) {
            self = .grams(grams)
        } else if let serving = try container.decodeIfPresent(ServingPayload.self, forKey: .servings) {
            self = .servings(count: serving.count, servingID: serving.servingID)
        } else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "NutritionAmount must contain either 'grams' or 'servings'"
                )
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .grams(let grams):
            try container.encode(grams, forKey: .grams)
        case .servings(let count, let servingID):
            try container.encode(ServingPayload(count: count, servingID: servingID), forKey: .servings)
        }
    }
}
