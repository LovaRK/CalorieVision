# CalorieVisionKit

Swift package for CalorieVision: `CVDomain` (domain types) and `CVNutrition`
(deterministic Decimal-based nutrition calculator).

> **NOTE:** All values in the test fixtures are TEST VALUES, not real nutrition
> data. They exist only to verify calculator arithmetic and rounding.

## Build & test

```
swift build
swift test
```

## Targets

- `CVDomain` — `FoodID`, `FoodRecord`, `Serving`, `NutritionAmount`, `NutritionResult`.
- `CVNutrition` — `NutritionCalculating` protocol + `NutritionCalculator`.
- `CVNutritionTests` — golden JSON fixtures + rounding unit tests.

## Dependency rule

- `CVDomain` depends on nothing (system `Foundation` only).
- `CVNutrition` depends only on `CVDomain`.
