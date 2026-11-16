# CalorieVisionKit

Swift package for CalorieVision: domain types, the deterministic Decimal-based
nutrition calculator, and the meal-logging feature.

> **NOTE:** All values in test fixtures and the demo food catalog are TEST
> VALUES, not real nutrition data. They exist only to verify arithmetic,
> rounding, and the logging flow.

## Build & test

```
swift build
swift test
```

## Targets

- `CVDomain` — `FoodID`, `FoodRecord`, `Serving`, `NutritionAmount`, `NutritionResult`, `MealEntry`.
- `CVNutrition` — `NutritionCalculating` protocol + `NutritionCalculator`.
- `CVLogFeature` — `MealRepository` + `InMemoryMealRepository`, `MealLogger`, `@MainActor @Observable MealStore`.
- `CVNutritionTests` — golden JSON fixtures + rounding unit tests.
- `CVLogFeatureTests` — meal logging / relog tests.

## Dependency rule

- `CVDomain` depends on nothing (system `Foundation` only).
- `CVNutrition` depends only on `CVDomain`.
- `CVLogFeature` depends on `CVDomain` + `CVNutrition`.

## iOS app

The iOS app target lives under `App/` and is generated from `project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen). The generated `.xcodeproj`
is gitignored — `project.yml` is the source of truth.

```
xcodegen generate
xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.2' build
```
