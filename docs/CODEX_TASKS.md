# Codex task briefs

Read first: `AGENTS.md`, `docs/WORK_PLAN.md` (rules §4, rubric §5), `docs/PROJECT_STATUS.md`, `docs/AGENT_LOG.md`.
Work in a **git worktree** (not the shared checkout): `git worktree add ../CalorieVision-codex-<id> -b agent/codex/<id> main`.
Claim in `docs/AGENT_LOG.md` before starting. Commit as `PL <plovark@gmail.com>`. No push. Finish with a `DONE` entry (evidence per `AGENTS.md` §5).
Do one task at a time, in the order given. If blocked, park it (WORK_PLAN §4.8) and say why in one line.

## X1 — CI workflow (file only)
- Branch `agent/codex/ci`. Touch only `.github/workflows/ci.yml` and a short `docs/adr/` note if a choice needs one.
- Jobs on macOS: `swift build --build-tests`, `swift test`, `python3 -I -m unittest discover -s tools/etl/tests`, `xcodegen generate` + `xcodebuild … -destination 'platform=iOS Simulator,name=iPhone 17' build`.
- Pin action versions by full commit SHA or exact tag. No secrets, no signing, no network calls beyond fetching packages and tools.
- The workflow must not run unless pushed; do not push. Validate the YAML locally (`python3 -c "import yaml…"` or `actionlint` if installed) and list every command's expected summary line.
- Accept: YAML parses, commands match `AGENTS.md` §5 exactly, reviewer finds no step that needs a secret.

## X2 — Golden vectors JSON
- Branch `agent/codex/golden-vectors`. Touch `tools/` (export script or test helper) and `Tests/CVNutritionTests`.
- Export the existing golden food-and-amount cases to `docs/golden/nutrition-vectors.json` (id, food per-100 g values, amount, expected result). Values come from the calculator and existing tests, never typed by hand. Numbers stay decimal strings, not JSON floats.
- Add a test that loads the JSON and recomputes every vector with `NutritionCalculator`; it must fail if one value changes.
- Add a one-paragraph README in `docs/golden/` saying how Android/Web should consume it.
- Accept: test fails when a vector is edited; JSON round-trips; no Double anywhere on the path.

## X4 — More Indian foods (names/aliases only)
- Branch `agent/codex/indian-foods`. Touch `tools/etl/indian_seed.json`, `tools/etl/tests`, `docs/data-sources.md` if needed.
- Add curated display names and search aliases mapped to **existing** USDA records. No new nutrition values, no new data source.
- For each added food, record which USDA food it maps to and why that is a fair proxy; mark weak proxies `weak` and list them in the DONE entry.
- Target: at least 60 new entries from common Indian home meals (dals, sabzis, breads, rice dishes, snacks, sweets, drinks) plus Hindi and Telugu transliterated aliases for search.
- Accept: Python tests pass; rebuilt DB search finds each new entry by name and one alias; all existing Swift tests still pass; the reviewer spot-checks 10 mappings against the USDA names.
- Park if a mapping would need a value that USDA does not provide.

## X3 — Localization (start only when the log shows C1–C3 `ACCEPTED` and merged)
- Branch `agent/codex/localization`. Move user-facing strings in `App/` to a String Catalog; add `hi` and `te`.
- Do not translate nutrition names from the database. Mark every machine-written translation `needs native review`.
- Accept: app builds, English unchanged, Hindi and Telugu show in the Simulator with the language switched, no clipped text at the largest Dynamic Type.

## X5 — macOS target (start only when C1–C3 are merged)
- Branch `agent/codex/macos`. Add a macOS app target in `project.yml` that reuses the Swift core and shared views.
- Camera/Vision capture screens may be stubbed on macOS with a clear message; logging, search, history, Today, goals, export must work.
- Accept: `xcodebuild` for macOS succeeds with 0 warnings, the app launches, a meal can be logged and appears in Today.

