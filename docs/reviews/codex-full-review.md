# Full Code Review — 2026-11-16

## Scope

Reviewed the app against `docs/CODEBASE_MAP.md` §4, the PRD, accepted ADRs, and
the two Codex branches currently checked out. No production code was changed.

## Findings

### P1 — History swipe Delete opens the editor instead of initiating deletion

- **File + line:** `App/HistoryView.swift:45`
- **Problem:** The destructive swipe action assigns `editingMeal`, the same state
  used by Edit, rather than a pending-delete state.
- **Why it matters:** A full destructive swipe presents Edit Meal and requires a
  second delete path. This violates the visible action's label and makes deletion
  appear broken.
- **Suggested fix:** Add a distinct `mealPendingDeletion` state and a
  `confirmationDialog` in `HistoryView`; call `store.delete` only after confirmation.

### P2 — Editing starts from the most recently used amount, not the meal amount

- **File + line:** `App/EditMealView.swift:25`; `App/AmountEntryView.swift:103-116`
- **Problem:** The edit sheet creates `AmountEntryView`, whose setup intentionally
  loads `store.lastAmount(for:)`; it receives no initial amount for the selected
  historical meal.
- **Why it matters:** Editing an older meal can silently show a different amount,
  increasing the chance that the user saves an unintended replacement.
- **Suggested fix:** Add an optional `initialAmount` to `AmountEntryView` and pass
  EditMealView's draft `amount`; retain last-used behavior only for new logs.

### P3 — Goal validation permits implausible targets

- **File + line:** `App/TodayView.swift:62-65`
- **Problem:** Validation requires only a positive value and accepts values such as
  18 kcal/day.
- **Why it matters:** The UI accepts an obvious accidental value and then presents
  misleading progress.
- **Suggested fix:** Define product-approved ranges (for example, calorie and macro
  limits) in the domain layer, validate them in `MealStore`, and test the bounds.

### P3 — New views are difficult to maintain and review

- **File + line:** `App/EditMealView.swift:11-29`; `App/TodayView.swift:31-66`
- **Problem:** Several declarations and view bodies are packed into one-line,
  semicolon-separated statements.
- **Why it matters:** This differs from the project style and obscures control flow,
  especially around destructive actions and validation.
- **Suggested fix:** Reformat into conventional SwiftUI declarations and small,
  named helper methods.

### P3 — ADR inaccurately describes Decimal JSON encoding

- **File + line:** `docs/adr/ADR-014-daily-tracking.md:24-25`
- **Problem:** It says `Decimal` values are stored as text. `JSONEncoder` encodes
  the goal payload as JSON numbers.
- **Why it matters:** The data does round-trip correctly, but the ADR is the
  architecture record and should accurately describe the on-disk format.
- **Suggested fix:** State that the JSON payload uses JSON numeric values and note
  the tested exact Decimal round-trip.

### P3 — Full-PRD progress does not match the stated weighted calculation

- **File + line:** `docs/PROJECT_STATUS.md:12,20-30`
- **Problem:** The table reports ~49%, but applying the listed weights and
  completion percentages yields about 46.5%.
- **Why it matters:** Status reporting should be reproducible from its source table.
- **Suggested fix:** Change the value to ~46%/~47%, or document a different formula.

## Positive checks

- No path found that converts AI/OCR output directly into calories; confirmed food
  and amount still go through `NutritionCalculator`.
- Nutrition math and persisted meal values continue to use `Decimal`; no new
  `Double`/`Float` path was found in the daily-tracking work.
- Migration v4 is append-only and meal replacement/deletion reports missing IDs.
- No new network, analytics, secret, or dependency was introduced.

## Verification

- `swift build --build-tests` → Build complete, no Swift warnings.
- `swift test` → passed (XCTest and Swift Testing suites; benchmark remains opt-in).
- `python3 -I -m unittest discover -s tools/etl/tests` → Ran 12 tests, `OK`.
- `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → `BUILD SUCCEEDED`; only the expected App Intents metadata-extraction notice appeared, with no Swift warnings/errors.

## Verdict

Do not merge the daily-tracking branch until the P1 swipe-delete behavior is fixed.
The remaining items are important follow-ups but do not invalidate the tested data
layer or the deterministic nutrition contract.
