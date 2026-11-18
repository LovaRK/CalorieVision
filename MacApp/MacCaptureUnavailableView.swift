import SwiftUI
import CVDomain

/// macOS has no iPhone camera pipeline in this release. Search and manual logging
/// remain available; this sheet makes the unavailable feature explicit.
struct ScanView: View {
    let onFood: (FoodRecord) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView(
            "Packet scanning is available on iPhone",
            systemImage: "camera.slash",
            description: Text("Search for the food or enter its nutrition label on your iPhone.")
        )
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}

/// macOS deliberately does not expose the iPhone-only meal-photo classifier.
struct RecognizeMealView: View {
    struct PhotoLabel {
        let id: String
        let displayName: String
    }

    let onFood: (FoodRecord, PhotoLabel?) -> Void
    let onSearchInstead: (PhotoLabel?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView(
            "Meal photos are available on iPhone",
            systemImage: "camera.slash",
            description: Text("Search for the food to log it on this Mac.")
        )
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
