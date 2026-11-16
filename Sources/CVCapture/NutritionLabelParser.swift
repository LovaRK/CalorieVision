import Foundation

/// Values read from a printed nutrition table. Fields the parser could not read
/// stay `nil`: the review screen asks the user for them instead of guessing.
public struct ParsedNutritionLabel: Sendable, Equatable {
    public enum Basis: Sendable, Hashable {
        /// Values are per 100 g (Indian FSSAI and EU labels).
        case per100g
        /// Values are per serving (US Nutrition Facts); grams come from "Serving size".
        case perServing
    }

    public var basis: Basis
    public var servingSizeGrams: Decimal?
    public var kilocalories: Decimal?
    /// True when only kJ was printed and kcal was computed as kJ / 4.184.
    public var kilocaloriesFromKilojoules: Bool
    public var protein: Decimal?
    public var carbohydrates: Decimal?
    public var fat: Decimal?
    public var fiber: Decimal?

    public init(
        basis: Basis, servingSizeGrams: Decimal? = nil, kilocalories: Decimal? = nil,
        kilocaloriesFromKilojoules: Bool = false, protein: Decimal? = nil,
        carbohydrates: Decimal? = nil, fat: Decimal? = nil, fiber: Decimal? = nil
    ) {
        self.basis = basis
        self.servingSizeGrams = servingSizeGrams
        self.kilocalories = kilocalories
        self.kilocaloriesFromKilojoules = kilocaloriesFromKilojoules
        self.protein = protein
        self.carbohydrates = carbohydrates
        self.fat = fat
        self.fiber = fiber
    }

    /// How many of the five core values were read.
    public var foundFieldCount: Int {
        [kilocalories, protein, carbohydrates, fat, fiber].filter { $0 != nil }.count
    }
}

/// Deterministic reader for OCR text of nutrition tables. It never invents a value:
/// unreadable or ambiguous cells come back as `nil`.
public enum NutritionLabelParser {
    /// Returns `nil` when the text does not look like a nutrition table
    /// (fewer than two of energy/protein/carbohydrate/fat/fiber found).
    public static func parse(lines rawLines: [String]) -> ParsedNutritionLabel? {
        let lines = rawLines.map(normalize).filter { !$0.isEmpty }
        let columns = columnLayout(lines)
        var label = ParsedNutritionLabel(basis: columns.basis)
        label.servingSizeGrams = servingSize(lines)

        // Energy: prefer numbers tagged kcal anywhere; else "Calories 230" (US);
        // else convert kJ.
        if let kcal = energyKilocalories(lines, column: columns.index) {
            label.kilocalories = kcal
        } else if let kj = energyKilojoules(lines, column: columns.index) {
            label.kilocalories = (kj / Decimal(string: "4.184")!).rounded(scale: 0)
            label.kilocaloriesFromKilojoules = true
        }
        label.protein = grams(for: proteinLine, lines, column: columns.index)
        label.carbohydrates = grams(for: carbohydrateLine, lines, column: columns.index)
        label.fat = grams(for: fatLine, lines, column: columns.index)
        label.fiber = grams(for: fiberLine, lines, column: columns.index)

        return label.foundFieldCount >= 2 ? label : nil
    }

    // MARK: - Line classification

