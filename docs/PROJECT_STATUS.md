# CalorieVision — Project Status (single source of truth)

- **Updated:** 2026-11-16 · **Branch:** `agent/claude/healthkit-widget` · **Updated by:** Claude Code
- Every agent: read this + `AGENTS.md` before starting. Update the tables when you finish a task (with evidence in `docs/AGENT_LOG.md`).
- The reconstructed, shared product requirements are in `docs/PRD.md`. The capability table below remains the delivery-status source of truth.

## 1. Overall progress

| Scope | Done | Left |
|---|---|---|
| First release: iPhone + iPad (offline) | **~67%** | ~33% |
| Full PRD (all platforms, sync, Watch, LiDAR R&D) | **~50%** | ~50% |

How the % is calculated: weighted capabilities × completion (table 2). First release: 57 weighted points completed of 85 in-scope points ≈ 67%. Full PRD: 50.3 weighted points of 100 ≈ 50% (capability 8 now 35% × 8 = 2.8 points, was 0). Estimates, not measurements.

## 2. Capabilities

| # | Capability | Weight (full PRD) | Status | Done |
|---|---|---|---|---|
| 1 | Nutrition truth: Decimal calculator + USDA data + Indian seed | 12 | Done; Indian dish list still small (68 curated) | 85% |
| 2 | Manual logging: search, grams/servings, save, history, relog | 10 | Done | 95% |
| 3 | Barcode + nutrition-label OCR | 8 | Label OCR verified; barcode **not tested on a real iPhone**; no packaged-food DB | 80% |
| 4 | Photo recognition (cascade + Apple classifier) | 12 | Works end to end; generic model, no accuracy benchmark, not device-tested | 50% |
| 5 | Personal memory: corrections, favorites, templates | 6 | Done | 85% |
| 6 | Portion v1: katori/½ cup/tbsp, half pieces, last-used | 8 | Done (no photo-based portions) | 70% |
| 7 | Portion R&D: piece counting, depth/LiDAR, multi-view | 8 | Not started — needs real iPhone + measured dataset | 0% |
| 8 | Apple ecosystem: HealthKit, widgets, App Intents, Watch | 8 | HealthKit write (opt-in) + Today widget + Siri/Shortcuts intents built; core tested; Health permission, write and delete verified in the Simulator; **edit path and widget on the home screen not yet verified**; no App Intents/Watch; device builds need a signing Team | 35% |
| 9 | Sync, accounts, backend | 10 | Not started — needs backend decision | 0% |
| 10 | macOS / visionOS / Android / Web | 8 | Core package already builds for macOS; no other targets | 5% |
| — | Cross-cutting: Today totals + goals, onboarding, settings, privacy/export, Hindi/Telugu, accessibility, App Store readiness, CI | 10 | Today totals/goals, meal edit/delete, 7-day calorie trend, settings with data export + delete-all (C1) and onboarding + privacy manifest + large-text pass (C2) done, plus Siri/Shortcuts intents (C3), all awaiting Codex review; remaining scope not started | 45% |

## 3. Requirements covered (verified)

- Offline-first: everything works with no network (food DB bundled, all AI on device)
- Deterministic calories: `Decimal`, half-up rounding, golden tests (ADR-005)
- Food data: 12,863 foods (USDA FNDDS, Foundation, SR Legacy — CC0), FTS search, 68 curated Indian foods (ADR-009)
- Logging by grams or servings; history saved in SQLite (GRDB 7.12.0, append-only migrations v1–v4)
- Relog uses current food data; provenance + DB version stored per meal
- Packet label OCR → user food; barcode link stored as GTIN-14 (ADR-010)
- Photo → suggestions (Apple on-device classifier), user confirms; honest failure states (ADR-011)
- Correction memory with decay + guardrails; favorites; recent foods; meal templates (ADR-012)
- Katori/½ cup/tbsp from USDA cup weights; ½-piece counts; live preview; last-used amount (ADR-013)
- Today's local totals, optional calorie/macro goals, and edit/delete meals (ADR-014)
- Onboarding (once), privacy manifest, large-text fixes (ADR-018)
- Settings: JSON data export and delete-all-data, tested on real SQLite (ADR-017; Simulator-verified)
- Siri/Shortcuts: "calories today" and "log last meal again" (asks first), shared app composition (ADR-019; logic tested, Siri run not verified)
- Opt-in Apple Health export (write-only) and Today widget fed through an App Group snapshot (ADR-016; Health permission/write/delete verified in the Simulator, widget display not yet)
- Last-7-days calorie chart: local days, unlogged ≠ 0, average over logged days, goal line, tap a bar for a day (ADR-015)
- iPhone + iPad layouts (iOS 18+)

## 4. Requirements NOT covered yet

