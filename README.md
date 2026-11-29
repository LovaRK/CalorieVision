# CalorieVision

**Photo-assisted calorie and nutrition tracker for iPhone, built natively in Swift and SwiftUI.**

Snap or search a meal, choose a real-life portion, and see calories, protein, carbs, fat and fiber add up against your daily goals. It works fully offline and your data stays on the device.

<p align="center">
  <img src="docs/screenshots/calorievision-demo.gif" width="300" alt="CalorieVision demo">
</p>

![CalorieVision screens](docs/screenshots/showcase-strip.png)

## Features

| | |
|---|---|
| **Today dashboard** | Calories and macros against daily goals, with progress bars and a 7-day calorie trend (Swift Charts) |
| **Fast food search** | 131 curated Indian and everyday foods (idli, dosa, biryani, dal, roti and more) backed by USDA FoodData Central, with Hindi, Telugu, Tamil and Malayalam search terms |
| **Photo and label scan** | Take a meal photo for on-device **Vision** food suggestions, or scan a nutrition label with OCR. The app suggests and you confirm, so calories always come from food data, never from a guess |
| **Real-life portions** | Servings, grams, half pieces, katori, cups and tablespoons, plus your own saved measures ("my katori = 180 g") |
| **Precise nutrition engine** | `Decimal`-based calculator with defined rounding, verified by golden-data tests that other platforms share |
| **History and relog** | Every meal stays saved. Relog in one tap, edit, delete, or log a meal for an earlier time |
| **Apple ecosystem** | HealthKit sync (opt-in), a Home Screen widget (WidgetKit), Siri and Shortcuts through App Intents, and a macOS app target |
| **Privacy first** | No account and no uploads. Includes a privacy manifest, plus data export and delete-all in Settings |

## Example: how a meal is calculated

Masala dosa, 1 small serving (113 g), at 184 kcal per 100 g:

```
113 g × 184 kcal / 100 g = 208 kcal   ·   protein 6.2 g · carbs 34.8 g · fat 4.8 g · fiber 2.5 g
```

Today's sample day (idli, sambar, coffee, chicken biryani, banana) adds up to **794 of 2,000 kcal**, with protein 40.8 of 90 g.

## Tech stack

- **Swift 6 (strict concurrency), SwiftUI and Observation** (`@Observable` stores), with UIKit where needed
- **Clean, modular architecture** in local Swift packages with a strict dependency rule:
  - `CVDomain`: pure domain types (`FoodRecord`, `NutritionAmount`, `MealEntry`, goals)
  - `CVNutrition`: the deterministic `Decimal` nutrition calculator
  - `CVLogFeature`: meal logging, `MealStore`, personal memory (favorites, templates, corrections)
  - `CVPersistence`: offline **GRDB / SQLite** storage with append-only migrations
  - `CVCapture` and `CVRecognition`: camera, PhotosUI and a **Vision** recognition cascade
- **Apple frameworks:** Vision, HealthKit, WidgetKit, App Intents, Swift Charts, PhotosUI
- **Quality:** unit tests, golden-vector fixtures, Swift strict concurrency, a CI workflow, and XcodeGen (`project.yml` is the source of truth)

## Build and run

```bash
swift build && swift test            # packages and tests
xcodegen generate                    # generate the Xcode project
xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Data

Nutrition values in the app's food database come from **USDA FoodData Central** (public domain, CC0). See [docs/data-sources.md](docs/data-sources.md). Values in unit-test fixtures are test values, used only to check arithmetic and rounding.

---

Built by **Lova Rama Krishna Pothagani**, Senior iOS Engineer · [LinkedIn](https://www.linkedin.com/in/lova-rama-krishna-pothagani-a7025733/) · [GitHub](https://github.com/LovaRK)