## R-C1 — Review Claude's C1 (settings, export, delete-all)
- Branch to review (read-only, do not edit it): `agent/claude/settings-export`. Use `git diff main...agent/claude/settings-export` and the DONE entry in `docs/AGENT_LOG.md`.
- Scope: `Sources/CVDomain/UserDataExport.swift`, `Sources/CVPersistence/SQLiteUserDataEraser.swift`, `UserDatabase.userTableNames`, `MealStore` (export/erase/`onDataChanged`), `App/SettingsView.swift`, `HealthKitSync.resetAfterErase`, `Tests/CVPersistenceTests/UserDataEraseAndExportTests.swift`, ADR-017.
- Re-run only: `swift build --build-tests`, `swift test` once (expect XCTest 112, 0 failures), iOS build (0 Swift warnings). Do not re-run ×3.
- Check against `docs/WORK_PLAN.md` §5 and answer these specifically: Can erase leave a row behind? Can the export file survive on disk after Settings closes or erase? Does anything in the export change a saved number? Does a failed erase leave the UI showing an empty store? Is the data-loss warning clear enough?
- Output: numbered findings (severity, file:line, fix) and a verdict line `ACCEPTED` / `CHANGES NEEDED (n)` appended to `docs/AGENT_LOG.md` on your own branch (`agent/codex/review-c1`), not on the branch under review.

## R-C2 — Review Claude's C2 (onboarding, privacy manifest, large-text pass)
- Review branch `agent/claude/onboarding-a11y` (read-only; it is stacked on `agent/claude/settings-export`, so review `git diff agent/claude/settings-export...agent/claude/onboarding-a11y`). Do R-C1 first.
- Scope: `App/OnboardingView.swift`, `App/ContentView.swift`, `App/PrivacyInfo.xcprivacy`, `App/WeeklyTrendSection.swift` (one line), ADR-018.
- Re-run only the iOS build (0 Swift warnings); Swift tests are unaffected by this branch (no Sources/Tests change).
- Check: does the privacy manifest match what the code actually uses (grep for UserDefaults, file timestamps, boot time, disk space APIs)? Does onboarding show again after the first finish? Is any claim in onboarding or ADR untrue (e.g. "no network")? Anything that traps a VoiceOver user?
- Output as in R-C1, branch `agent/codex/review-c2`.

## X6 — Import / restore the export file
- Branch `agent/codex/import`. Touch `Sources/CVDomain` (pure import planning), `MealStore` (additive), `App/SettingsView.swift` (an "Import" row using `fileImporter`), tests, a short ADR.
- Input: the JSON written by `UserDataExport` (ADR-017). Reject unknown `formatVersion` with a clear message; never partially import.
- Rules: dry-run summary first ("12 meals, 2 templates, 1 favorite, goal not set"), then user confirms. Import adds meals whose IDs are not already present (never duplicates), templates and favorites likewise; the goal is imported only if the user has none. Saved results are used as-is (never recalculated); meals whose food snapshot is unusable are skipped and listed.
- All or nothing in one transaction. Importing the same file twice changes nothing the second time.
- Accept: round-trip test (export → erase → import → equal at millisecond precision), idempotence test, bad-file tests (wrong version, truncated JSON, wrong types), Simulator walk-through with a real file.

## X7 — Custom household measures
- Branch `agent/codex/custom-measures`. Touch `Sources/CVNutrition` and `Sources/CVPersistence` (migration **v5** `custom_serving`, append-only), `App/AmountEntryView.swift`, tests, ADR.
- The user can add their own measure for a food ("my katori = 180 g", name + grams, 1–5,000 g) and use it like any serving. Stored locally, shown with the built-in measures (ADR-013), editable and deletable. Calculation stays `NutritionCalculator` with grams; Decimal only.
- Custom measures survive reference-data updates (keyed by food id) and are included in the export format only via a new `formatVersion` (do not change version 1).
- Accept: calculation tests (e.g. 1½ × 180 g), validation tests, migration test, Simulator walk-through; the erase test list (`SQLiteUserDataEraser.erasedTables`) updated so the drift test still passes.

