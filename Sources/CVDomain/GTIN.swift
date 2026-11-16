/// A validated product barcode number (GTIN-8, UPC-A/GTIN-12, EAN-13/GTIN-13,
/// GTIN-14), stored in the canonical 14-digit form so the same product always
/// produces the same key whichever symbology was scanned.
public struct GTIN: Sendable, Codable, Hashable, CustomStringConvertible {
    /// Always 14 digits (zero-padded on the left).
    public let gtin14: String

    /// Accepts 8, 12, 13 or 14 digits (spaces and dashes ignored) with a valid
    /// GS1 check digit; returns `nil` for anything else.
    public init?(_ text: String) {
        let digits = text.filter { $0 != " " && $0 != "-" }
        guard [8, 12, 13, 14].contains(digits.count),
              digits.allSatisfy({ $0.isASCII && $0.isNumber }),
              Self.hasValidCheckDigit(digits)
        else { return nil }
        gtin14 = String(repeating: "0", count: 14 - digits.count) + digits
    }

    /// The shortest common form: EAN-13 for most retail products.
    public var description: String {
        gtin14.hasPrefix("0") ? String(gtin14.dropFirst()) : gtin14
    }

    /// GS1 mod-10: weights 3,1,3,1… from the right, excluding the check digit.
    static func hasValidCheckDigit(_ digits: String) -> Bool {
        let values = digits.compactMap { $0.wholeNumberValue }
        guard let check = values.last else { return false }
        let sum = values.dropLast().reversed().enumerated().reduce(0) { total, item in
            total + item.element * (item.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return (10 - sum % 10) % 10 == check
    }
}
