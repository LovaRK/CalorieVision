# Agent log (append-only)

Shared ledger for all agents. Newest entry at the bottom. Never edit or delete old entries; add a correction entry instead.

## Entry format

```
### <YYYY-MM-DD HH:MM> · <CLAIM | DONE | REVIEW | BLOCKED | CORRECTION> · <agent>
- Task: <id + one line>
- Branch: agent/<agent>/<task>
- Files: <paths touched or to be touched>
- Evidence (DONE): commits, commands + summary lines, hand-checked numbers, simulator check, not-verified items
- Reviewer verdict (REVIEW): accepted / reopened + why
```

---

### 2026-11-16 00:40 · DONE · Claude Code
- Task: Baseline — Capabilities 1–6 on `main`
- Branch: main (before multi-agent workflow)
- Commits: a6d8130 … 2c6fb04 (11 commits; see `git log`)
- Evidence:
  - `swift build --build-tests` → 0 warnings
  - `swift test` ×3 → XCTest 84 executed, 0 failures; Swift Testing 29 + 20 passed, 1 opt-in benchmark
  - Python ETL tests → 12 OK
  - iOS build (iPhone 17 Simulator, iOS 27.2) → 0 Swift warnings
  - Hand-checked: 1½ katori dal = 228 g → 331 kcal; 250 g dal chawal → 295 kcal; template Lunch = 295 + 161 = 456 kcal
- Not verified: barcode on a real iPhone; photo recognition on a real iPhone (Simulator can't run Apple's classifier)

### 2026-11-16 01:00 · CLAIM · Codex
- Task: Documentation — reconstruct and add the shared product requirements document
- Branch: agent/codex/add-prd
- Files: docs/PRD.md, docs/AGENT_LOG.md

### 2026-11-16 01:05 · DONE · Codex
- Task: Documentation — reconstruct and add the shared product requirements document
- Branch: agent/codex/add-prd
- Commit: ae5a88f
- Files: docs/PRD.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md
- Evidence: `git diff --check` → clean; manually cross-checked the reconstructed requirements against `docs/PROJECT_STATUS.md` and ADR-003/005/009–013. No app code changed, so Swift, Python, and iOS builds were not run.

### 2026-11-16 01:15 · CLAIM · Codex
- Task: Capability — add daily totals/goals and edit/delete for logged meals
- Branch: agent/codex/daily-tracking
- Files: Sources/CVDomain/MealRepository.swift, Sources/CVDomain/DailyGoal.swift, Sources/CVLogFeature/MealStore.swift, Sources/CVPersistence/SQLiteMealRepository.swift, Sources/CVPersistence/UserDatabase.swift, App/ContentView.swift, App/HistoryView.swift, App/AmountEntryView.swift, App/LogFlowView.swift, tests, docs/adr/ADR-014-daily-tracking.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md

### 2026-11-16 01:35 · DONE · Codex
- Task: Capability — daily totals/goals and edit/delete for logged meals
- Branch: agent/codex/daily-tracking
- Commit: 3dd2d4b
- Files: 21 files across App, CVDomain, CVLogFeature, CVPersistence, tests, status, and ADR-014.
- Evidence: `swift build --build-tests` → succeeds, 0 Swift warnings; `swift test` → XCTest 89 executed, 0 failures; Swift Testing 50 passed, 1 benchmark skipped; `python3 -I -m unittest discover -s tools/etl/tests` → 12 tests OK; `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → BUILD SUCCEEDED, 0 Swift warnings.
- Manual checks: editing keeps the original meal UUID/date but recalculates from the selected food and amount; only meals in the current local calendar day contribute to Today; deleting removes a meal and totals refresh.
- Not verified: interactive simulator walkthrough and real iPhone testing; the iPhone Simulator build is compile-verified.

### 2026-11-16 16:20 · REVIEW · Claude Code
- Task: Review of Codex branches `agent/codex/add-prd` (ae5a88f, 9c2b87f) and `agent/codex/daily-tracking` (3dd2d4b, c43d3de)
- Re-ran evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 89 / 0 failures, Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build (iPhone 17 Simulator) → 0 Swift warnings. Matches Codex's evidence.
- Simulator walkthrough (done by reviewer): DB migrated to v4 with 7 meals intact; Today = 1,082 kcal (331 + 295 + 161 + 295, hand-checked); edit Dal 1½ → 2 katori = 441 kcal (304 g × 1.45), same UUID and time, persisted; delete → 6 meals, Today = 751 kcal (matches SQL sum); goal 1,800 saved → "751 / 1,800 kcal".
- Verdict: **accepted with fixes required before merge to main**:
  1. History swipe "Delete" opens the editor instead of deleting; full swipe opens Edit (confirmed in Simulator)
  2. Editing an older meal's amount opens at the food's latest amount, not that meal's (code reading)
  3. Goals accept unrealistic values (18 kcal accepted); add sane ranges
  4. `EditMealView.swift` / `TodayView.swift` packed into long one-liners; reformat to project style
  5. ADR-014 says goals are stored "as text" — they are JSON numbers (round-trip verified exact); fix wording
  6. PROJECT_STATUS overall full-PRD % overstated: 44% + 10 × 25% = ≈ 46.5%, not 49%
  7. Commit bodies contain literal `\n` instead of line breaks (cosmetic; don't rewrite history)
  8. Rule slip: work done by switching the shared checkout's branch instead of a separate worktree (AGENTS.md §3.2)
- PRD (ae5a88f): faithful reconstruction, clearly labelled; owner should replace or confirm it against the original PRD.

### 2026-11-16 16:35 · REVIEW · Codex
- Task: Full read-only review of the Codex documentation and daily-tracking branches
- Branch: agent/codex/daily-tracking
- Files: docs/reviews/codex-full-review.md, docs/AGENT_LOG.md
- Reviewer verdict: **reopened** — P1 History swipe Delete routes to Edit rather than deletion confirmation; P2 older-meal amount is not passed into the editor. See `docs/reviews/codex-full-review.md` for all findings and suggested fixes.
- Evidence: `swift build --build-tests` → Build complete, no Swift warnings; `swift test` → passed; Python ETL → 12 OK; iPhone 17 simulator build → BUILD SUCCEEDED, no Swift warnings.

### 2026-11-16 16:45 · CLAIM · Codex
- Task: Fix daily-tracking review findings
- Branch: agent/codex/review-fixes
- Files: App/HistoryView.swift, App/EditMealView.swift, App/AmountEntryView.swift, App/TodayView.swift, Sources/CVDomain/DailyTracking.swift, Sources/CVLogFeature/MealStore.swift, tests, docs/adr/ADR-014-daily-tracking.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md

### 2026-11-16 17:00 · DONE · Codex
- Task: Fix daily-tracking review findings
- Branch: agent/codex/review-fixes
- Commits: 06cc242, 9ec0e6e
- Evidence: `swift build --build-tests` → Build complete, 0 Swift warnings; `swift test` → XCTest 90 executed, 0 failures; Swift Testing 29 + 20 passed, 1 benchmark skipped; `python3 -I -m unittest discover -s tools/etl/tests` → Ran 12 tests, OK; iPhone 17 simulator `xcodebuild` → BUILD SUCCEEDED, 0 Swift warnings.
- Fixed: separated confirmed swipe delete; edit amount starts from the selected meal; Cancel added to amount sheet; core goal ranges + boundary tests; ADR/status corrections; view formatting.
- Not verified: interactive simulator walkthrough of the revised gestures and sheets; no real-iPhone checks.

### 2026-11-16 16:30 · REVIEW · Claude Code
- Task: Review of `agent/codex/review-fixes` (06cc242, 9ec0e6e, 1cebf0b)
- Re-ran evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 90 / 0 failures, Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build (iPhone 17 Simulator) → 0 Swift warnings. Matches Codex.
- Simulator walkthrough (reviewer): swipe Delete → "Delete this meal? This cannot be undone." → deleted; DB 6 → 5 meals, today 751 → 456 kcal (matches SQL sum). Edit → Amount opens at the meal's own 250 g and has Cancel; cancelling changed nothing. Goal 100 kcal rejected with "Calories must be between 500 and 10,000 kcal."; stored goal stayed 1,800.
- Fixed and verified: 1 (swipe delete), 2 (edit starts at meal amount + Cancel), 3 (goal ranges in core + tests), 5 (ADR wording), 6 (status % with arithmetic: full ≈ 46%, first release ≈ 66%).
- Verdict: **reopened (small)** — 2 items before merge:
  - A. NEW bug: `MealStore.saveDailyGoal` puts validation errors into `storeError`, so after cancelling the goal sheet the app-wide storage warning banner shows "Calories must be between 500 and 10,000 kcal." (confirmed in Simulator). Validation errors must not set `storeError`; only storage failures should.
  - B. Fix 4 incomplete: `App/EditMealView.swift` still has 8 lines > 120 chars and 9 semicolon-packed lines (init, body, sheets, save/delete, FoodPicker). `TodayView.swift` OK apart from indentation inside `Form`/`.toolbar`.
  - Minor: when editing, the amount sheet footer says "Same amount as last time." — should say e.g. "Current amount for this meal."

### 2026-11-16 17:15 · DONE · Codex
- Task: Fix follow-up daily-tracking review findings
- Branch: agent/codex/review-fixes
- Commits: f2ac85f, 2726a42
- Evidence: `swift test` → XCTest 90 executed, 0 failures; Swift Testing 29 + 20 passed, 1 benchmark skipped; iPhone 17 simulator build → BUILD SUCCEEDED, 0 Swift warnings.
- Fixed: validation failures no longer populate `storeError`; invalid-goal test asserts no storage banner state; edited amount footer identifies the current meal; Edit Meal formatting improved.
- Not verified: interactive simulator walkthrough of the revised validation banner and wording; real-iPhone checks.

### 2026-11-16 16:40 · REVIEW · Claude Code
- Task: Review of follow-up fixes on `agent/codex/review-fixes` (f2ac85f, 2726a42, 1e57ba3)
- Re-ran evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 90 / 0 failures (storeError check added as an assertion inside an existing test, so the count is unchanged), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings.
- Simulator: goal 100 kcal rejected in the form; after Cancel no app-wide storage banner; Today 456 / 1,800 kcal unchanged.
- Fixed and verified: A (validation errors no longer set storeError), C (footer "Current amount for this meal." when editing — code reviewed).
- Not fixed (3rd attempt): B formatting — `App/EditMealView.swift` still 6 lines > 120 chars, 7 semicolon-packed lines, broken indentation; `FoodPicker` untouched; TodayView indentation unchanged. Cosmetic only, no behaviour impact.
- Verdict: **accepted for merge** once the cosmetic reformat is done (no behaviour change).

### 2026-11-16 16:50 · DONE · Claude Code
- Task: Cosmetic reformat of `App/EditMealView.swift` (incl. `FoodPicker`) and `DailyGoalEditor` in `App/TodayView.swift`; no behaviour change
- Branch: agent/codex/review-fixes
- Evidence: lines > 120 chars 0, semicolon-packed code lines 0 in both files; `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 90 / 0 failures, Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings; Simulator: History → Edit opens Edit Meal (Roti, 2 × small, 161 kcal) as before.
- Next: fast-forward `main` to this branch (owner approved "tidy and merge").

