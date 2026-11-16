import Foundation

/// Maximum grams accepted for a single entry — a sanity bound that rejects
/// obvious typos like "200200" (200 kg). Adjustable; not nutrition data.
public let maxLoggableGrams: Decimal = 10_000

/// Parses a user-typed grams value robustly.
///
/// - Accepts both "." and "," as the decimal separator (so "1,5" == 1.5).
/// - Rejects malformed input such as "7.5.5" (no silent partial parse).
/// - Rejects negative values and anything above `maxLoggableGrams`.
public func parseGrams(_ text: String) -> Decimal? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed != "." else { return nil }

    // A comma followed by exactly 3 digits is a thousands separator
    // ("1,500"), not a decimal comma ("1,5"). Reject it.
    if let commaIndex = trimmed.firstIndex(of: ",") {
        let after = trimmed[commaIndex...].dropFirst()
        if after.count == 3, after.allSatisfy(\.isNumber) {
            return nil
        }
    }

    // Normalize ',' to '.' so either decimal separator is accepted.
    let normalized = trimmed.replacingOccurrences(of: ",", with: ".")

    // Allow only digits and at most one decimal point.
    var allowed = CharacterSet.decimalDigits
    allowed.insert(charactersIn: ".")
    guard normalized.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
    guard normalized.components(separatedBy: ".").count <= 2 else { return nil }

    guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
        return nil
    }
    guard value >= 0, value <= maxLoggableGrams else { return nil }
    return value
}
