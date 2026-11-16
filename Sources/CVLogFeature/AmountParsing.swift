import Foundation

/// Parses a user-typed grams value using the device's current locale
/// (so "1,5" works where the decimal separator is a comma).
public func parseGrams(_ text: String, locale: Locale = .autoupdatingCurrent) -> Decimal? {
    guard let value = Decimal(string: text, locale: locale), value >= 0 else { return nil }
    return value
}