## Review fixes for X1 (from Claude's review)
- F1 (medium): `-destination 'platform=iOS Simulator,name=iPhone 17'` will not exist on a `macos-15` runner. Use `-destination 'generic/platform=iOS Simulator'` (build only needs an SDK), keep the local `AGENTS.md` command unchanged.
- F2 (low): add `timeout-minutes: 45` to the job and `concurrency` with `cancel-in-progress: true`; keep `on: push` (no secrets used).
- Note (no change needed): `brew install xcodegen` is unpinned; acceptable for now, record it in the DONE entry as a known drift risk.

## R-C5 — Review Claude's C5 (goal progress on Today)
- Review branch `agent/claude/goal-progress` (read-only; based on `main`; diff `main...agent/claude/goal-progress`).
- Scope: `Sources/CVDomain/GoalProgress.swift`, `App/TodayView.swift` (`total`, `remainingText`), `Tests/CVLogFeatureTests/GoalProgressTests.swift`, ADR-021.
- Re-run: `swift build --build-tests`, `swift test` once (expect 6 new XCTest cases, 0 failures), iOS build (0 warnings).
- Check: any Double in an amount shown as text? Divide-by-zero or negative goal paths? Is "over your goal" wording neutral enough? Does the row still read sensibly to VoiceOver (combined element)?
- Output as in R-C1, branch `agent/codex/review-c5`.

## R-C1b — Review Claude's C1b (display units)
- Review branch `agent/claude/units` (read-only; stacked on `agent/claude/goal-progress`, so diff `agent/claude/goal-progress...agent/claude/units`). Do R-C5 first.
- Scope: `Sources/CVLogFeature/DisplayUnits.swift`, `MealFormatting.amount(units:)`, `MealStore` (`displayUnits`, `setDisplayUnits`), all `App/*` display sites, `SettingsView` Units section, `CalorieVisionApp` persistence, `DisplayUnitsTests`, ADR-022. Note: it edits one line in `App/AmountEntryView.swift` (your X7 file); start X7 from `main` after this merges.
- Re-run: `swift build --build-tests`, `swift test` once (XCTest 118 + 8 = 126 on this branch), iOS build (0 warnings).
- Check: any energy/weight text still hard-coded "kcal"/"g" for food amounts? Is 4.184 / 28.349523125 used with `Decimal` only? Does any stored or exported number change with the setting? Rounding at .5 edges?
- Output as in R-C1, branch `agent/codex/review-c1b`.

