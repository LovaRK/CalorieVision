# CalorieVision — Product Requirements Document

- **Status:** Reconstructed from the agreed capability plan and accepted architecture decisions
- **Product:** CalorieVision
- **Platforms for first release:** iPhone and iPad, iOS 18+
- **Primary principle:** AI proposes, deterministic code calculates, and the user confirms.

## 1. Product vision

CalorieVision is a private, offline-first food logging app for people who want to
record meals accurately without guessing nutrition values. A person can find a
food, scan a nutrition label, or take a meal photo; the app helps them choose a
real food and amount, then calculates nutrition from traceable food data.

The product must be especially useful for everyday Indian foods while never
fabricating values for dishes that are not in an approved data source.

## 2. Goals

1. Make a meal loggable by manual search in a few taps, including grams, standard
   servings, and common household measures.
2. Keep nutrition results reproducible: the same food and amount must produce the
   same calories and macros on every supported platform.
3. Keep core logging, search, saved history, label reading, and photo suggestions
   usable with no network connection.
4. Let a person retain control over every food choice, amount, and user-created
   packaged-food record.
5. Build a portable core so future Apple, Android, and web clients can be proven
   against the same nutrition test vectors.

## 3. Non-goals for the first release

- Diagnose, treat, or prevent a medical condition.
- Claim that a photo-derived quantity is accurate before it has a measured,
  device-tested benchmark.
- Invent calories, macros, food matches, or missing label values.
- Require an account, a subscription, or network access for core logging.
- Sync data between devices in the first release.

## 4. Product principles and constraints

### 4.1 Nutrition truth

- Nutrition is calculated from a selected `FoodRecord` and an explicit amount,
  never from AI-model output.
- Use `Decimal` only; do not use `Double` or `Float` for nutrition math.
- Round non-negative values half-up: kilocalories to whole kcal; protein,
  carbohydrate, fat, fiber, and grams used to 0.1 g.
- Each result records source provenance, database version, and calculation version.
- Food data must come from a permissively licensed source. Missing values are not
  filled in with estimates.

### 4.2 Privacy and offline operation

- The app works offline. There are no runtime nutrition API calls.
- Meal photos and label photos are processed on-device and are not retained after
  processing unless the user explicitly stores an artifact in a future feature.
- No cloud AI is included without explicit owner approval, informed user consent,
  and an architecture decision record (ADR).
- User data stays on device for the first release.

### 4.3 User confirmation

- Recognition may suggest candidates but cannot create a meal entry by itself.
- The user confirms the food and amount before a meal is saved.
- Parsed labels show uncertain or missing values for review; the app does not guess.

## 5. Users and primary flows

### 5.1 Manual meal logging

The user searches the catalog or browses templates, favorites, recent foods, and
curated common foods. They choose a food, select grams or an available serving,
review a live nutrition preview, and save it to meal history.

Requirements:

- Search results are deterministic and offline.
- A food can be logged by grams or its known serving sizes.
- Where USDA has a real cup weight, offer katori (150 ml), half-cup, and tablespoon
  measures derived from that food's own cup weight.
- Permit half-serving increments, such as 1½ roti or ½ dosa.
- Prefer the last amount used for a food when it is still valid.
- The saved meal contains a food snapshot, selected amount, calculated result,
  timestamp, and provenance/version metadata.
- Meal history survives app restarts and is presented newest first.
- Relogging uses the current catalog record and makes that distinction clear.

### 5.2 Food data and catalog

- Ship a read-only SQLite catalog built before release from approved USDA FoodData
  Central datasets and a curated Indian/everyday-food alias list.
- Store source data as exact decimal text and search it locally using FTS.
- Curated aliases improve discovery but must point to a real catalog record; they
  cannot introduce invented nutrition values.
- Show a useful empty-query list of curated/common foods.

### 5.3 Packaged foods: barcode and nutrition labels

The user may choose a photo from the library or capture one to scan a packaged-food
barcode and nutrition label.

Requirements:

- Detect supported barcodes on-device. A previously linked barcode opens the user's
  saved food offline.
- Read label text on-device and deterministically parse energy, protein,
  carbohydrate, fat, fiber, serving size, and per-100-g/per-serving context.
- Present a review step. Ambiguous or unavailable values remain empty and are
  highlighted for the user rather than inferred.
- After confirmation, store a user food and optional validated GTIN-14 barcode link
  in the user database. User foods never alter the bundled reference catalog.
- A packaged-product database is deferred until its licence terms are approved.

