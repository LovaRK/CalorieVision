import Foundation

/// A household measure the user defined for one food, e.g. "my katori = 180 g" (ADR-023).
/// It becomes an ordinary `Serving`, so calculation stays grams × per-100 g, in `Decimal`.
public struct CustomMeasure: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let foodID: FoodID
    public let name: String
    public let grams: Decimal
    public let createdAt: Date

    public init(id: UUID = UUID(), foodID: FoodID, name: String, grams: Decimal, createdAt: Date) {
        self.id = id
        self.foodID = foodID
        self.name = name
        self.grams = grams
        self.createdAt = createdAt
    }

    /// Custom serving ids carry this prefix, like built-in household measures carry `hm:`.
    public static let servingPrefix = "custom:"

    public var serving: Serving {
        Serving(id: ServingID(Self.servingPrefix + id.uuidString), name: name, grams: grams)
    }
}

public enum CustomMeasureError: Error, Equatable, LocalizedError {
    case nameMissing
    case nameTooLong
    case gramsOutOfRange
    case duplicateName

    public var errorDescription: String? {
        switch self {
        case .nameMissing: return "Give the measure a name, for example \"my katori\"."
        case .nameTooLong: return "Use a shorter name (up to \(CustomMeasureRules.maximumNameLength) characters)."
        case .gramsOutOfRange: return "The weight must be between 1 and 5,000 g."
        case .duplicateName: return "You already have a measure with this name for this food."
        }
    }
}

public enum CustomMeasureRules {
    public static let maximumNameLength = 40
    public static let gramsRange = Decimal(1)...Decimal(5_000)

    /// Returns the cleaned name, or throws. `existingNames` are this food's other custom measures.
    public static func validate(name: String, grams: Decimal, existingNames: [String]) throws -> String {
        let cleaned = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !cleaned.isEmpty else { throw CustomMeasureError.nameMissing }
        guard cleaned.count <= maximumNameLength else { throw CustomMeasureError.nameTooLong }
        guard gramsRange.contains(grams) else { throw CustomMeasureError.gramsOutOfRange }
        guard !existingNames.contains(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) else {
            throw CustomMeasureError.duplicateName
        }
        return cleaned
    }
}

public protocol CustomMeasureRepository: Sendable {
    /// The user's measures for a food, oldest first.
    func measures(for foodID: FoodID) throws -> [CustomMeasure]
    func save(_ measure: CustomMeasure) throws
    func delete(id: UUID) throws
}

/// For tests, previews and the fallback when the user database can't be opened.
public final class InMemoryCustomMeasureRepository: CustomMeasureRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [CustomMeasure] = []

    public init() {}

    public func measures(for foodID: FoodID) throws -> [CustomMeasure] {
        lock.withLock { stored.filter { $0.foodID == foodID }.sorted { $0.createdAt < $1.createdAt } }
    }

    public func save(_ measure: CustomMeasure) throws {
        lock.withLock {
            stored.removeAll { $0.id == measure.id }
            stored.append(measure)
        }
    }

    public func delete(id: UUID) throws {
        lock.withLock { stored.removeAll { $0.id == id } }
    }
}