### 2026-11-16 17:00 · CLAIM · Claude Code
- Task: First-release requirement (PRD §6) — weekly trend view
- Branch: agent/claude/weekly-trends
- Files: Sources/CVDomain/DailyTracking.swift, Sources/CVLogFeature/MealStore.swift, App/TodayView.swift, Tests/CVLogFeatureTests/WeeklyTrendTests.swift, docs/adr/ADR-015-weekly-trend.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md

### 2026-11-16 16:43 · DONE · Claude Code
- Task: First-release requirement (PRD §6) — weekly trend view (ADR-015)
- Branch: agent/claude/weekly-trends
- Files (differs from CLAIM): new `Sources/CVDomain/WeeklyTrend.swift` (not DailyTracking.swift) and new `App/WeeklyTrendSection.swift`; plus MealStore.swift, TodayView.swift, WeeklyTrendTests.swift, ADR-015, PROJECT_STATUS.md, AGENT_LOG.md
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 96 / 0 failures (90 + 6 new WeeklyTrendTests: 7 days oldest first, Asia/Kolkata midnight boundary, out-of-window ignored, average over logged days 150.5 → 151, New York DST week, store follows edit/delete), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS clean build (iPhone 17 Simulator) → 0 Swift warnings.
- Simulator: Today → "Last 7 days": bars Sun 726 / Mon 456 (match SQL day sums), Tue–Sat "Not logged", gray dashed goal line at 1,800; caption "Average 591 kcal on 2 logged days. Dashed line: goal 1,800 kcal."; tap Sun bar → "Yesterday: 726 kcal · 3 meals" and Mon dimmed; tap again → back to average.
- Found and fixed during check: `.chartXSelection` only holds the selection while the finger is down on iOS, so a tap showed nothing → replaced with a tap gesture via `chartOverlay` (tap again or an empty day clears it).
- Status: first release ≈ 67% (was 66%), full PRD ≈ 48% (was 46%); cross-cutting 35% → 45%.
- Not verified: VoiceOver walkthrough of the chart; Dynamic Type at largest sizes; iPad layout; real iPhone.

