import PhotosUI
import SwiftUI
import UIKit
import CVCapture
import CVDomain
import CVLogFeature

/// Scan a packaged food: take or choose a photo of its barcode and/or nutrition
/// table. A barcode you saved before opens the food straight away; otherwise the
/// label is read on-device and you confirm the numbers before anything is saved.
struct ScanView: View {
    /// Called with the food to log (a known barcode or a newly saved label).
    let onFood: (FoodRecord) -> Void

    @Environment(MealStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable {
        case choose
        case reading
        case review(ImageScanResult)
        case nothingFound(ImageScanResult)
        case failed(String)
    }

    @State private var phase: Phase = .choose
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showPhotos = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Scan a packet")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
        // Presented with the modifier (not a PhotosPicker button inside the List):
        // a picker button in a sheet's list can dismiss the whole sheet with it.
        .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                showCamera = false
                if let image { Task { await scan(image) } }
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .choose:
            chooseView
        case .reading:
            ProgressView("Reading the photo…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .review(let result):
            LabelReviewView(
                label: result.label,
                barcode: result.barcodes.first,
                barcodeChecked: result.barcodeDetectionRan,
                onSaved: finish
            )
        case .nothingFound(let result):
            ContentUnavailableView {
                Label("Nothing readable found", systemImage: "barcode.viewfinder")
            } description: {
                Text(nothingFoundMessage(result))
            } actions: {
                Button("Enter the label by hand") { phase = .review(result) }
                    .buttonStyle(.borderedProminent)
                Button("Try another photo") { phase = .choose; photoItem = nil }
            }
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't read the photo", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try again") { phase = .choose; photoItem = nil }
            }
        }
    }

    private var chooseView: some View {
        List {
            Section {
                if cameraAvailable {
                    Button {
                        showCamera = true
                    } label: {
                        Label("Take a photo", systemImage: "camera")
                    }
                }
                Button {
                    showPhotos = true
                } label: {
                    Label("Choose from Photos", systemImage: "photo.on.rectangle")
                }
            } footer: {
                Text("Photograph the barcode, the nutrition table, or both. Everything is read on this iPhone; nothing is uploaded.")
            }
            Section {
                Button {
                    phase = .review(ImageScanResult(barcodes: [], textLines: []))
                } label: {
                    Label("Enter a label by hand", systemImage: "square.and.pencil")
                }
            }
        }
    }

    private func nothingFoundMessage(_ result: ImageScanResult) -> String {
        if let code = result.barcodes.first {
            return "Barcode \(code) is new. No nutrition table was readable, so you can type the values from the label once and the barcode will remember them."
        }
        return "No barcode or nutrition table was found. Try a sharper, well-lit photo taken straight on, or search for the food instead."
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        phase = .reading
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                phase = .failed("That photo couldn't be opened.")
                return
            }
            await scan(image)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func scan(_ image: UIImage) async {
        phase = .reading
        guard let cgImage = image.cgImage else {
            phase = .failed("That photo couldn't be read.")
            return
        }
        do {
            let result = try await VisionImageScanner.scan(cgImage, orientation: image.cgOrientation)
            if let code = result.barcodes.first, let known = store.food(forBarcode: code) {
                finish(known)
            } else if result.label != nil {
                phase = .review(result)
            } else {
                phase = .nothingFound(result)
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func finish(_ food: FoodRecord) {
        dismiss()
        onFood(food)
    }
}

private extension UIImage {
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}

/// The system camera, returning one photo (or nil when cancelled).
struct CameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