### 5.4 Meal photo assistance

The user may select or capture a meal photo to receive food suggestions.

Requirements:

- Perform recognition on-device through an ordered recognition-stage interface.
- Map only allow-listed food labels into catalog searches; non-food or overly broad
  labels must not become specific food suggestions.
- Show coarse confidence language (Likely, Possible, Maybe), not misleading
  calibrated probabilities.
- Preserve model/stage provenance and fail gracefully to manual search if recognition
  is unavailable, times out, or finds nothing useful.
- A user chooses a suggested food and amount before logging it.
- Do not claim food-recognition accuracy until a frozen, representative benchmark
  exists and passes its acceptance gate.

### 5.5 Personal memory

The app may learn local preferences from confirmed actions only.

Requirements:

- Remember confirmed photo-label-to-food choices locally to re-order only relevant
  future suggestions, with bounded, decaying influence.
- Let the user opt out for a recognition flow and erase remembered photo choices.
- Support favorites, recent foods, and named multi-item meal templates.
- A template logs its items atomically using current catalog data. If any item is no
  longer available, log none of the template and explain which item failed.

## 6. First-release daily tracking requirements

The following requirements are part of the first-release experience and must be
implemented before feature completeness is claimed:

- Show today's total calories and macros from saved meal entries in the user's local
  calendar day.
- Allow the user to set daily calorie and macro goals and show progress against each.
- Allow a user to edit a logged meal's food and/or amount, then recompute and persist
  its nutrition result using the deterministic calculator.
- Allow a user to delete a logged meal, with a clear destructive-action confirmation.
- Recalculate today's totals and goal progress immediately after logging, editing, or
  deleting a meal.
- Provide a weekly trend view after daily totals and goals are available.

## 7. Future capabilities

These capabilities are intentionally deferred and require their own scope,
acceptance criteria, and ADRs where noted:

| Area | Deferred requirement |
|---|---|
| Portion R&D | Count pieces, infer bowl/plate size, depth/LiDAR volume, and multi-view portions only after collecting measured ground truth on real devices. |
| Apple ecosystem | HealthKit, widgets, App Intents/Siri, and Apple Watch companion. |
| Data ownership | Backup/restore, export, delete-all-data, and later account/sync decisions. |
| Platforms | macOS app target, visionOS, Android, and web clients backed by common golden nutrition vectors. |
| Product quality | Onboarding, settings, units, Hindi/Telugu localization, accessibility audit, privacy manifest, signing, TestFlight, and CI. |

## 8. Acceptance criteria

### 8.1 Determinism

- Golden food-and-amount vectors produce exact expected results across every core
  platform implementation.
- Nutrition tests cover rounding boundaries, invalid amounts, grams, servings,
  half servings, and household measures.
- No app path produces calories from recognition or OCR model output without a user
  selected, database-backed food and an explicit amount.

### 8.2 Persistence and data safety

- A logged meal remains after closing and reopening the app.
- Persisted decimal fields round-trip exactly.
- Schema migrations are append-only and malformed persisted data yields a recoverable
  error rather than a crash.
- User data storage uses appropriate Apple file protection.

### 8.3 Offline and privacy

- Core manual logging and history work with network access disabled.
- The bundled catalog can be searched offline.
- Label and photo processing makes no network request.

### 8.4 Device validation before release

- Verify barcode scanning, camera capture, and photo-recognition flows on a real
  iPhone; simulator-only success is insufficient.
- Verify iPhone and iPad layouts with current supported OS simulators and a real
  iPhone where required by the feature.

## 9. Engineering guardrails

- Swift 6 strict concurrency with zero warnings.
- Keep core modules independent of UI and network frameworks where possible.
- No dependency is added without an ADR; exact versions are pinned.
- Every behavior-changing technical decision gets an ADR.
- Tests, build output, manual nutrition checks, and simulator/device observations are
  recorded as evidence in `docs/AGENT_LOG.md` for completed work.

## 10. Release definition

The initial iPhone/iPad release is ready for release-candidate evaluation when:

1. Manual logging, offline catalog search, persistent history, daily totals/goals,
   meal edit/delete, label capture, and photo-suggestion confirmation flows meet
   their acceptance criteria.
2. Nutrition values remain deterministic and traceable to approved data.
3. Device-only camera, barcode, and recognition checks are completed on a real
   iPhone.
4. Privacy, accessibility, localization, App Store assets/signing, and CI readiness
   have been separately completed or explicitly waived by the owner.