## R-C4 — Review Claude's C4 (log/edit a meal at an earlier time)
- Review branch `agent/claude/log-earlier` (read-only; based on `main`; diff `main...agent/claude/log-earlier`).
- Scope: `MealStore.log(at:)` / `edit(at:)` / `validatedTime`, `MealLoggingError` additions, `App/NutritionResultView.swift`, `App/EditMealView.swift`, `Tests/CVLogFeatureTests/LogEarlierTests.swift`, ADR-020.
- Re-run: `swift build --build-tests`, `swift test` once (XCTest should be 118 + 10 new on this branch's base: 112 + 10 = 122, 0 failures), iOS build (0 warnings).
- Check: can a future or >1-year time be saved by any path (UI, Siri intent relog, template log)? Does an edit with an unchanged time ever change the stored time? DST/midnight behaviour of "earlier today"? Anything in the picker flow that surprises the user (default time, 60 s rule)?
- Output as in R-C1, branch `agent/codex/review-c4`.

## R-C3 — Review Claude's C3 (App Intents)
- Review branch `agent/claude/app-intents` (read-only; stacked on `agent/claude/onboarding-a11y`; diff `agent/claude/onboarding-a11y...agent/claude/app-intents`). Do R-C1 and R-C2 first.
- Scope: `App/AppComposition.swift` (moved out of `CalorieVisionApp.swift`; check nothing was lost: in-memory fallback, problems message, widget publish, Health hook, eraser), `App/AppIntents.swift`, `Sources/CVLogFeature/SpokenSummary.swift`, `MealStore` additions, `Tests/CVLogFeatureTests/SpokenSummaryTests.swift`, ADR-019.
- Re-run: `swift build --build-tests`, `swift test` once (expect XCTest 118, 0 failures), iOS build (0 Swift warnings).
- Check: can the "log again" intent add a meal without the confirmation step? Can it run before the store is ready, or twice at once? Does it behave when storage is in the in-memory fallback? Is any spoken sentence wrong or misleading (over/under goal, singular/plural)?
- Output as in R-C1, branch `agent/codex/review-c3`.

## R-X7 — Review Claude's X7 (custom household measures; taken over from Codex)
- Review branch `agent/claude/custom-measures` (read-only; diff `main...agent/claude/custom-measures`).
- Scope: `Sources/CVDomain/CustomMeasure.swift`, `Sources/CVPersistence/SQLiteCustomMeasureRepository.swift` + migration `v5` in `UserDatabase.swift` + eraser list, `CombinedFoodRepository` (custom merge), `MealStore` custom-measure API, `App/AmountEntryView.swift` (My measures + `AddMeasureSheet`), `AppComposition`, tests (`CustomMeasureTests`, `SQLiteCustomMeasureRepositoryTests`), ADR-023.
- Re-run: `swift build --build-tests`, `swift test` once, iOS build (0 warnings).
- Check: is migration v5 append-only and idempotent? Can a bad stored row (non-numeric grams) hide a food or crash? Any Double on the grams path? Can a deleted measure break Today totals or the trend? Name edge cases (emoji, very long, leading digits)?
- Output as in R-C1, branch `agent/codex/review-x7`.

## R-X6 — Review Claude's X6 (import / restore; taken over from Codex)
- Review branch `agent/claude/import-restore` (read-only; diff `main...agent/claude/import-restore`).
- Scope: `Sources/CVDomain/UserDataImport.swift`, `Sources/CVPersistence/SQLiteUserDataImporter.swift`, `MealStore` (`previewImport`, `applyImport`), `App/SettingsView.swift` (import row, `fileImporter`, confirmation), `AppComposition`, `Tests/CVPersistenceTests/UserDataImportTests.swift`, ADR-024.
- Re-run: `swift build --build-tests`, `swift test` once, iOS build (0 warnings).
- Check: can any file contents change an existing meal or goal? Can a hostile file (huge counts, absurd numbers, 10k meals) hang or crash the app? Is the preview text always truthful about what will happen? Security-scoped URL handling (start/stop access)?
- Output as in R-C1, branch `agent/codex/review-x6`.

## R-X8 — Review Claude's X8 (resilient history load)
- Review branch `agent/claude/resilient-load` (read-only; diff `main...agent/claude/resilient-load`).
- Scope: `MealRepository.loadMeals` + `MealLoadResult`, `SQLiteMealRepository.loadMeals`, `MealStore` (init, `refresh`, `applyImport`, `unreadableMessage`), tests (`SQLiteMealRepositoryTests`, `ResilientLoadTests`), ADR-025.
- Re-run: `swift build --build-tests`, `swift test` once, iOS build (0 warnings).
- Check: can a damaged row still leak into totals, trend, export or the widget? Is any code path still calling the strict `allMeals()` where the lenient one is needed (grep)? Is the banner wording safe and honest? Does a damaged row ever get overwritten or deleted by a later write?
- Output as in R-C1, branch `agent/codex/review-x8`.

## R-X4 — Review Claude's X4 (more Indian foods; taken over from Codex)
- Review branch `agent/claude/indian-foods` (read-only; diff `main...agent/claude/indian-foods`). The binary `App/Resources/nutrition.sqlite` was rebuilt with `python3 tools/etl/build_nutrition_db.py` from the local raw USDA zips (no download).
- Do the spot-check from your own brief: pick 10 new entries and compare the display name, aliases and `match` with the USDA name in the database (`SELECT source_name, kcal_per_100g FROM food WHERE fdc_id = ?`). The mapping table is in the DONE log entry.
- Verify: no existing food's nutrition changed (compare with `git show main:App/Resources/nutrition.sqlite`), curated 68 → 131, proxies are named as proxies, Telugu/Hindi transliterations look correct to you (flag any doubt; none was reviewed by a native speaker).
- Re-run: `python3 -I -m unittest discover -s tools/etl/tests` (expect 20), `swift test` once, iOS build.
- Output as in R-C1, branch `agent/codex/review-x4`.

