/// A piece of recognized text with its normalized bounding box
/// (0...1, origin at the bottom-left, as Vision reports it).
public struct TextFragment: Sendable, Equatable {
    public var text: String
    public var minX: Double
    public var minY: Double
    public var maxX: Double
    public var maxY: Double

    public init(text: String, minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.text = text
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    var midY: Double { (minY + maxY) / 2 }
    var height: Double { maxY - minY }
}

/// Rebuilds table rows from OCR fragments. Nutrition tables are recognized cell by
/// cell ("Protein (g)", "7.2", "2.2"); joining fragments whose vertical centres
/// line up turns them back into "Protein (g) 7.2 2.2".
public enum TextLayout {
    public static func lines(from fragments: [TextFragment]) -> [String] {
        let sorted = fragments
            .filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { $0.midY > $1.midY } // top of the image first
        var rows: [[TextFragment]] = []
        for fragment in sorted {
            if let index = rows.indices.last, belongsToRow(fragment, rows[index]) {
                rows[index].append(fragment)
            } else {
                rows.append([fragment])
            }
        }
        return rows.map { row in
            row.sorted { $0.minX < $1.minX }
                .map { $0.text.trimmingCharacters(in: .whitespaces) }
                .joined(separator: " ")
        }
    }

    private static func belongsToRow(_ fragment: TextFragment, _ row: [TextFragment]) -> Bool {
        let rowMid = row.map(\.midY).reduce(0, +) / Double(row.count)
        let rowHeight = row.map(\.height).max() ?? 0
        let tolerance = max(rowHeight, fragment.height) * 0.5
        return abs(fragment.midY - rowMid) <= tolerance
    }
}