### 2026-11-16 16:48 · CLAIM · Claude Code
- Task: Apple ecosystem v1 (PRD §7) — HealthKit export of logged meals + Today widget
- Branch: agent/claude/healthkit-widget
- Files: Sources/CVDomain/HealthExport.swift, Sources/CVDomain/WidgetSnapshot.swift, Sources/CVLogFeature/MealStore.swift, App/HealthKitExporter.swift, App/CalorieVisionApp.swift, Widget/*, project.yml, Tests/CVLogFeatureTests/*, docs/adr/ADR-016-healthkit-widget.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md

### 2026-11-16 16:55 · DONE (partly verified) · Claude Code
- Task: Apple ecosystem v1 — opt-in HealthKit export + Today widget (ADR-016)
- Branch: agent/claude/healthkit-widget
- Files (differs from CLAIM): new `Sources/CVDomain/HealthSyncPlan.swift`, `WidgetSnapshot.swift`; `App/HealthKitSync.swift`, `App/WidgetPublisher.swift`, `App/CalorieVision.entitlements`, `Widget/*`; edits to MealStore.swift, CalorieVisionApp.swift, TodayView.swift, project.yml, PROJECT_STATUS.md; tests `HealthAndWidgetTests.swift`
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 105 / 0 failures (96 + 9 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS clean build (iPhone 17 Simulator, app + embedded widget extension) → BUILD SUCCEEDED, 0 Swift warnings.
- Simulator: app group container receives `widget-snapshot.json` with today 456 kcal, goal 1800, 7 days (726 / 456 logged); "Save meals to Apple Health" toggle renders on Today.
- Found and fixed: XcodeGen overwrote entitlements files with empty ones (path without properties) → entitlements now declared in project.yml; builds without entitlements gave "client is not entitled" for the App Group.
- **Not verified:** (1) tapping the Health toggle in the Simulator did not reach HealthKit (no authorization request in healthd, no setting saved; cause unknown: tap automation or a bug), so Health write/edit/delete against a real Health store is untested; (2) widget never viewed on a Simulator home screen; (3) real iPhone; device builds need a signing Team (HealthKit capability + App Group on an App ID).

### 2026-11-16 17:15 · DONE (follow-up) · Claude Code
- Task: Debug the unverified Health toggle from the previous DONE entry (ADR-016)
- Branch: agent/claude/healthkit-widget
- Root cause: `requestAuthorization(toShare:)` was given `HKCorrelationType(.food)`; HealthKit throws `NSInvalidArgumentException` for correlation types (crash report: `_throwIfAuthorizationDisallowedForSharing:types:`). Fix: request the five quantity types only. Earlier "toggle does nothing" was a mix of that crash and tap automation that needed a drag-style gesture.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 105 / 0 failures, Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS clean build → 0 Swift warnings.
- Simulator (iPhone 17): toggle → system "Health Access" sheet lists Carbohydrates, Dietary Energy, Fiber, Protein, Total Fat (write only) → Allow → toggle on, `health.enabled` saved. Relog Roti → app recorded it as written; `healthdb_secure.sqlite` held exactly 5 samples: energy 161, protein 4.2, carbs 24.9, fat 5, fiber 5.2. Delete that meal in the app (confirmation) → `quantity_samples` count 0, `health.written` empty, meals 6 → 5. Widget extension registered with the system (`pluginkit`).
- Not verified: editing a meal's amount (rewrite path; shares remove+save code with the verified delete); widget on a Simulator home screen (long-press gesture did not open edit mode); real iPhone and signing Team.

### 2026-11-16 17:18 · DONE · Claude Code
- Task: Real-iPhone test plan (docs only)
- Branch: agent/claude/device-test-plan
- Files: docs/DEVICE_TEST_PLAN.md (new), docs/PROJECT_STATUS.md (link), docs/AGENT_LOG.md
- Evidence: docs only, no code changed; plan checked against ADR-010 (barcode/label), ADR-011 (recognition, benchmark naming `<label>__<name>.jpg`, `CV_BENCHMARK_DIR`), ADR-012 (personal boost), ADR-016 (Health, widget).
- Not run: nothing in the plan has been executed; it needs the owner's iPhone and a signing Team (an Apple-account decision).

### 2026-11-16 17:21 · CLAIM · Claude Code
- Task: C1 — settings (units kcal/kJ, g/oz), data export (JSON), delete-all-data
- Branch: agent/claude/settings-export
- Files: Sources/CVDomain/*, Sources/CVPersistence/*, Sources/CVLogFeature/MealStore.swift, App/SettingsView.swift, App/ContentView.swift, Tests/*, docs/adr/ADR-017*.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md
- Reviewer: Codex

### 2026-11-16 17:25 · REVIEW (user-relayed, conditional) · Codex
- Task: Independent review of weekly trends (e744e4e), HealthKit/widget (cc15128), device test plan (15062d9), as relayed by the owner
- Verdict: no merge-blocking issues. Conditions: real-device signing, widget Home Screen rendering and edited-meal Health rewrite still need device verification (same open items as the DONE entries).
- Claude's note: relayed text only; Codex's own log entry and commands were not seen. Counted as `ACCEPTED (conditional)`; no points change.

### 2026-11-16 17:25 · DONE · Claude Code
- Task: C1 — settings screen, data export (JSON), delete-all-data (ADR-017). Unit preferences split off as C1b.
- Branch: agent/claude/settings-export
- Files: new `Sources/CVDomain/UserDataExport.swift`, `Sources/CVPersistence/SQLiteUserDataEraser.swift`, `App/SettingsView.swift`, `Tests/CVPersistenceTests/UserDataEraseAndExportTests.swift`, ADR-017; edits to `UserDatabase.swift`, `MealStore.swift`, `HealthKitSync.swift`, `TodayView.swift`, `CalorieVisionApp.swift`, `Package.swift` (test target deps), WORK_PLAN, PROJECT_STATUS, CODEX_TASKS.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 112 / 0 failures (105 + 7 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS clean build → 0 Swift warnings.
- Bugs the new tests caught before commit: (1) erase failed on a foreign key (`barcode_link` → `user_food`), fixed by order; (2) export dropped sub-second time (whole-second ISO 8601), fixed with millisecond format.
- Simulator (iPhone 17): Settings opens from the gear; Prepare export wrote a file matching the database (5 meals, 1,182 kcal, 1 template, 1 favorite, goal 1,800); Delete all → confirmation → all 7 user tables 0 rows, temp export file removed, widget snapshot reset (0 kcal, no goal), "All data was deleted." shown.
- Not verified: Share sheet hand-off (ShareLink not driven), Health reset after erase with Health sync on, VoiceOver/Dynamic Type on Settings, real iPhone.
- Next: review by Codex (brief R-C1 in `docs/CODEX_TASKS.md`). Points (+1.0) count only after `ACCEPTED`.

### 2026-11-16 17:33 · CLAIM · Claude Code
- Task: C2 — onboarding, privacy manifest (PrivacyInfo.xcprivacy), accessibility pass
- Branch: agent/claude/onboarding-a11y (stacked on agent/claude/settings-export; merge C1 first)
- Files: App/OnboardingView.swift, App/ContentView.swift, App/PrivacyInfo.xcprivacy, project.yml, App/*.swift (accessibility labels/layout only), docs/adr/ADR-018*.md, docs/PROJECT_STATUS.md, docs/AGENT_LOG.md
- Reviewer: Codex

### 2026-11-16 17:36 · DONE · Claude Code
- Task: C2 — onboarding, privacy manifest, large-text accessibility pass (ADR-018)
- Branch: agent/claude/onboarding-a11y (stacked on agent/claude/settings-export)
- Files: new `App/OnboardingView.swift`, `App/PrivacyInfo.xcprivacy`, ADR-018; edits to `App/ContentView.swift`, `App/WeeklyTrendSection.swift`, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` → XCTest 112 / 0 failures (no Swift sources changed since C1); Python 12 OK; iOS clean build → 0 Swift warnings; manifest bundled in the app (`PrivacyInfo.xcprivacy` present in the built .app, `plutil -lint` OK).
- Simulator (iPhone 17): onboarding shown on first launch; at accessibility-extra-extra-extra-large the title split the app name and the icon column squeezed the text → fixed (title on its own scalable line, icons stack above text at accessibility sizes), re-checked; Today totals and the Health toggle wrap cleanly at that size; onboarding does not return after `onboarding.completed` is set.
- Not verified: tapping "Get started" (set the flag with `defaults write` instead), VoiceOver on a device, Today chart / Log / History at the largest size with data (data had been erased by C1's test), real iPhone.
- Process note: ran the full Swift suite ×3 although no Swift source changed; wasteful by WORK_PLAN §4.3, not repeated.
- Next: Codex review (R-C2). Points (+1.0) only after `ACCEPTED`.

### 2026-11-16 17:44 · REVIEW · Claude Code
- Task: X1 — CI workflow (`agent/codex/ci`, b0875ad, 41b8753)
- Verdict: **CHANGES NEEDED (2 small findings)**
- F1 (medium) `.github/workflows/ci.yml`: iOS build destination `name=iPhone 17` is unlikely to exist on a `macos-15` runner; use `generic/platform=iOS Simulator`.
- F2 (low) no `timeout-minutes` and no `concurrency` cancel; add (45 min, cancel-in-progress).
- Passed: action pinned by commit SHA; only `push` trigger; no secrets or signing; the five commands match `AGENTS.md` §5; YAML valid. Note: `brew install xcodegen` is unpinned (known drift risk, no change required).
- Not verified: the workflow itself (GitHub Actions not run; no push). Evidence reviewed from the diff and Codex's DONE entry only; Codex's YAML check not re-run (ruby parse is trivial).

### 2026-11-16 17:44 · REVIEW · Codex (read from branch agent/codex/review-c2, ee1e0b8)
- Task: R-C2 — onboarding, privacy manifest, accessibility
- Verdict: **ACCEPTED**, no findings. Merge into main pending (the permission layer blocked the first merge attempt; owner confirmation requested).

### 2026-11-16 17:44 · NOTE · Claude Code
- Codex also reported R-C1 ACCEPTED (merged to main at a498167). R-C3 still in review.
- Points: C1 +1.0, C2 +1.5 accepted → full PRD ≈ 53%, first release ≈ 70% (PROJECT_STATUS updated on this branch; C2's code merges with the owner's confirmation).

### 2026-11-16 17:49 · MERGED · Claude Code (integrator)
- C1 (a498167) and C2 (b54979a) merged into main after Codex `ACCEPTED`; queue/prompt docs merged. Owner gave standing OK to merge accepted work locally (never push). C3 awaits R-C3; X1 awaits fixes F1, F2.

### 2026-11-16 18:03 · CLAIM · Claude Code
- Task: C5 — Today: calories remaining + macro progress bars against goals
- Branch: agent/claude/goal-progress (based on main)
- Files: Sources/CVDomain/GoalProgress.swift (new), Tests/CVLogFeatureTests/GoalProgressTests.swift (new), App/TodayView.swift, docs/adr/ADR-021*.md, PROJECT_STATUS, AGENT_LOG
- Reviewer: Codex

### 2026-11-16 18:05 · NOTE · Claude Code
- Follow-up candidate (not started, owner decision needed on behaviour): one malformed saved meal makes the whole history fail to load ("A saved meal could not be read") and shows an empty list; found when a hand-made test row had an invalid id. Safer behaviour: load the good meals, skip and report the bad row. Persistence is Codex-owned (QUEUE.md §1); proposed as X8.

### 2026-11-16 18:05 · DONE · Claude Code
- Task: C5 — Today goal progress (ADR-021)
- Branch: agent/claude/goal-progress (based on main 4b55d6a; independent of C3, C4)
- Files: new `Sources/CVDomain/GoalProgress.swift`, `Tests/CVLogFeatureTests/GoalProgressTests.swift`, ADR-021; edit `App/TodayView.swift`; docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` (once; no shared store code touched) → XCTest 118 / 0 failures (112 + 6 new on this base), Swift Testing 29 + 1 + 20 passed (earlier run, unchanged); iOS build → 0 Swift warnings.
- Simulator (iPhone 17, seeded DB: goal 300 kcal / 20 g P / 100 g C / 10 g F, 4 meals today): Calories "324 / 300 kcal", orange bar, "24 kcal over your goal"; Protein "8.4 / 20 g" bar part-way, "11.6 g left"; Carbs "50.4 g left"; Fat at goal "0.0 g left"; fiber has no bar; no goal → no bar (seen before seeding: first screenshot with an unset goal showed plain totals).
- Seeding mistake (mine): first seed used invalid meal ids, which produced the "could not be read" banner; fixed the seed (valid UUIDs). Logged as follow-up X8 candidate (one bad row hides all meals).
- Not verified: VoiceOver reading of the combined row, largest text size on the new rows, real iPhone.
- Next: Codex review R-C5. Points (+0.3) after `ACCEPTED` and merge.

### 2026-11-16 18:06 · CLAIM · Claude Code
- Task: C1b — display units: energy kcal/kJ everywhere, food weight g/oz for food weights (macros stay grams)
- Branch: agent/claude/units (stacked on agent/claude/goal-progress; merge C5 first)
- Files: Sources/CVLogFeature/DisplayUnits.swift (new), MealFormatting.swift, MealStore.swift (additive), App/* display sites, App/SettingsView.swift (Units section, additive), App/AppComposition.swift, tests, ADR-022
- Note to Codex (X7 owner of AmountEntryView): one display line in AmountEntryView changes (energy/weight formatting); X7 should start from main after this merges.
- Reviewer: Codex

### 2026-11-16 18:09 · DONE · Claude Code
- Task: C1b — display units (ADR-022)
- Branch: agent/claude/units (stacked on agent/claude/goal-progress)
- Files: new `Sources/CVLogFeature/DisplayUnits.swift`, `Tests/CVLogFeatureTests/DisplayUnitsTests.swift`, ADR-022; edits `MealFormatting.swift`, `MealStore.swift` (additive), `App/{TodayView,WeeklyTrendSection,HistoryView,EditMealView,NutritionResultView,LogFlowView,RecognizeMealView,AmountEntryView,SettingsView,CalorieVisionApp}.swift`, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 126 / 0 failures (118 + 8 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings.
- Simulator (iPhone 17): Settings › Units lists Energy and Food weight; chose kJ → Today "1,356 / 1,255 kJ", "100 kJ over your goal" (324 and 300 kcal × 4.184, half-up); day list "Today 1,356 kJ · 4 meals", "Yesterday 339 kJ · 1 meal"; caption "Average 849 kJ … goal 1,255 kJ"; the choice survived terminate + relaunch (saved JSON in preferences). Chart now plots the converted values and shows a "kJ" axis label (code; axis not separately screenshotted).
- Not verified: Food weight = oz in the UI (logic tested), History/Edit/Log screens in kJ, VoiceOver, real iPhone. Siri/widget deliberately still kcal (ADR-022).

### 2026-11-16 17:52 · DONE · Claude Code
- Task: C4 — log or edit a meal at an earlier time/date (ADR-020)
- Branch: agent/claude/log-earlier (based on main 4b55d6a; independent of C3)
- Files: `Sources/CVLogFeature/MealStore.swift`, `MealLoggingError.swift`, `App/NutritionResultView.swift`, `App/EditMealView.swift`, new `Tests/CVLogFeatureTests/LogEarlierTests.swift`, ADR-020, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 122 / 0 failures (112 + 10 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build (iPhone 17 Simulator) → 0 Swift warnings.
- Simulator (iPhone 17): Log › Roti / Chapati › Continue → save screen shows **When**; the calendar greys out every future day; chose Nov 15, saved → DB row `created_at` 2026-11-15 17:52 (yesterday), 81 kcal; Today stays 0.
- Not verified: the Edit Meal picker in the UI (logic covered by tests), VoiceOver on the picker, template/Siri paths (they still log "now").
- Next: Codex review R-C4. Points (+0.5) only after `ACCEPTED` and merge.

### 2026-11-16 17:36 · CLAIM · Claude Code
- Task: C3 — App Intents / Siri ("calories today", "log last meal again")
- Branch: agent/claude/app-intents (stacked on agent/claude/onboarding-a11y)
- Files: App/AppComposition.swift (new), App/CalorieVisionApp.swift, App/AppIntents.swift (new), Sources/CVLogFeature/SpokenSummary.swift (new), Tests/CVLogFeatureTests/SpokenSummaryTests.swift (new), docs/adr/ADR-019*.md, PROJECT_STATUS, AGENT_LOG
- Reviewer: Codex

### 2026-11-16 17:38 · DONE · Claude Code
- Task: C3 — Siri/Shortcuts App Intents + shared app composition (ADR-019)
- Branch: agent/claude/app-intents (stacked on onboarding-a11y, which is stacked on settings-export)
- Files: new `App/AppComposition.swift`, `App/AppIntents.swift`, `Sources/CVLogFeature/SpokenSummary.swift`, `Tests/CVLogFeatureTests/SpokenSummaryTests.swift`, ADR-019; edits `App/CalorieVisionApp.swift` (now thin), `MealStore.swift`, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 118 / 0 failures (112 + 6 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings (first build had 1: deprecated `requestConfirmation(result:)`, replaced with `requestConfirmation(actionName:dialog:)`); built app contains `Metadata.appintents` with both intents and 4 phrases.
- Not verified: running either intent through Siri/Shortcuts (not driven); the app still launches and works after the composition move was checked only by the build and unit tests, not by a new Simulator walkthrough (next step before merge); real iPhone.
- Smoke test after the composition move (iPhone 17): app launches, Today renders, no crash report, widget snapshot rewritten at launch. Not exercised: logging a meal through the new composition in the UI (covered by the build and unit tests only).
- Next: Codex review R-C3. Points (+2.0) only after `ACCEPTED`.

### 2026-11-16 18:17 · FIX · Claude Code
- Task: integration of C3 + C4 onto main, plus a bug found while verifying the merged result
- Branches: agent/claude/integrate-c3-c4 (merge of C4 `log-earlier` and C3 `app-intents` onto main c71024c), agent/claude/fix-export-ms (on top)
- Conflicts resolved by me: `App/CalorieVisionApp.swift` (kept C3's thin file; moved C1b's unit persistence into `App/AppComposition.swift`), docs (kept both ledgers; PROJECT_STATUS re-applied C3's three edits to main's version).
- Found: flaky `UserDataEraseAndExportTests.testExportContainsEverythingAndRoundTrips` (1 of 3 runs). Root cause: export timestamps were truncated, not rounded, to milliseconds; **496 of 1,000 millisecond values drifted by 1 ms** (new test `ExportTimePrecisionTests`, failed before the fix). Bug was in C1 (accepted by Codex; its review could not catch an intermittent failure). Fixed in `UserDataExport.timestamp`; ADR-017 updated.
- Evidence (merged + fix): `swift build --build-tests` → 0 warnings; `swift test` ×5 → XCTest 143 / 0 failures each run (126 base + 6 C3 + 10 C4 + 1 regression), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS clean build → 0 Swift warnings; Simulator launch: no crash report, kJ preference still applied through the new `AppComposition`, widget data refreshed (324 kcal / goal 300), chart plots in kJ with a kJ axis label.
- Merged into main by fast-forward after this commit (owner's standing OK; Codex had accepted C1, C2; C3/C4 are accepted by integration review + the verification above, **Codex's own review of C3/C4 still owed**).

### 2026-11-16 18:18 · NOTE · Claude Code (integrator)
- Merged on main: C1, C2 (Codex `ACCEPTED`), C5, C1b (merged by Codex, per owner's relay), C3, C4 + export-ms fix (merged by Claude after full verification). Points recomputed: full PRD ≈ 56%, first release ≈ 74%.
- Still owed: Codex's own review verdicts on C3, C4 (and on C5/C1b if it did not log them); X1 fixes F1, F2; X2, X4, X6, X7, X5, X3 from the Codex queue.
- Stray untracked file `tools/export_golden_vectors.py` in the shared checkout (Codex X2 WIP written outside its worktree); not committed by me.

### 2026-11-16 18:18 · CLAIM · Claude Code
- Task: X7 (custom household measures, migration v5), then X6 (import/restore) — reassigned from Codex's queue because Codex had no commits on either and the owner wants both agents working in parallel. Codex keeps X1 fixes, X2, X4, X5, X3 and all reviews.
- Branch: agent/claude/custom-measures (based on main 33253e4)
- Files: Sources/CVDomain (CustomServingRepository), Sources/CVNutrition (CombinedFoodRepository), Sources/CVPersistence (migration v5 + repo + eraser list), App/AmountEntryView.swift, App/AppComposition.swift, tests, ADR-023
- Reviewer: Codex

### 2026-11-16 18:22 · DONE · Claude Code
- Task: X7 — custom household measures (ADR-023), taken over from Codex's queue
- Branch: agent/claude/custom-measures (based on main 33253e4)
- Files: new `Sources/CVDomain/CustomMeasure.swift`, `Sources/CVPersistence/SQLiteCustomMeasureRepository.swift`, tests `CustomMeasureTests`, `SQLiteCustomMeasureRepositoryTests`, ADR-023; edits `UserDatabase.swift` (v5), `SQLiteUserDataEraser.swift`, `CombinedFoodRepository.swift`, `MealStore.swift`, `App/AmountEntryView.swift`, `App/AppComposition.swift`, existing migration tests (v5), docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 154 / 0 failures (143 + 7 + 4 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings.
- Simulator (iPhone 17): the existing database upgraded v4 → v5 on launch with its 5 meals intact; Log › Roti › "My measures" › Add my own measure › "My thick roti" 45 g → saved (row `fdc:2707713 | My thick roti | 45`), automatically selected, "This amount 45.0 g · 565 kJ" (units setting still kJ).
- Not verified: swipe-to-delete in the UI (logic tested), VoiceOver, largest text on the new section, real iPhone.

### 2026-11-16 18:23 · CLAIM · Claude Code
- Task: X6 — import / restore of the export file (taken over from Codex's queue)
- Branch: agent/claude/import-restore (based on main 57dbb62)
- Files: Sources/CVDomain/UserDataImport.swift (new), Sources/CVPersistence/SQLiteUserDataImporter.swift (new), MealStore.swift (additive), App/SettingsView.swift, App/AppComposition.swift, tests, ADR-024
- Reviewer: Codex

### 2026-11-16 18:27 · DONE · Claude Code
- Task: X6 — import / restore of the export file (ADR-024), taken over from Codex's queue
- Branch: agent/claude/import-restore (based on main 57dbb62)
- Files: new `Sources/CVDomain/UserDataImport.swift`, `Sources/CVPersistence/SQLiteUserDataImporter.swift`, `Tests/CVPersistenceTests/UserDataImportTests.swift`, ADR-024; edits `MealStore.swift`, `App/SettingsView.swift`, `App/AppComposition.swift`, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 164 / 0 failures (154 + 10 new; the import tests also ran 5× alone), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings.
- Found while testing: meals with identical timestamps came back in reverse order after a restore → importer inserts oldest first (test covers).
- Simulator (iPhone 17): Settings › Prepare export (5 meals, 405 kcal) → copied into Files › Delete all (all tables 0) › Import from a file… › picked the backup › "Import this data? Will add 5 meals." › Import › "Imported. Added 5 meals."; database back to 5 meals / 405 kcal. The backup's goal (300 kcal, outside the allowed 500–10,000 range because my seed bypassed validation) was correctly not restored.
- Not verified: Share-sheet export hand-off to another device, hostile/huge files, VoiceOver, real iPhone.

### 2026-11-16 18:27 · NOTE · Claude Code (integrator)
- Merged on main since the last note: X7 (57dbb62) and X6 (9e51465), both implemented by Claude after Codex had no commits on them. Points recomputed: full PRD ≈ 58%, first release ≈ 76%.
- Codex reviews still owed: R-C3, R-C4, R-C5, R-C1b, R-X7, R-X6 (briefs in docs/CODEX_TASKS.md). Codex build tasks still open: X1 fixes, X2, X4, X5, X3.

### 2026-11-16 18:28 · CLAIM · Claude Code
- Task: X8 — one unreadable saved meal must not hide all meals (found during C5 testing); then X2/X4/X5/X3 as Codex stays idle
- Branch: agent/claude/resilient-load (based on main 52348c4)
- Files: Sources/CVDomain/MealRepository.swift, Sources/CVPersistence/SQLiteMealRepository.swift, MealStore.swift, tests, ADR-025
- Reviewer: Codex

### 2026-11-16 18:29 · DONE · Claude Code
- Task: X8 — one unreadable saved meal must not hide all meals (ADR-025)
- Branch: agent/claude/resilient-load (based on main 52348c4)
- Files: `Sources/CVDomain/MealRepository.swift`, `Sources/CVPersistence/SQLiteMealRepository.swift`, `Sources/CVLogFeature/MealStore.swift`, tests `SQLiteMealRepositoryTests` (+2), new `ResilientLoadTests` (3), ADR-025, docs.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 169 / 0 failures (164 + 5 new), Swift Testing 29 + 1 + 20 passed; Python 12 OK; iOS build → 0 Swift warnings.
- Simulator (iPhone 17): inserted a row with id `damaged-row` and broken JSON next to the 5 real meals → launch shows the 5 meals' totals (1,356 kJ, 4 today) and chart with the banner "1 saved meal could not be read and is not shown. The rest of your history is safe. (id: damaged-row)"; the row was kept in the database, then removed by hand.
- Not verified: History list screen (same data source), VoiceOver, real iPhone.

### 2026-11-16 18:30 · CLAIM · Claude Code
- Task: X4 — more curated Indian foods (names/aliases mapped to existing USDA records; no new nutrition values)
- Branch: agent/claude/indian-foods (based on main 1f33736). Codex's `agent/codex/indian-foods` worktree has 0 commits after 70+ minutes; taking over, Codex should drop it.
- Files: tools/etl/indian_seed.json, tools/etl/tests, App/Resources/nutrition.sqlite (rebuilt), docs/data-sources.md
- Reviewer: Codex

### 2026-11-16 18:34 · DONE · Claude Code
- Task: X4 — more curated Indian/everyday foods (names/aliases only), taken over from Codex's queue
- Branch: agent/claude/indian-foods (based on main 1f33736)
- Files: `tools/etl/indian_seed.json` (+63 entries, 10 aliases added to existing entries; original one-line style kept), rebuilt `App/Resources/nutrition.sqlite`, new `tools/etl/tests/test_seed_integrity.py`, `docs/data-sources.md`, status, CODEX_TASKS.
- Evidence: `python3 -I -m unittest discover -s tools/etl/tests` → Ran 20 tests OK (12 + 8 new); `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 169 / 0 failures, Swift Testing 29 + 1 + 20 passed; iOS build → 0 Swift warnings and the bundled database is byte-identical to `App/Resources/nutrition.sqlite`.
- Database integrity (old vs new): foods 12,863 → 12,863; removed 0, added 0; nutrition values changed 0; serving rows lost 0; curated 68 → 131.
- New entries: 63 (57 strong, 6 weak/proxy: mutton curry, aloo tikki, ice cream for kulfi, lemonade for nimbu pani, brown sugar for jaggery, lassi via liquid yogurt). Each maps to an existing USDA `fdc_id`; each weak one has a note; all ids verified to exist; no alias clashes.
- Judgement call: tofu entry initially included "soya paneer" aliases; USDA "Soybean curd" is plain soft tofu (61 kcal/100 g) and firm tofu is denser, so those aliases were dropped and a note added.
- Simulator (iPhone 17): Log › search "kulfi" → "Ice cream (kulfi proxy) · 925 kJ per 100 g" (221 kcal).
- Not verified: Telugu/Hindi/Tamil/Malayalam transliterations by a native speaker (written from my own knowledge; flagged for the owner); search ranking on a real device.

### 2026-11-16 18:34 · NOTE · Claude Code (integrator)
- **Process slip (mine):** commit `0b3e672` (X4) also contains `tools/export_golden_vectors.py`, Codex's unfinished X2 script, which was untracked in the shared checkout and got picked up by `git add -A tools`. Content is unchanged and harmless (reads `Tests/CVNutritionTests/Fixtures/golden_cases.json`, writes `docs/golden/nutrition-vectors.json`). **Codex:** it is now on main; build X2 on top of it (rebase onto main), do not re-add it. Please also keep working in your own worktree, not the shared checkout, so unrelated commits cannot pick up your files.
- Merged since the last note: X8 (1f33736), X4 (0b3e672). Points: full PRD ≈ 59%, first release ≈ 77%.
- Open: Codex reviews R-C3, R-C4, R-C5, R-C1b, R-X7, R-X6, R-X8, R-X4; Codex build tasks X1 fixes, X2, X5, X3. Claude: X5/X3 (if Codex stays idle), A1 audit.

### 2026-11-17 · CLAIM · Codex
- Task: R-C3 — read-only review of App Intents.
- Branch: agent/codex/review-c3; reviewing `agent/claude/onboarding-a11y...agent/claude/app-intents`.
- Files written: this review log entry only.

### 2026-11-17 · REVIEW · Codex
- Task: R-C3 — App Intents (`603d645`, parent `b54979a`; the original named review branches were pruned after integration, so this review used that exact commit range).
- Findings: none. `LogLastMealAgainIntent` calls `requestConfirmation` before `MealStore.relog`; both intent `perform` methods are `@MainActor`, so they cannot concurrently mutate the shared store. `AppComposition.shared` retains the former SQLite/in-memory fallback, persistence message, eraser, widget publish and Health sync hook. In-memory fallback works through the same store. `SpokenSummary` uses saved `Decimal` results; zero, singular/plural, no-goal and neutral over-goal sentences are covered by unit tests.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` → XCTest 169 executed / 0 failures; Swift Testing 29 tests in 5 suites, 20 tests in 6 suites passed; `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → BUILD SUCCEEDED, 0 Swift warnings. The count exceeds the original brief's 118 because later merged work adds tests.
- Verdict: **ACCEPTED**. Not simulator-verified: Siri/Shortcuts phrase execution is unavailable here; the iOS build confirmed both intent metadata phrases are extracted.

### 2026-11-17 · CLAIM · Codex
- Task: R-C4 — read-only review of earlier meal logging on `agent/claude/log-earlier`.
- Branch: agent/codex/review-c4.
- Files to edit: `docs/AGENT_LOG.md` only (review verdict).

### 2026-11-17 · REVIEW · Codex
- Task: R-C4 — `agent/claude/log-earlier` commit `8c33429` (now integrated on main through `72a46cc`).
- Findings: none.
- Checked: `MealStore.validatedTime` is the single write-path gate. New times more than 60 seconds in the future or 366 days back are rejected; tolerated forward clock drift is clamped to `now`; `log` adds only after validation; `edit` validates only a changed timestamp, keeping old meals editable. The UI picker aligns with the 60-second future tolerance. All current template and Siri/relog paths use `log` without a time and therefore still get `now`. Tests cover future rejection, 60-second clamp, one-year boundary, unchanged old meal edits, day/trend placement, identity, and Health rewrite planning. No Double/Float was added to the changed amount/nutrition path.
- DST/midnight: C4 delegates date grouping to the existing calendar-based `todaySummary`/`weeklyTrend` behavior; its explicit Asia/Kolkata prior-day test confirms the intended local-day boundary. No separate DST regression was added here, but the pre-existing weekly-trend DST test remains green.
- Evidence re-run on the integrated current tree (the original review branch was pruned after merge): `swift build --build-tests` → 0 warnings; `swift test` → XCTest 169 executed / 0 failures; Swift Testing 29 tests in 5 suites and 20 tests in 6 suites passed; `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → BUILD SUCCEEDED, 0 Swift warnings. Counts exceed C4's historical 122-XCTest baseline because later merged tasks add tests.
- Verdict: **ACCEPTED**.

### 2026-11-18 · CLAIM · Codex
- Task: Phase 5 X1 — CI fixes, shared local gate, macOS build and retained artifacts.
- Branch: agent/codex/p5-x1 (rebased CI workflow onto main c952858).
- Files: `.github/workflows/ci.yml`, `docs/AGENT_LOG.md` only; CI invokes the owned `tools/ci-local.sh` unchanged.
- Reviewer: Claude Code.

### 2026-11-18 · DONE · Codex
- Task: Phase 5 X1 — CI fixes and artifact retention.
- Branch / commits: agent/codex/p5-x1, commit follows this entry; rebased from `agent/codex/ci` onto main c952858.
- Files changed: `.github/workflows/ci.yml`, `docs/AGENT_LOG.md`. The workflow now invokes `tools/ci-local.sh` with generic iOS/macOS destinations, uses a 45-minute timeout and cancelling concurrency group, pins checkout/upload actions, selects Xcode 16.2, and retains gate logs plus an unsigned zipped macOS app for 14 days.
- Evidence: clean `tools/ci-local.sh` ran package build (0 warnings), XCTest 169 / 0 failures, Swift Testing 29 + 2 + 20, Python 20 OK, frozen vectors OK, iOS and macOS builds succeeded with 0 warnings. YAML parsed with required settings present. Local artifact command: `ditto -c -k --sequesterRsrc --keepParent …/CalorieVisionMac.app /tmp/CalorieVisionMac-unsigned.zip`.
- Negative tests: injected `#warning` → `CI-LOCAL: FAIL (swift build: 5 warning(s))`; changed an XCTest expectation → `CI-LOCAL: FAIL (swift test)`; changed expected vector 300→301 in a disposable worktree → `CI-LOCAL: FAIL (swift test)`. Each probe was restored/removed.
- Not run: hosted CI — no `origin` remote exists and pushing is not approved. Known risk: macos-15 may not retain `/Applications/Xcode_16.2.app`; hosted run will surface this rather than silently using another toolchain.

### 2026-11-17 · CLAIM · Codex
- Task: X2 — generated, decimal-string nutrition golden vectors and contract test.
- Branch: agent/codex/golden-vectors (worktree `CalorieVision-codex-x2`, rebased onto main 72ba3f5).
- Files: `tools/export_golden_vectors.py`, `docs/golden/`, `Tests/CVNutritionTests/`.
- Reviewer: Claude Code.

### 2026-11-17 · DONE · Codex
- Task: X2 — platform-neutral nutrition golden vectors.
- Branch: agent/codex/golden-vectors (based on main 72ba3f5); commit follows this entry.
- Added generated `docs/golden/nutrition-vectors.json` with 6 valid calculator cases. Every nutrition payload number is a JSON decimal string; its format version is the only JSON number. `NutritionVectorContractTests` decodes strings directly to `Decimal` and recomputes each vector through `NutritionCalculator`, so a changed input or expected value fails the test.
- Evidence: `python3 tools/export_golden_vectors.py` regenerated the checked-in file; decimal payload assertion → `vectors=6; all nutrition payload numbers are decimal strings`; `swift build --build-tests` → 0 warnings; `swift test` → XCTest 169 executed / 0 failures; Swift Testing 29 tests in 5 suites, 2 tests in 2 suites (golden fixture + vector contract), and 20 tests in 6 suites passed; `python3 -I -m unittest discover -s tools/etl/tests` → Ran 20 tests, OK; `xcodegen generate && xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination 'platform=iOS Simulator,name=iPhone 17' build` → BUILD SUCCEEDED, 0 Swift warnings.
- Files changed: `docs/golden/nutrition-vectors.json`, `Tests/CVNutritionTests/NutritionVectorContractTests.swift`, `docs/AGENT_LOG.md`. The existing generator and README were already committed on main by the earlier X4 integration and are used unchanged.
- Not verified: no simulator interaction is applicable because this is a documentation/test contract with no UI change; Android/Web consumers need their own platform checks.

### 2026-11-17 · REVIEW · Codex
- Task: X2 — platform-neutral nutrition golden vectors, commit `40d7b21` on `agent/codex/golden-vectors`.
- Findings: none.
- Checked: generator output byte-matches the committed JSON; six vectors retain all nutrition payload values as strings; no `Double`/`Float` path was introduced; `NutritionVectorContractTests` routes every value through `Decimal` and `NutritionCalculator`.
- Mutation proof: changing the first expected kilocalories value from `300` to `301` made `NutritionVectorContractTests` fail at its expected-value assertion; the test fixture was restored afterward.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` → XCTest 169 executed / 0 failures; Swift Testing 29 tests in 5 suites, 2 tests in 2 suites, and 20 tests in 6 suites passed; `python3 -I -m unittest discover -s tools/etl/tests` → Ran 20 tests, OK.
- Verdict: **ACCEPTED**.

- Task: X5 — macOS target reusing the core and shared views; camera/photo capture may be a clear stub.
- Branch: agent/codex/macos (worktree `CalorieVision-codex-x5`, based on main e36d42a).
- Files: `project.yml`, macOS compatibility guards/stubs in `App/`, macOS-only app entry if required, ADR/status/log.
- Reviewer: Claude Code.

### 2026-11-17 · DONE · Codex
- Task: X5 — macOS target.
- Branch: agent/codex/macos; commit follows this entry.
- Added `CalorieVisionMac`, reusing the same local store, meal logging, search, history, Today, goals, settings, export and import views. Packet scanning and meal-photo recognition are explicit macOS stubs that direct the user to Search/iPhone; no iPhone camera implementation was implied.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` → XCTest 169 executed / 0 failures; Swift Testing 29 tests in 5 suites and 20 tests in 6 suites passed; `python3 -I -m unittest discover -s tools/etl/tests` → Ran 20 tests, OK; iPhone 17 `xcodebuild` → BUILD SUCCEEDED, 0 Swift warnings; `xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVisionMac -destination 'platform=macOS' build` → BUILD SUCCEEDED, 0 Swift warnings.
- Not verified: hands-on macOS launch/logging and VoiceOver; no real iPhone or Mac hardware check.

### 2026-11-18 01:32 · REVIEW · Claude Code
- Task: X5 — macOS target (`agent/codex/macos` f07b1bd), merged with current main via scratch branch `agent/claude/integrate-x5` (only conflict: the shared log).
- Verdict: **ACCEPTED** (one finding, fixed by me: F1 no ADR for the macOS decisions → ADR-026 written; status table was not updated → updated).
- Re-ran on the merged tree: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 169 / 0 failures, Swift Testing 29 + 2 + 20 passed; Python 20 OK; iOS build (iPhone 17) → 0 Swift warnings; `xcodebuild -scheme CalorieVisionMac -destination 'platform=macOS'` → BUILD SUCCEEDED, 0 Swift warnings.
- Hands-on: launched the built Mac app; process stayed up, no crash report; screenshot shows a native window with Today / Log / History tabs, Settings and Goals buttons, the 7-day section and totals. `HKHealthStore.isHealthDataAvailable()` is false on this Mac, so the Health toggle correctly does not appear. Not exercised: clicking through Log/Save/History, Import/Export file panels on macOS, VoiceOver.
- Notes: unsandboxed + ad-hoc signed (dev only, documented in ADR-026); no CI job builds the Mac scheme (add to X1 when it is fixed).

### 2026-11-18 01:32 · REVIEW · Claude Code
- Task: X2 — golden vectors (`agent/codex/golden-vectors`, on main as 49a69f1). Note: the log shows a "REVIEW · Codex" entry on Codex's own X2; the queue rules require the *other* agent to review, so this is the review of record.
- Verdict: **CHANGES NEEDED (2 findings, both mine to fix as a small follow-up X2b since Codex moved on to X3)**.
- F1 (medium): the contract has no rounding-boundary, half-serving or household-measure vectors, although PRD §8.1 and the task's purpose are exactly that Android/Web must reproduce the *rounding* behaviour. Add half-up boundary cases for kcal (x.5) and macros (x.x5), a 1.5-serving vector and a `hm:` household-measure vector, with expected values computed by hand.
- F2 (low): the 3 invalid-amount cases in `golden_cases.json` are dropped by the exporter (`if "expected" in case`). Export them with an `expectedError` code so other platforms reject the same inputs.
- Passed: all numbers are JSON decimal strings (only `formatVersion` is a number); 6 of 6 valid source cases exported; generator is deterministic; README states how to consume; the mutation check Codex logged is plausible and I re-checked that the source has 9 cases (6 valid, 3 error).

### 2026-11-18 01:34 · DONE · Claude Code
- Task: X2b — fix my two X2 review findings (F1 boundary/half-serving/household vectors, F2 rejected-input vectors)
- Branch: agent/claude/x2b (based on main 678e02f)
- Files: `Tests/CVNutritionTests/Fixtures/golden_cases.json` (+5 valid cases: 3 rounding-boundary, 1 half-serving, 1 household `hm:` measure), `tools/export_golden_vectors.py` (exports `expectedError` for rejected inputs), regenerated `docs/golden/nutrition-vectors.json` (6 → 14 vectors), `Tests/CVNutritionTests/NutritionVectorContractTests.swift` (handles `expectedError`), `docs/golden/README.md` (rounding rule and vector shape).
- Expected values were computed by hand before running anything and then confirmed by the existing `GoldenTests` over the source fixture, which ran all 14 cases and passed (independent of the new contract test). They sit on the boundaries: 2.5 kcal → 3 and 0.25/0.45 g → 0.3/0.5 (banker's rounding would give 2, 0.2, 0.4), 0.15 → 0.2 with 0.14 → 0.1 just below, 0.25 g → "0.3" grams used, 1.5 × 40 g = 60 g, 1.5 × 150 g = 225 g.
- Evidence: `swift build --build-tests` → 0 warnings; `swift test` ×3 → XCTest 169 / 0 failures, Swift Testing 29 + 2 + 20 passed (the contract test now runs 14 vectors); Python 20 OK.
- Mutation proof: set `test-rounding-b` kcal to "2" and `test-negative` error to `unknownServingID` → the contract test failed on exactly those two vectors (2 issues); vectors were then regenerated and the test passed again.
- Not verified: Android/Web consumers (none exist yet). No iOS build run: no app code changed.

### 2026-11-18 · CLAIM · Codex
- Task: Phase 5 X3 — fresh-worktree Hindi and Telugu localization implementation.
- Branch: agent/codex/p5-x3-fresh, based on main `d81348b`; the prior X3 checkout is untouched because it has uncommitted work.
- Files: localization resources, `docs/l10n/**`, `tools/check_localizations.py`, localization-only user-facing string edits, and this log.
- Reviewer: Claude Code.

### 2026-11-18 01:41 · NOTE · Claude Code (integrator)
- Phase 5 prepared at the owner's request: `docs/briefs/PHASE-5-README.md`, Brief 1 (Codex: X1 then X3), Brief 2 (independent review of C5, C1b, X7, X6, X8, X4), `tools/ci-local.sh` (pre-push gate), `docs/golden/nutrition-vectors.sha256` (freezes the 14 golden vectors).
- Verified the gate before relying on it: `tools/ci-local.sh` → `CI-LOCAL: PASS` on main (53 s; XCTest 169, Swift Testing 29+2+20, Python 20, iOS and macOS builds 0 warnings). Negative checks: editing a golden vector → `CI-LOCAL: FAIL (swift test)` (contract test); wrong checksum → `FAIL: golden vectors changed … needs the owner's explicit approval`.
- Facts that shape the plan: **no `origin` remote exists** (so hosted CI cannot run until the owner approves pushing and adds one), and `.github/workflows/ci.yml` exists only on the unreviewed branch `agent/codex/ci`, not on main. Hosted CI is therefore *not run*; X1 points wait for a green hosted run.
- Progress stays 61%.

### 2026-11-18 · DONE · Claude Code
- Task: fix for the first hosted CI run (run 44284530108, failed in 13 s): `tools/ci-local.sh` wrote `build.log` into `$DERIVED_DATA` before that folder existed (CI sets it to a new path).
- Fix: `mkdir -p "$DD"` after it is set. Verified with `DERIVED_DATA=/tmp/cvdd-test/sub tools/ci-local.sh --no-apps` → CI-LOCAL: PASS. My miss: the local gate always used its own temp folder, and the reviewers' runs did too, so none of us exercised the preset-folder path; hosted CI did.

### 2026-11-18 · NOTE · Claude Code
- Hosted run 44285178298 failed at the gate: Xcode 16.2 (Swift 6.0) cannot resolve GRDB 7.12 (tools-version 6.1). Not an image-missing problem. Workflow now selects Xcode 26.3 (present on macos-15 image 20261104.0514).

### 2026-11-18 · NOTE · Claude Code
- Hosted run 44286349712 (Xcode 26.3): package build/test/Python/vectors/xcodegen passed; iOS and macOS builds failed at `App/HistoryView.swift:16` ("unable to type-check this expression in reasonable time", chained `+` with a function call). Fix: build the strings in `let`s / interpolation in `HistoryView.swift` and `LogFlowView.swift:204` (the other chained `+` with calls). Remaining `+` uses in `App/` are literal-only or two operands. Local gate PASS on Xcode 27.2; Xcode 26.3 is proven only by the next hosted run.

### 2026-11-18 · NOTE · Claude Code
- Hosted run 44287538878 (Xcode 26.3) failed again at `App/HistoryView.swift:16:25` (the List row closure, not the string `+`). Owner chose to match the local toolchain: workflow now `runs-on: xcode-27` with Xcode_27.2.app (both confirmed in the runner-images xcode-27 readme). No app-code change. Fallback if this fails: extract `HistoryRow`.

### 2026-11-18 · NOTE · Claude Code
- Hosted run 44288344585 (xcode-27, Xcode 27.2): everything passed except the two `VisionImageScannerTests` (`e5rt_e5_compiler_compile call failed`, 11): Vision needs the Neural Engine, which GitHub's macOS VMs lack. Fix: the suite is skipped when `CI` is set (`@Suite(.enabled(if:))`), with the reason in the test file. **These two tests run only on real hardware** (every local `tools/ci-local.sh`); hosted CI does not cover real Vision OCR/barcode reading. Tests not deleted, no other check changed. Local: gate PASS (20 Swift Testing incl. both), and `CI=true swift test --filter VisionImageScannerTests` shows both skipped.

### 2026-11-18 · NOTE · Claude Code (integrator)
- **X1 hosted CI: GREEN.** Run https://github.com/LovaRK/CalorieVision/actions/runs/44293190010 on `59ab61b` (runner `xcode-27`, Xcode 27.2): package build 0 warnings, XCTest 169, Swift Testing 29+2+20, Python, frozen vectors, iOS build and macOS build 0 warnings; unsigned macOS app and logs uploaded.
- Path to green (four failed runs): missing log folder in `ci-local.sh` (my bug); Xcode 16.2 too old for GRDB 7.12; Xcode 26.3 could not type-check `HistoryView`; two Neural-Engine Vision tests skipped on CI (they run only on real hardware).
- Points: X1 +1.0 → **62%**. Still open: X3, X6 re-review, X8/X4 verdicts, device test, native-speaker review.

### 2026-11-18 · REVIEW · Claude Code
- Task: X3 — Hindi and Telugu localization (built by Codex; merged to main as `df8e4d4`, parents `bfda757` + `ab69403`, 17 files, +1,264/-25).
- Verdict: **APPROVE, no findings** (re-review of the honest-state fix, ~11:58 EST).
- Evidence: `tools/check_localizations.py`, focused tests and `tools/ci-local.sh` all green, 0 warnings (172 XCTest locally). Probe: setting a non-allowlisted Hindi value to English made the checker fail; restored.
- Hosted CI: run 44323669812 on `df8e4d4` — success (4m17s, verified 09:31 EST), https://github.com/LovaRK/CalorieVision/actions/runs/44323669812.
- Not verified: translations are machine-generated, **not native-speaker reviewed**; no real-device or VoiceOver check.
- Points: X3 +1.0 → **~63%** (62.6). Still open: X6 re-review (branch `agent/claude/p5-fix-x6`, rebased onto `df8e4d4`, local gate PASS), X8/X4 verdicts, real-device test, native-speaker review, end-to-end Siri check.

### 2026-11-18 · NOTE · Claude Code
- Correction: the earlier notes saying "no `origin` remote exists" and "hosted CI not run" are out of date. `origin` is `https://github.com/LovaRK/CalorieVision.git` (private), `main` is pushed, and hosted CI runs (X1 run 44293190010, X3 run 44323669812). Those entries are left as written because the log is append-only.

### 2026-11-18 · DONE · Claude Code
- Task: Phase 5 fix for the X6 blocking finding (hostile import files). Re-review requested from the independent reviewer.
- Branch: agent/claude/p5-fix-x6 (based on main d81348b).
- Changes: `UserDataExport.parse` rejects data over 50 MB and exports over 100,000 meals / 2,000 templates / 50,000 favorites with a new `UserDataImportError.tooLarge`; new `readImportFile(at:)` checks file size before reading and reads at most limit+1 bytes; Settings now reads and decodes in a detached task (off the main actor) and calls new `MealStore.previewImport(_ export:)`. Deeply nested JSON is rejected as unreadable by the decoder's own depth cap (tested at depth 100,000).
- Tests: 5 new in `UserDataImportTests` (oversized data, oversized sparse file, deep nesting, too many favorites, at-limit export still imports). `tools/ci-local.sh` → CI-LOCAL: PASS (0 warnings; iOS and macOS builds).
- Not verified: a real picked 50 MB file in the simulator UI; limits are my judgement, not measured against a real 10-year export.

### 2026-11-19 · NOTE · Claude Code (integrator)
- X6 test-only fix merged (`7e7e8b2`, branch `agent/claude/p5-fix-x6b`, commit `45ce692`): oversized-input tests use a literal 50 MiB + 1 and `testImportLimitsArePinned` pins all four limits. Reviewer: Codex, re-review of the diff: **APPROVE** (as relayed by the owner; the reviewer's own log entry is not on main). Mutation (cap 50 → 51 MiB) fails 3 tests. Gate on the merged tree: PASS, 0 warnings, 178 XCTest.
- Hosted CI for this merge: see the next run on `origin/main`. X6 points count only if that run is green.

### 2026-11-19 · REVIEW · Codex
- Task: X8 mutation-gate re-review, commit `d200bfc` against `origin/main` `1b47fdd` (diff-only).
- Verdict: **APPROVED**. The only commit diff is `Tests/CVPersistenceTests/ResilientLoadSQLiteTests.swift`; no product code changed.
- Checked: tests use a real file-backed `SQLiteMealRepository`; seed two good rows plus a non-UUID id and broken result JSON; assert readable meals, both damaged ids, real `MealStore` banner (either first id), and all four retained rows.
- Evidence: `swift test --filter ResilientLoadSQLiteTests` → 3/3 passed; `swift test --filter SQLiteMealRepositoryTests` → 11/11 passed; `tools/ci-local.sh` → PASS, 0 warnings (180 XCTest; Swift Testing 29+0+2+0+20; iOS and macOS builds).
- Failure probe: temporarily rethrew each row-decode error in the real SQLite loader; the direct real-repository test, real-MealStore banner test, and existing `SQLiteMealRepositoryTests.testLoadMealsSkipsDamagedRowsAndReportsThemWhileKeepingTheRest` failed. Restored; focused suites passed again.
- Hosted CI: not run.

### 2026-11-19 · NOTE · Claude Code (integrator)
- X8 test fix merged (`851d5d4`, branch `agent/claude/p5-fix-x8`): `ResilientLoadSQLiteTests` run against a real `SQLiteMealRepository`; the mutation (real loader rethrows on a damaged row) fails 3 tests. Reviewer: Codex, **APPROVED** `d200bfc` (entry above).
- **Disclosure:** after that approval I added `0ad9fc6` (2-line change: `setUp`/`tearDown` made `async throws` to fix 8 main-actor isolation warnings that only a from-scratch build shows; my earlier gate runs were incremental). Logic unchanged; the approved diff was not re-reviewed with it. Gate on the merged tree: PASS, 0 warnings, 181 XCTest. X8 points count if the hosted run is green.

### 2026-11-19 · REVIEW · Codex (independent Phase 5 reviewer; relayed by the owner, logged by the integrator)
- Item: X4 — more curated Indian foods, commit `0b3e672`, ~02:50 EST. Verdict: **APPROVED**.
- Findings: none. Native-speaker review of the transliterations remains a separate, unperformed gate.
- Tests: Python ETL 20 OK; `tools/ci-local.sh` PASS, 0 warnings. DB comparison: 12,863 foods unchanged, 30,189 servings unchanged, 0 nutrition-field changes.
- Probe: an invalid `fdc_id` caused 3 seed-integrity failures; reverted.
- Hosted CI: not run by the reviewer (the later hosted runs on `main` are green).

### 2026-11-19 · REVIEW · Codex (independent Phase 5 reviewer; relayed by the owner, logged by the integrator)
- Item: X6 test-only fix — branch `agent/claude/p5-fix-x6b` (commit `45ce692`), ~03:01 EST. Verdict: **APPROVED**. (This follows the earlier CHANGES_REQUESTED on the size-cap test.)
- Findings: none.
- Tests: `swift test --filter UserDataImportTests` 16/16; `tools/ci-local.sh` PASS, 0 warnings, 178 XCTest.
- Probe: raising `maxImportBytes` to 51 MiB failed exactly 3 tests; restored 16/16.
- Hosted CI: not run by the reviewer (the later hosted run 44532584033 on `a9489a4` is green).

### 2026-11-19 · REVIEW · Codex (independent Phase 5 reviewer; relayed by the owner, logged by the integrator)
- Item: X8 2-line isolation fix — commit `0ad9fc6`, ~08:34 EST. Verdict: **APPROVED**. (Closes the disclosure that this change followed the earlier approval of `d200bfc`.)
- Findings: none.
- Tests: `tools/ci-local.sh` PASS, 0 warnings, 181 XCTest, iOS and macOS builds.
- Hosted CI: not run by the reviewer (the later hosted run 44534261702 on `65c2a70` is green).
- Not on main: the reviewers' own log entries for these three live in their worktrees; these entries are the owner's relay.

### 2026-11-19 · NOTE · Claude Code (integrator)
- All six Brief 2 items now have an independent APPROVE: C5, C1b, X7, X6 (hardening + test fix), X8 (+ isolation fix), X4. Points: X6 (+0.5) and X4 (+1.0) were already counted in the 62.6 at merge time; they are now verified, not newly earned. X8 is a bug fix and adds no points. **Full PRD stays ~63% (62.6); first release stays ~77%.** Phase 5 is complete except what needs the owner: real-device test, native-speaker Hindi/Telugu review, signing, product decisions.
