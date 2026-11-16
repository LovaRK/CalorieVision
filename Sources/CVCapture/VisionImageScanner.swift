import CoreGraphics
import ImageIO
import CVDomain
import Vision

/// What one photo contained: valid product barcodes and text rows.
public struct ImageScanResult: Sendable, Equatable {
    public var barcodes: [GTIN]
    public var textLines: [String]
    /// False when barcode detection could not run (for example in the iOS Simulator,
    /// which has no barcode detector). Text reading still happens.
    public var barcodeDetectionRan: Bool

    public init(barcodes: [GTIN], textLines: [String], barcodeDetectionRan: Bool = true) {
        self.barcodes = barcodes
        self.textLines = textLines
        self.barcodeDetectionRan = barcodeDetectionRan
    }

    /// The label parsed from `textLines`, if the photo shows a nutrition table.
    public var label: ParsedNutritionLabel? { NutritionLabelParser.parse(lines: textLines) }
}

/// On-device barcode detection and text recognition with Apple Vision.
/// Nothing leaves the device (PRD offline contract).
public enum VisionImageScanner {
    /// `orientation` is how the photo should be rotated for display (phone photos
    /// are often stored sideways); Vision reads the text upright with it.
    ///
    /// A barcode-detector failure does not fail the scan: the label text is still read.
    /// Only a text-recognition failure throws.
    public static func scan(_ image: CGImage, orientation: CGImagePropertyOrientation = .up) async throws -> ImageScanResult {
        var barcodes: [GTIN] = []
        var barcodeDetectionRan = true
        do {
            var barcodeRequest = DetectBarcodesRequest()
            barcodeRequest.symbologies = [.ean13, .ean8, .upce, .itf14]
            let codes = try await barcodeRequest.perform(on: image, orientation: orientation)
            var seen = Set<GTIN>()
            barcodes = codes.compactMap { $0.payloadString.flatMap(GTIN.init) }.filter { seen.insert($0).inserted }
        } catch {
            barcodeDetectionRan = false
        }

        var textRequest = RecognizeTextRequest()
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = false
        let observations = try await textRequest.perform(on: image, orientation: orientation)
        let fragments = observations.compactMap { observation -> TextFragment? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox.cgRect
            return TextFragment(
                text: text, minX: Double(box.minX), minY: Double(box.minY),
                maxX: Double(box.maxX), maxY: Double(box.maxY)
            )
        }
        return ImageScanResult(
            barcodes: barcodes,
            textLines: TextLayout.lines(from: fragments),
            barcodeDetectionRan: barcodeDetectionRan
        )
    }
}
