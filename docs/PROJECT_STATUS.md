# CalorieVision — Project Status (single source of truth)

- **Updated:** 2026-11-19 · **Branch:** `main` · **Updated by:** Claude Code
- Every agent: read this + `AGENTS.md` before starting. Update the tables when you finish a task (with evidence in `docs/AGENT_LOG.md`).
- The reconstructed, shared product requirements are in `docs/PRD.md`. The capability table below remains the delivery-status source of truth.

## 1. Overall progress

| Scope | Done | Left |
|---|---|---|
| First release: iPhone + iPad (offline) | **~77%** | ~23% |
| Full PRD (all platforms, sync, Watch, LiDAR R&D) | **~63%** | ~37% |

How the % is calculated: weighted capabilities × completion (table 2). First release: 65.3 weighted points completed of 85 in-scope points ≈ 77%. Full PRD: 62.6 weighted points of 100 ≈ 63% (50.3 at the start of this work stream + C1 1.0, C2 1.5, C3 2.0, C4 0.5, C5 0.3, C1b 0.5, X7 1.0, X6 0.5, X4 1.0, X2 1.0, X5 1.0, X1 1.0 (hosted CI green), X3 1.0 (Hindi/Telugu, machine-localized only); all merged to main and independently reviewed (Phase 5: six APPROVE verdicts, hosted CI green on main); X8 is a bug fix and adds no points; X6 and X4 points were counted at merge and are now verified, not new). Estimates, not measurements.

## 2. Capabilities

| # | Capability | Weight (full PRD) | Status | Done |
|---|---|---|---|---|
| 1 | Nutrition truth: Decimal calculator + USDA data + Indian seed | 12 | Done; 131 curated Indian/everyday foods (63 added in X4, 6 are labelled proxies) | 93% |
| 2 | Manual logging: search, grams/servings, save, history, relog | 10 | Done (incl. logging a meal for an earlier time) | 100% |
| 3 | Barcode + nutrition-label OCR | 8 | Label OCR verified; barcode **not tested on a real iPhone**; no packaged-food DB | 80% |
| 4 | Photo recognition (cascade + Apple classifier) | 12 | Works end to end; generic model, no accuracy benchmark, not device-tested | 50% |
| 5 | Personal memory: corrections, favorites, templates | 6 | Done | 85% |
| 6 | Portion v1: katori/½ cup/tbsp, half pieces, last-used | 8 | Done (no photo-based portions) | 82% |
| 7 | Portion R&D: piece counting, depth/LiDAR, multi-view | 8 | Not started — needs real iPhone + measured dataset | 0% |
| 8 | Apple ecosystem: HealthKit, widgets, App Intents, Watch | 8 | HealthKit write (opt-in) + Today widget + Siri/Shortcuts intents built; core tested; Health permission, write and delete verified in the Simulator; **edit path and widget on the home screen not yet verified**; no App Intents/Watch; device builds need a signing Team | 60% |
| 9 | Sync, accounts, backend | 10 | Not started — needs backend decision | 0% |
| 10 | macOS / visionOS / Android / Web | 8 | macOS app target builds and runs (shared core + views; camera stubbed; unsandboxed dev build, ADR-026); nutrition golden vectors for other platforms (docs/golden); no visionOS/Android/Web yet | 30% |
| — | Cross-cutting: Today totals + goals, onboarding, settings, privacy/export, Hindi/Telugu, accessibility, App Store readiness, CI | 10 | Today totals/goals, meal edit/delete, 7-day calorie trend, settings with data export + delete-all (C1) and onboarding + privacy manifest + large-text pass (C2) done and Codex-accepted; goal progress bars (C5) and unit preferences (C1b) done; CI (X1, hosted run green) and Hindi/Telugu localization (X3, machine-translated, **not native-reviewed**) done; import/restore hardening (X6 fix) done and independently approved; App Store readiness not done | 83% |
