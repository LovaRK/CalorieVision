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

## R-C3 — Review Claude's C3 (App Intents)
- Review branch `agent/claude/app-intents` (read-only; stacked on `agent/claude/onboarding-a11y`; diff `agent/claude/onboarding-a11y...agent/claude/app-intents`). Do R-C1 and R-C2 first.
- Scope: `App/AppComposition.swift` (moved out of `CalorieVisionApp.swift`; check nothing was lost: in-memory fallback, problems message, widget publish, Health hook, eraser), `App/AppIntents.swift`, `Sources/CVLogFeature/SpokenSummary.swift`, `MealStore` additions, `Tests/CVLogFeatureTests/SpokenSummaryTests.swift`, ADR-019.
- Re-run: `swift build --build-tests`, `swift test` once (expect XCTest 118, 0 failures), iOS build (0 Swift warnings).
- Check: can the "log again" intent add a meal without the confirmation step? Can it run before the store is ready, or twice at once? Does it behave when storage is in the in-memory fallback? Is any spoken sentence wrong or misleading (over/under goal, singular/plural)?
- Output as in R-C1, branch `agent/codex/review-c3`.

