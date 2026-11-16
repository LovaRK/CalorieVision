// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CalorieVisionKit",
    platforms: [
        .iOS("18.0"),
        .macOS("15.0")
    ],
    products: [
        .library(name: "CalorieVisionKit", targets: ["CVDomain", "CVNutrition"]),
        .library(name: "CVDomain", targets: ["CVDomain"]),
        .library(name: "CVNutrition", targets: ["CVNutrition"]),
        .library(name: "CVLogFeature", targets: ["CVLogFeature"])
    ],
    targets: [
        .target(name: "CVDomain"),
        .target(name: "CVNutrition", dependencies: ["CVDomain"]),
        .target(name: "CVLogFeature", dependencies: ["CVDomain", "CVNutrition"]),
        .testTarget(
            name: "CVNutritionTests",
            dependencies: ["CVNutrition", "CVDomain"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "CVLogFeatureTests", dependencies: ["CVLogFeature"])
    ],
    swiftLanguageModes: [.v6]
)
