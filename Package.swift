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
        .library(name: "CVNutrition", targets: ["CVNutrition"])
    ],
    targets: [
        .target(name: "CVDomain"),
        .target(name: "CVNutrition", dependencies: ["CVDomain"]),
        .testTarget(
            name: "CVNutritionTests",
            dependencies: ["CVNutrition", "CVDomain"],
            resources: [.copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v6]
)
