# Brief 2 — Independent review of C5, C1b, X7, X6, X8, X4

- **Reviewer:** any agent or person who did **not** write these items. Claude Code wrote all six, so Claude cannot review them. A second Codex session (separate from the Brief 1 session) is fine.
- **Integrator:** Claude Code merges your review log onto `main`; it does not edit your verdicts.
- **Read first:** `docs/briefs/PHASE-5-README.md` (ownership, push gate, verdict words), `AGENTS.md` §4, `docs/WORK_PLAN.md` §5.
- **Worktree:** `git worktree add ../CalorieVision-review-p5 -b agent/<you>/p5-reviews 19701c0` (the code under review is on `main` at or before that commit). Never the shared checkout, never the Brief 1 worktree.

## Rules

- **You do not modify product code.** Your only commits are docs: `docs/AGENT_LOG.md` entries and, optionally, `docs/reviews/p5-<item>.md` attachments. Throwaway probes live in your worktree; commit one only if you keep it as a review artifact. No push, no merge, no remote.
- **Do not accept an item on the author's summary.** The author's `DONE` entry and ADR tell you what was *intended*. Acceptance rests on commands **you** ran, mutations **you** applied, and edge cases **you** chose. Re-derive expected numbers by hand before you run anything.
- **Verdicts:** `ACCEPTED`, `CHANGES_REQUESTED`, `BLOCKED`. Findings are `blocking` or `nonblocking`; any blocking finding means `CHANGES_REQUESTED`. `BLOCKED` means you could not verify and you name what is missing.
- Treat “not exercised in the Simulator” in the author's notes as a gap to close if you can, or to report as an open limit.

## Procedure — per item, one review entry each