    private static func proteinLine(_ l: String) -> Bool { l.contains("protein") }
    private static func carbohydrateLine(_ l: String) -> Bool {
        l.contains("carbohydrate") || l.range(of: #"\bcarbs?\b"#, options: .regularExpression) != nil
    }
    private static func fatLine(_ l: String) -> Bool {
        guard l.range(of: #"\bfats?\b"#, options: .regularExpression) != nil else { return false }
        let excluded = ["saturated", "trans", "mono", "poly", "from fat", "unsaturated", "fatty"]
        return !excluded.contains { l.contains($0) }
    }
    private static func fiberLine(_ l: String) -> Bool { l.contains("fiber") || l.contains("fibre") }
    private static func energyLine(_ l: String) -> Bool {
        (l.contains("energy") || l.range(of: #"\bcalories?\b"#, options: .regularExpression) != nil)
            && !l.contains("from fat")
    }

    // MARK: - Column layout

    struct Columns {
        var basis: ParsedNutritionLabel.Basis
        /// Which number on a row to read (0 = first).
        var index: Int
    }

    /// FSSAI/EU tables print "per 100 g" (and often "per serve") columns; US labels
    /// print per-serving values only.
    static func columnLayout(_ lines: [String]) -> Columns {
        for line in lines {
            guard let per100 = line.range(of: #"(per|/)\s*100\s*(g|gm|grams?|ml)\b"#, options: .regularExpression)
                    ?? line.range(of: #"\b100\s*(g|gm|ml)\b"#, options: .regularExpression)
            else { continue }
            if let serving = line.range(of: #"serv"#, options: .regularExpression),
               serving.lowerBound < per100.lowerBound {
                return Columns(basis: .per100g, index: 1)
            }
            return Columns(basis: .per100g, index: 0)
        }
        return Columns(basis: .perServing, index: 0)
    }

    // MARK: - Fields

    /// The first gram amount printed after "serv…" ("Serving size 2/3 cup (55g)",
    /// "Per serve (30 g)").
    private static func servingSize(_ lines: [String]) -> Decimal? {
        for line in lines {
            guard let serv = line.range(of: "serv") else { continue }
            let start = line.utf16.distance(from: line.utf16.startIndex, to: serv.lowerBound.samePosition(in: line.utf16)!)
            let grams = numbers(in: line).filter { ($0.unit == "g" || $0.unit == "gm") && $0.location > start }
            if let first = grams.first { return first.value }
        }
        return nil
    }

    private static func energyKilocalories(_ lines: [String], column: Int) -> Decimal? {
        // 1) explicit "kcal" numbers on an energy row, or a row that is only "502 kcal".
        for (i, line) in lines.enumerated() {
            let kcal = numbers(in: line).filter { $0.unit == "kcal" }
            if !kcal.isEmpty, energyLine(line) || (i > 0 && energyLine(lines[i - 1])) || line.hasPrefix(kcal[0].text) {
                return pick(kcal.map(\.value), column: column)
            }
        }
        // 2) "Energy (kcal) 502 151" — unit in the row label, bare numbers after it.
        for line in lines where energyLine(line) && line.contains("kcal") && !line.contains("kj") {
            let bare = numbers(in: line).filter { $0.unit == nil }
            if let value = pick(bare.map(\.value), column: column) { return value }
        }
        // 3) US "Calories 230".
        for line in lines where line.range(of: #"\bcalories\b"#, options: .regularExpression) != nil
            && !line.contains("from fat") && !line.contains("kj") {
            let bare = numbers(in: line).filter { $0.unit == nil }
            if let value = pick(bare.map(\.value), column: column) { return value }
        }
        return nil
    }

    private static func energyKilojoules(_ lines: [String], column: Int) -> Decimal? {
        for line in lines where energyLine(line) || line.contains("kj") {
            let kj = numbers(in: line).filter { $0.unit == "kj" }
            if let value = pick(kj.map(\.value), column: column) { return value }
            if energyLine(line), line.contains("kj") {
                let bare = numbers(in: line).filter { $0.unit == nil }
                if let value = pick(bare.map(\.value), column: column) { return value }
            }
        }
        return nil
    }

    private static func grams(for matches: (String) -> Bool, _ lines: [String], column: Int) -> Decimal? {
        for line in lines where matches(line) {
            let values = numbers(in: line).compactMap { number -> Decimal? in
                switch number.unit {
                case nil, "g", "gm": return number.value
                case "mg": return number.value / 1000
                default: return nil
                }
            }
            if let value = pick(values, column: column) { return value }
        }
        return nil
    }

    /// The value in `column`; a single number is only trusted for the first column.
    private static func pick(_ values: [Decimal], column: Int) -> Decimal? {
        if values.count > column { return values[column] }
        return nil
    }

    // MARK: - Numbers

    struct Number: Equatable {
        var value: Decimal
        var unit: String?
        var text: String
        /// UTF-16 offset of the match in the line.
        var location: Int
    }

    private static let numberPattern = try! NSRegularExpression(
        pattern: #"(?<![\w.,])(?<!\d/)(\d+(?:[.,]\d+)?)(?:\s*(kcal|kj|mg|gm|g)(?!\w)|(?![\w/]))(\s*%)?"#
    )

    static func numbers(in line: String) -> [Number] {
        let ns = line as NSString
        return numberPattern.matches(in: line, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            if match.range(at: 3).location != NSNotFound { return nil } // a % daily value
            let raw = ns.substring(with: match.range(at: 1))
            let unit = match.range(at: 2).location == NSNotFound ? nil : ns.substring(with: match.range(at: 2))
            guard let value = decimal(raw) else { return nil }
            return Number(value: value, unit: unit, text: ns.substring(with: match.range), location: match.range.location)
        }
    }

    /// "7,2" -> 7.2 (decimal comma); "2,100" -> 2100 (thousands separator).
    static func decimal(_ raw: String) -> Decimal? {
        var text = raw
        if let comma = text.firstIndex(of: ",") {
            let after = text[text.index(after: comma)...]
            text = after.count == 3
                ? text.replacingOccurrences(of: ",", with: "")
                : text.replacingOccurrences(of: ",", with: ".")
        }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Lower-cases and fixes common OCR slips: "O.5g"/"1O" -> digits, "kcaI" -> "kcal".
    static func normalize(_ line: String) -> String {
        var text = line.lowercased()
            .replacingOccurrences(of: "kcai", with: "kcal")
            .replacingOccurrences(of: "kcals", with: "kcal")
        text = text.replacingOccurrences(of: #"(?<=\d)o|o(?=[.,]\d)|(?<=\d[.,])o"#, with: "0", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespaces)
    }
}

extension Decimal {
    /// Half-up rounding to `scale` decimal places.
    func rounded(scale: Int) -> Decimal {
        var input = self
        var output = Decimal()
        NSDecimalRound(&output, &input, scale, .plain)
        return output
    }
}
