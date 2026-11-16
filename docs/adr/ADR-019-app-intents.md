# ADR-019 — Siri and Shortcuts (App Intents)

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Two App Intents, with spoken phrases, both on-device:
- **Calories today** ("Calories today in CalorieVision"): read-only, says the day's total and goal.
- **Log last meal again** ("Log my last meal again in CalorieVision"): **always asks first**
  ("Log Roti / Chapati again (2 x small chappati, 161 kcal)?") and only then re-logs the most recent
  meal. A voice command must not add calories silently.

The sentences are built by `SpokenSummary` (CVLogFeature, unit-tested) from saved results; plain facts,
no advice. "Over goal" is stated as a number, not a judgement.

**Shared composition.** `AppComposition.shared` builds storage, `MealStore`, Health sync and widget
publishing once. The app UI and the intents both use it, so an intent never opens a second database
connection or a second in-memory fallback store, and a meal logged by Siri still reaches the widget
and Apple Health through the same `onDataChanged` hook.

## Why re-log, not free-form logging

Free-form "log 2 rotis" needs food matching from speech, which breaks the rule *AI proposes, code
calculates, the user confirms*. Re-logging reuses an exact, user-chosen food and amount.

## Not done / not verified

- Running the phrases through Siri or the Shortcuts app (the Simulator can't run Siri here); metadata
  extraction was checked (both intents and their phrases are in the built app), logic by unit tests.
- Intent suggestions on the Lock Screen, parameters (choose a past meal), and Watch.