1. **Scope:** `git show --stat <commit>`; list files. Check the commit touches only what its ADR says.
2. **Criteria first:** copy the acceptance criteria from the table below into your entry *before* reading the code.
3. **Read the diff** against those criteria. Note architecture issues: `Decimal` only for amounts, no network, no new dependency, migrations append-only, ownership respected, ADR matches behaviour.
4. **Run, reproducibly** (exact commands in your entry, with exit codes and the key output lines):
   - `swift build --build-tests` (0 warnings), `swift test` (full, once; plus the item's own suites alone), `python3 -I -m unittest discover -s tools/etl/tests`, `tools/ci-local.sh` (once at the start and once at the end of the whole review).
   - App/UI items: iOS Simulator build and a hands-on check of the item's screens.
5. **Mutation check (mandatory, at least one per item):** break the implementation as described in the table, confirm a *test* fails, restore with `git checkout -- <file>`, confirm green. If no test fails, that is a blocking finding (the tests do not protect the rule).
6. **Edge cases:** exercise every case in the table with your own probes (a throwaway XCTest in your worktree is fine).
7. **Regression:** `git diff <commit>^ <commit> --stat` against the list of things that must not change; run the neighbouring suites.
8. **Verdict** and, for `CHANGES_REQUESTED`, numbered findings with severity, file:line and the smallest fix.

## The six items

### C5 — goal progress on Today · commit `707269c` · ADR-021
- **Criteria:** a bar and one sentence appear for calories, protein, carbs, fat only when a goal is set; no goal, zero or negative goal → no bar; `remaining`/`isOver` are exact `Decimal`; `fraction` (the only `Double`) is clamped to 0…1 and used only to size the bar; over goal → bar full, orange, sentence "N … over your goal"; fiber shows no bar; macros show one decimal, calories whole; the row reads as one VoiceOver element and the bar is hidden from it.
- **Files:** `Sources/CVDomain/GoalProgress.swift`, `App/TodayView.swift`, `Tests/CVLogFeatureTests/GoalProgressTests.swift`.
- **Edge cases:** goal `nil`/`0`/`-5`; value `0`, exactly the goal, one unit over; `12.4` vs goal `50` (no float drift); very large values; kJ mode (sentence converts); goal set on a day with no meals.
- **Mutation:** change `isOver` to `value >= goal`, or drop the clamp; a test must fail.

### C1b — display units kcal/kJ and g/oz · commit `c71024c` · ADR-022
- **Criteria:** energy shown in kcal or kJ (1 kcal = 4.184 kJ, whole kJ, half-up, `Decimal`); food weights (not macro grams) shown in g or oz (1 oz = 28.349523125 g, two decimals); the preference is stored locally and survives relaunch; **nothing stored or exported changes** with the setting (saved results, Health writes, export JSON, widget, Siri sentences stay kcal/grams); chart plots in the chosen energy unit with an axis label.
- **Files:** `Sources/CVLogFeature/DisplayUnits.swift`, `MealFormatting.swift`, `MealStore.swift`, ~10 files under `App/`, `Tests/CVLogFeatureTests/DisplayUnitsTests.swift`.
- **Edge cases:** values on the half boundary (compute some yourself: pick kcal where kcal×4.184 has a fraction of exactly .5 if one exists, else the nearest); 0; very large kcal; grams 0 and 0.005 oz rounding; switching units back and forth is lossless; export file byte-identical before and after toggling; `grep` for any remaining hard-coded `" kcal"` or `" g"` display of an *energy* or *food weight* in `App/`.
- **Mutation:** change the factor to `4.18`, or round kJ down; a test must fail.

### X7 — custom household measures · commit `57dbb62` · ADR-023
- **Criteria:** the user can add a named weight (1–5,000 g) per food; it becomes a serving `custom:<uuid>` listed after built-in measures; calculation stays grams × per-100 g; name trimmed, 1–40 chars, case-insensitive uniqueness including built-in names; migration `v5` is append-only and a v4 database with data upgrades intact; grams stored as a decimal string; delete-all removes the table; past meals keep their snapshot when a measure is deleted; storage failure never hides the food.
- **Files:** `Sources/CVDomain/CustomMeasure.swift`, `Sources/CVPersistence/SQLiteCustomMeasureRepository.swift`, `UserDatabase.swift` (v5), `SQLiteUserDataEraser.swift`, `Sources/CVLogFeature/CombinedFoodRepository.swift`, `MealStore.swift`, `App/AmountEntryView.swift`, tests.
- **Edge cases:** `180.25`, `0.99`, `5000`, `5000.01`, `1e3`; names with emoji, leading digits, 40 vs 41 characters, double spaces; two foods with the same measure name; a measure whose stored grams string is corrupt (must not crash or hide the food); relog after delete; template referencing a custom measure; build a v4 database by hand (create the file with only migrations v1–v4, add a meal) then open it with the new code.
- **Mutation:** remove the duplicate-name check, or widen the gram range; a test must fail.

### X6 — import / restore · commit `9e51465` · ADR-024
- **Criteria:** preview first, import only after confirmation; only `formatVersion` 1 accepted; unreadable or wrongly typed files rejected with the documented messages and nothing changed; meals/templates/favorites already present are never duplicated or overwritten; the goal is imported only when none exists and only if it passes goal rules; saved results are never recalculated; unusable meals are skipped and named; **all or nothing** in one transaction; importing the same file twice adds nothing; meals with identical timestamps keep their order.
- **Files:** `Sources/CVDomain/UserDataImport.swift`, `Sources/CVPersistence/SQLiteUserDataImporter.swift`, `MealStore.swift`, `App/SettingsView.swift`, `Tests/CVPersistenceTests/UserDataImportTests.swift`.
- **Edge cases (hostile input):** 10,000 meals; duplicate ids inside the file; negative or absurd numbers (`1e308`, `-1`, `NaN` as a string); `createdAt` in the future or year 1970; a template whose items reference unknown foods; a 50 MB file; deeply nested JSON; valid JSON of another shape; an export from this app edited by hand. Each must finish quickly, never crash, never partially import. Also check the security-scoped URL is released.
- **Mutation:** change the plain `INSERT` to `INSERT OR IGNORE` (the rollback test must fail), or skip the version check.

### X8 — one damaged meal must not hide the history · commit `1f33736` · ADR-025
- **Criteria:** `loadMeals()` returns readable meals plus the ids of unreadable rows; damaged rows are skipped **not deleted**; the strict `allMeals()` still throws; the store shows the banner with the count and the first id and keeps showing it while rows stay damaged; logging, editing, deleting other meals still works; totals, trend, export and widget use readable meals only.
- **Files:** `Sources/CVDomain/MealRepository.swift`, `Sources/CVPersistence/SQLiteMealRepository.swift`, `MealStore.swift`, tests.
- **Edge cases:** bad id, broken JSON in each of `food_snapshot`, `amount`, `result`; `NULL` columns; 1 vs many damaged rows (wording); every damaged row; a damaged row sharing a timestamp with good ones; run `grep -rn "allMeals()" Sources App` and justify every remaining caller.
- **Mutation:** make `loadMeals()` rethrow on the first bad row, or delete the bad row; a test must fail.

### X4 — 63 more curated foods · commit `0b3e672` · `docs/data-sources.md`, ADR-009
- **Criteria:** every new entry points at an existing USDA record by `fdc_id` and adds **no nutrition numbers**; every proxy is labelled in its name and has a `note`; the rebuilt database has the same 12,863 foods with **zero changed nutrition values and no lost servings**; curated count 68 → 131; each alias is unique and finds its food first with the app's real search query; seed keeps its one-line-per-entry style.
- **Files:** `tools/etl/indian_seed.json`, `App/Resources/nutrition.sqlite` (binary), `tools/etl/tests/test_seed_integrity.py`, `docs/data-sources.md`.
- **Do yourself:** (1) compare `git show 0b3e672^:App/Resources/nutrition.sqlite` with the new one table by table; (2) pick **10 new entries yourself, including all 6 `weak` ones**, and compare display name, aliases and `match` with `SELECT source_name, kcal_per_100g FROM food WHERE fdc_id = ?`; (3) rebuild the database from the local raw USDA zips into a temp path (`python3 tools/etl/build_nutrition_db.py --out /tmp/x.sqlite`) and compare its `food` and `serving` tables with the committed file; (4) read the Hindi/Telugu/Tamil/Malayalam search terms and flag any you doubt (no native-speaker review has happened).
- **Edge cases:** an alias that is also a USDA word (`lime`, `date`, `corn`) ranks the curated food first; two curated foods sharing a prefix; searching with extra spaces or capitals; a weak proxy whose energy is far from reality (is the note honest?).
- **Mutation:** add a duplicate alias to the seed; the Python test must fail. Remove a `note` from a weak entry; it must fail.
- **Known:** commit `0b3e672` also contains `tools/export_golden_vectors.py` (picked up by mistake from another agent's work); it is not part of this review.

## Entry template (append to `docs/AGENT_LOG.md` on your branch; one per item)

```
### <date time> · REVIEW · <you>
- Item: <C5|C1b|X7|X6|X8|X4> — commit <hash>, ADR-<n>
- Criteria checked: <each criterion → met / not met, with the evidence line>
- Commands (exit code, key output): <exact commands>
- Mutation: <what you broke> → <test that failed> → restored, green again
- Edge cases probed: <list, each with result>
- Regressions / architecture: <findings or "none found by <how>">
- Findings: <N> blocking, <N> nonblocking — <numbered: severity, file:line, smallest fix>
- Not verified: <what you could not check and why>
- Verdict: ACCEPTED | CHANGES_REQUESTED | BLOCKED
```

## Deliverables

- Six entries as above, plus a closing table (item → verdict → blocking findings) and the `tools/ci-local.sh` result at start and end.
- Blocking findings go back to the author (Claude Code) on a `agent/claude/p5-fix-<item>` branch; you re-review **only** the changed lines and the affected test, then update the verdict in a new entry.
- Progress: the six items are already inside the 61%. A `CHANGES_REQUESTED` with a blocking finding removes that item's points until fixed and re-accepted.