- Macro trends, 30-day/monthly ranges, streaks
- Barcode verified on a real device; packaged-food database (Open Food Facts = ODbL licence decision pending)
- Food-specific recognition model + frozen Indian-food benchmark; multi-food plates; live camera viewfinder
- Photo-based portions (count pieces, bowl size, depth/LiDAR)
- Health edit path + widget on the home screen verified; Siri/App Intents; Apple Watch; signing Team for device builds
- Accounts, sync, backup/restore (import)
- Unit preferences (kcal/kJ, g/oz)
- macOS app target, visionOS, Android, Web
- Units, localization (Hindi/Telugu…), VoiceOver audit on a device
- App Store: icon, privacy manifest, signing, TestFlight; CI (GitHub Actions/Xcode Cloud)

## 5. Architecture (what exists)

| Module | Job | Runs on |
|---|---|---|
| `CVDomain` | Types: food, serving, meal, templates, memory | Any Swift platform |
| `CVNutrition` | Calculator, household measures | Any Swift platform |
| `CVLogFeature` | App logic/store (no UI) | Any Swift platform (uses Observation) |
| `CVPersistence` | SQLite via GRDB | Apple, Linux, Android (SQLite); not browser as-is |
| `CVCapture` | Label OCR parser + Apple Vision adapter | Parser: any; adapter: Apple only |
| `CVRecognition` | Recognition cascade + Apple classifier stage | Cascade: any; Apple stage: Apple only |
| `App/` | SwiftUI screens | Apple only |
| `tools/etl` | Python: USDA → `nutrition.sqlite` | Dev machine |

- Size: ~2,640 lines core, ~1,290 lines app, ~1,990 lines tests
- Tests: 84 XCTest + 49 Swift Testing (+1 opt-in benchmark) + 12 Python = **145**, all passing, 0 warnings

## 6. AI — what is used and where

- **Cloud AI inside the app: none.** No Anthropic/OpenAI/Google calls. No photo leaves the phone.
- **On-device (Apple built-in, free, no model file shipped):**
  - Vision `RecognizeTextRequest` → reads nutrition labels
  - Vision `DetectBarcodesRequest` → reads barcodes
  - Vision `ClassifyImageRequest` → 1,303 general labels (e.g. "soup", "curry", "naan")
- **How a decision is made (every time):**
  1. Model proposes labels + confidence
  2. Allow-list maps label → Indian dishes ("soup" → dal, sambar…)
  3. Catalog search finds real foods; personal memory re-orders (bounded)
  4. **User picks** the food and amount
  5. **Deterministic calculator** computes calories from the food database
  - AI never produces a calorie number
- **How good is it (honest):**
  - Generic model, not trained on Indian food
  - Smoke test, 4 photos: right type in top 3 = 4/4; first specific guess right = 1/4
  - No real benchmark yet; cannot run in the Simulator; not tested on an iPhone
- **Future options (need owner decision):**
  - Food-specific Core ML model (needs licence + benchmark)
  - Apple on-device Foundation Models (newer iPhones only)
  - Optional cloud vision (e.g. Claude) — only opt-in with consent, still "propose only"
- **AI used to build the app (not in the app):** Claude Code, DeepSeek Harness, OpenCode, Antigravity — see `AGENTS.md`.

## 7. Platforms — how one app runs everywhere

- **Rule that guarantees identical results everywhere ("contract"):**
  - Same `nutrition.sqlite` file on every platform
  - Same golden test vectors (food + amount → exact kcal/macros) must pass on every platform
  - Same rounding rules (Decimal, half-up) — ADR-005
- **iOS / iPadOS:** native SwiftUI — built (this repo)
- **macOS:** same Swift package (already declares macOS 15) + SwiftUI Mac target — low effort; Apple Vision works on Mac
- **Android (options to evaluate, owner decides):**
  - Swift core compiled for Android (Swift SDK for Android) + Kotlin/Compose UI
  - Skip (Swift/SwiftUI → Kotlin/Compose)
  - Kotlin rewrite of the core, proven by the shared golden vectors
- **Web (options to evaluate):**
  - Swift core → WebAssembly + web UI; SQLite in browser (wa-sqlite / sql.js)
  - TypeScript rewrite of the core, proven by the shared golden vectors
- **Recognition on Android/Web:** Apple Vision isn't available → needs a portable model (TFLite/ONNX); the `RecognitionStage` interface already allows swapping
- **Not decided yet:** Android/Web technology, backend/sync. Recommended next step: export golden vectors as JSON (platform-neutral) before starting either.

## 8. Device-only checks still owed

Step-by-step plan, results table and evidence format: `docs/DEVICE_TEST_PLAN.md`.

- Barcode scanning on a real iPhone
- Photo recognition accuracy on real meals (iPhone)
- Camera capture flow on device

## 9. Next steps (proposed order)

1. Device testing session (barcode, recognition, camera, Health, widget)
2. Export golden vectors JSON → decide Android/Web approach
3. Food-specific model + Indian-food benchmark
4. Sync/backend decision
