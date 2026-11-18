import CoreGraphics
import CoreText
import Foundation
import Testing
import CVDomain
@testable import CVCapture

/// End-to-end: draw a label and a barcode into a bitmap, run real Apple Vision on it,
/// and parse the result. No image files are committed; everything is generated here.
///
/// Skipped when the `CI` environment variable is set (GitHub Actions sets it): real Vision text and barcode
/// recognition compiles a model for the Neural Engine, which hosted macOS VMs do not have
/// (`e5rt_e5_compiler_compile call failed`). They still run on every real Mac, including `tools/ci-local.sh`
/// locally. This is an environment limit, not a code bug; see docs/AGENT_LOG.md.
@Suite(.enabled(
    if: ProcessInfo.processInfo.environment["CI"] == nil,
    "needs the Neural Engine; hosted CI VMs do not have one"
))
struct VisionImageScannerTests {
    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

    @Test func readsAnIndianStyleLabelAndItsBarcode() async throws {
        let rows: [(String, [String])] = [
            ("NUTRITIONAL INFORMATION", []),
            ("", ["Per 100 g", "Per Serve (30 g)"]),
            ("Energy (kcal)", ["502", "151"]),
            ("Protein (g)", ["7.2", "2.2"]),
            ("Carbohydrate (g)", ["60.3", "18.1"]),
            ("Total Fat (g)", ["25.6", "7.7"]),
            ("Dietary Fibre (g)", ["2.1", "0.6"]),
        ]
        let image = try #require(LabelImage.render(rows: rows, barcode: "4006381333931"))

        let result = try await VisionImageScanner.scan(image)

        #expect(result.barcodes == [try #require(GTIN("4006381333931"))])
        let label = try #require(result.label, "text was: \(result.textLines)")
        #expect(label.basis == .per100g)
        #expect(label.kilocalories == dec("502"))
        #expect(label.protein == dec("7.2"))
        #expect(label.carbohydrates == dec("60.3"))
        #expect(label.fat == dec("25.6"))
        #expect(label.fiber == dec("2.1"))
        #expect(label.servingSizeGrams == dec("30"))
    }

    @Test func photoWithoutLabelOrBarcodeFindsNothing() async throws {
        let image = try #require(LabelImage.render(rows: [("Fresh from the farm", [])], barcode: nil))
        let result = try await VisionImageScanner.scan(image)
        #expect(result.barcodes.isEmpty)
        #expect(result.label == nil)
    }
}

/// Draws black text rows (label + right-aligned value columns) and an optional EAN-13.
enum LabelImage {
    static let width = 1400
    static let rowHeight = 90

    static func render(rows: [(String, [String])], barcode: String?) -> CGImage? {
        let barcodeHeight = barcode == nil ? 0 : 320
        let height = 80 + rows.count * rowHeight + barcodeHeight + 80
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let font = CTFontCreateWithName("Helvetica" as CFString, 46, nil)
        for (index, row) in rows.enumerated() {
            let y = CGFloat(height - 80 - (index + 1) * rowHeight + 25)
            draw(row.0, at: CGPoint(x: 60, y: y), font: font, in: context)
            for (column, value) in row.1.enumerated() {
                draw(value, at: CGPoint(x: CGFloat(720 + column * 340), y: y), font: font, in: context)
            }
        }
        if let barcode { drawEAN13(barcode, in: context, origin: CGPoint(x: 260, y: 80)) }
        return context.makeImage()
    }

    private static func draw(_ text: String, at point: CGPoint, font: CTFont, in context: CGContext) {
        let attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: CGColor(red: 0, green: 0, blue: 0, alpha: 1),
        ]
        guard let string = CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary) else { return }
        let line = CTLineCreateWithAttributedString(string)
        context.textPosition = point
        CTLineDraw(line, context)
    }

    // EAN-13 encoding tables (GS1 General Specifications).
    private static let left: [[String]] = [
        ["0001101", "0011001", "0010011", "0111101", "0100011", "0110001", "0101111", "0111011", "0110111", "0001011"], // L
        ["0100111", "0110011", "0011011", "0100001", "0011101", "0111001", "0000101", "0010001", "0001001", "0010111"], // G
    ]
    private static let right = ["1110010", "1100110", "1101100", "1000010", "1011100", "1001110", "1010000", "1000100", "1001000", "1110100"]
    private static let parity = ["LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG", "LGGLLG", "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL"]

    private static func drawEAN13(_ code: String, in context: CGContext, origin: CGPoint) {
        let digits = code.compactMap(\.wholeNumberValue)
        guard digits.count == 13 else { return }
        var bits = "101"
        for (i, digit) in digits[1...6].enumerated() {
            let set = Array(parity[digits[0]])[i] == "L" ? 0 : 1
            bits += left[set][digit]
        }
        bits += "01010"
        for digit in digits[7...12] { bits += right[digit] }
        bits += "101"
        let module: CGFloat = 9
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for (i, bit) in bits.enumerated() where bit == "1" {
            context.fill(CGRect(x: origin.x + CGFloat(i) * module, y: origin.y, width: module, height: 260))
        }
    }
}
