# ADR-016 — Apple Health export and Today widget (v1)

- **Status:** Accepted for v1 (Health permission, write and delete verified in the Simulator; edit path and widget display not yet verified)
- **Date:** 2026-11-16

## Decision

**Apple Health (write-only, opt-in).** A toggle on Today turns on copying each saved
meal to Health as a food correlation (calories, protein, carbs, fat, fiber, using the
meal's saved result). The app never reads Health data.
- Only meals logged after the toggle is turned on are exported; history is never back-filled.
- Edits replace the Health entry; deletes remove it. Matching uses the meal's UUID as the
  HealthKit sync identifier.
- What was written is remembered locally (meal ID → fingerprint), and `HealthSyncPlan`
  (pure, tested) computes what to write or remove. Turning the toggle off stops new
  writes and leaves existing Health entries for the user to manage in Health.

**Widget.** A small and a medium widget show today's kcal against the goal and the last
7 days. The app writes a small JSON snapshot (`WidgetSnapshot`) to an App Group folder;
the widget only reads it and never opens the meal database, so the database did not move.
- A snapshot belongs to one day. After midnight the widget shows "Open CalorieVision to
  update" rather than yesterday's numbers as today's.
- Not-logged days show a thin line, not a zero-height bar (same rule as ADR-015).

**Trigger.** `MealStore.onDataChanged` runs after any log, edit, delete, goal save or
reload. Both features hang off it, and neither can affect saving.

## Project/signing

- `project.yml` now declares entitlements (HealthKit, App Group `group.com.plovark.calorievision`)
  with their properties. Listing only a path makes XcodeGen overwrite the file with an empty one.
- Builds use ad-hoc signing (`-`) so the Simulator honours the entitlements. **Device builds
  need a real Team and provisioning** (HealthKit capability and the App Group registered
  to an App ID). That is an Apple-account decision left to the owner.
- Added `NSHealthUpdateUsageDescription`. No `NSHealthShareUsageDescription` (nothing is read).

## Lessons

- HealthKit throws (app crash) if `requestAuthorization` is asked to share an `HKCorrelationType`.
  Request only the quantity types; a food correlation is saved under its samples' permissions.

## Consequences

- Health values are copied from saved results (`Decimal` → `Double` only at the HealthKit boundary).
- If the App Group is unavailable (unsigned build), the widget stays empty; the app is unaffected.
- Not done: widget configuration, lock-screen/Live Activity, App Intents/Siri, Watch.
