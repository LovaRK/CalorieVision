// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CalorieVisionKit",
    defaultLocalization: "en",
    platforms: [
        .iOS("18.0"),
        .macOS("15.0")
    ],
    products: [
        .library(name: "CalorieVisionKit", targets: ["CVDomain", "CVNutrition"]),
        .library(name: "CVDomain", targets: ["CVDomain"]),
        .library(name: "CVNutrition", targets: ["CVNutrition"]),
        .library(name: "CVLogFeature", targets: ["CVLogFeature"]),
        .library(name: "CVPersistence", targets: ["CVPersistence"]),
        .library(name: "CVCapture", targets: ["CVCapture"]),
        .library(name: "CVRecognition", targets: ["CVRecognition"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.0")
    ],
    targets: [
        .target(name: "CVDomain"),
        .target(name: "CVNutrition", dependencies: ["CVDomain"]),
        .target(
            name: "CVLogFeature",
            dependencies: ["CVDomain", "CVNutrition"],
            resources: [.process("Resources")]
        ),
        // Barcode + nutrition-label capture: pure parsing plus an Apple Vision adapter.
        .target(
            name: "CVCapture",
            dependencies: ["CVDomain"],
            resources: [.process("Resources")]
        ),
        // Recognition cascade (PRD §11): stages, coordinator, Apple Vision classifier stage.
        .target(name: "CVRecognition", dependencies: ["CVDomain"]),
        .target(
            name: "CVPersistence",
            dependencies: [
                "CVDomain",
                .product(name: "GRDB", package: "GRDB.swift")
            ]
        ),
        .testTarget(
            name: "CVNutritionTests",
            dependencies: ["CVNutrition", "CVDomain"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "CVLogFeatureTests", dependencies: ["CVLogFeature", "CVNutrition", "CVDomain"]),
        .testTarget(name: "CVCaptureTests", dependencies: ["CVCapture", "CVDomain", "CVNutrition"]),
        .testTarget(name: "CVRecognitionTests", dependencies: ["CVRecognition", "CVDomain", "CVLogFeature"]),
        .testTarget(
            name: "CVPersistenceTests",
            dependencies: ["CVPersistence", "CVDomain", "CVLogFeature", "CVNutrition"],
            resources: [.copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v6]
)
