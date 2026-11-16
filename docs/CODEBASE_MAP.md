# Codebase map & full-review guide

For any agent doing a top-to-bottom review (Codex, Claude Code, DeepSeek Harness, OpenCode, Antigravity).

## 0. Where the project is

- **Repository (open the agent HERE):** `/Users/ramakrishna/Desktop/iOSApps/CalorieVision`
- Not `/Users/ramakrishna/Desktop/Resume` — that folder is unrelated (resume files).
- Start command example: `cd /Users/ramakrishna/Desktop/iOSApps/CalorieVision && codex`
- Read order: `AGENTS.md` → `docs/PRD.md` → `docs/PROJECT_STATUS.md` → `docs/AGENT_LOG.md` → this file → `docs/adr/*`
- `.xcodeproj` is generated (`xcodegen generate`), never edited or committed.
- Raw USDA files in `tools/etl/data/raw/` are large source inputs; don't review them line by line.

## 1. Read-through order (≈ 60 source files)

| # | Area | Files | What to check |
|---|---|---|---|
| 1 | Domain types | `Sources/CVDomain/*.swift` | Value types, Codable shapes, no UI/network imports |
| 2 | Nutrition math | `Sources/CVNutrition/NutritionCalculator.swift`, `HouseholdMeasures.swift` | Decimal only, half-up rounding, no estimated values (ADR-005, ADR-013) |
| 3 | App logic | `Sources/CVLogFeature/MealStore.swift` (+ `MealLogger`, `AmountParsing`, `MealFormatting`, `CombinedFoodRepository`) | Errors surfaced, not swallowed; all-or-nothing templates; edit/delete |
| 4 | Storage | `Sources/CVPersistence/UserDatabase.swift` (migrations v1–v4), `SQLite*Repository.swift` | Append-only migrations, exact Decimal round-trip, file protection |
| 5 | Packet scanning | `Sources/CVCapture/*` | Parser never guesses; barcode GTIN check digit |
| 6 | Photo recognition | `Sources/CVRecognition/*` | Allow-list only, bounded memory boost, honest failure (ADR-011/012) |
| 7 | Screens | `App/*.swift` | Flows below; accessibility; error display |
| 8 | Data build | `tools/etl/build_nutrition_db.py`, `indian_seed.json` | Licences, no invented values, deterministic output |
| 9 | Tests | `Tests/**`, `tools/etl/tests/` | Coverage gaps vs PRD §8 |

## 2. Main flows (App → logic → storage)

| Flow | Screens | Logic | Storage |
|---|---|---|---|
| Search & log | `LogFlowView` → `AmountEntryView` → `NutritionResultView` | `MealStore.log` → `MealLogger` → `NutritionCalculator` | `SQLiteMealRepository` |
| Packet label/barcode | `ScanView` → `LabelReviewView` | `VisionImageScanner`, `NutritionLabelParser`, `LabelFoodBuilder`, `MealStore.saveUserFood` | `SQLiteUserFoodRepository` |
| Meal photo | `RecognizeMealView` | `RecognitionCoordinator` → `AppleImageClassifierStage` → `FoodSuggestionResolver` (+ memory) | `SQLitePersonalMemoryRepository` |
| Favorites/recents/templates | `LogFlowView`, `HistoryView` | `MealStore` | `SQLitePersonalMemoryRepository` |
| Today & goals | `TodayView` | `MealStore.todaySummary`, `saveDailyGoal` | `SQLiteDailyGoalRepository` |
| Edit/delete | `HistoryView` → `EditMealView` | `MealStore.edit/delete` | `SQLiteMealRepository.replace/delete` |
| App start | `CalorieVisionApp` (composition root) | — | `meals.sqlite` (user), `nutrition.sqlite` (bundled, read-only) |

## 3. Verify (run these; paste summary lines as evidence)

```bash
swift build --build-tests
swift test
python3 -I -m unittest discover -s tools/etl/tests
xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build
```

Expected today: 0 warnings; XCTest 89 / 0 failures; Swift Testing 50 passed (+1 opt-in benchmark); Python 12 OK.

## 4. Review checklist

- [ ] Any path where a calorie number comes from AI/OCR without a user-chosen food + amount?
- [ ] Any `Double`/`Float` in nutrition math or storage?
- [ ] Any swallowed `try?` that hides a data failure from the user?
- [ ] Any network call, analytics, or third-party SDK?
- [ ] Migrations append-only; old databases upgrade with data intact?
- [ ] PRD §8 acceptance criteria each backed by a test or a recorded manual check?
- [ ] Accessibility: labels, Dynamic Type, VoiceOver order on key screens
- [ ] Code style consistent (no packed one-line views)
- [ ] Concrete suggestions: file + line + why + suggested change

## 5. Known open issues (from review 2026-11-16, see AGENT_LOG)

1. History swipe "Delete" opens the editor instead of deleting; full swipe opens Edit
2. Editing an older meal's amount opens at the food's *latest* amount, not that meal's
3. Daily goals accept unrealistic values (e.g. 18 kcal); no min/max check
4. `EditMealView.swift` / `TodayView.swift` are packed into long one-line statements
5. ADR-014 says goals are stored "as text"; they are JSON numbers (values round-trip exactly)
6. PROJECT_STATUS overall % after daily tracking overstated (≈ 46%, not 49%)
7. Today shows totals only — no today's meal list, no remaining/progress bar; weekly trend not built
8. The amount sheet inside Edit Meal has no Cancel button (swipe down only)
