# ADR-012 — Personal memory: photo corrections, favorites, meal templates

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Add on-device personal memory (Capability 5) in the user database (migration `v3`):

| Table | Holds |
|---|---|
| `label_choice` | "a photo labelled *soup* → the user saved *dal chawal*" (label, food id, time) |
| `favorite_food` | starred foods |
| `meal_template` | named groups of food + amount ("Lunch") |

Nothing leaves the device. Memory never changes a calorie number: it only re-orders
suggestions, and templates/favorites/recents re-use the food database through
`NutritionCalculator` like every other log (templates use each food's **current**
record, like relog).

## Correction memory and re-ranking

- A choice is recorded **only when the meal is saved** (the user confirmed it), for
  the label the user started from: the tapped suggestion's label, or — after
  "Not here — search instead" — the photo's strongest *specific* label. The search
  screen shows a banner saying the choice will be remembered, with a button to opt out;
  the context expires after 15 minutes or when a new photo/scan starts.
- Ranking score = recognizer confidence + bounded boost:
  `boost = min(0.3, 0.1 × Σ 0.5^(age / 30 days))`, ignoring choices older than 365 days.
  One fresh choice adds 0.1; three or more recent choices reach the 0.3 cap.

### Guardrails

1. Memory applies only to labels the recognizer produced for **this** photo; it never
   adds a label. Generic labels ("food", "fruit") get no memory.
2. A remembered food is offered only if it is still in the catalog.
3. The boost is capped and decays, so a weak label (0.05) with heavy memory (≤ 0.35)
   cannot outrank a clear one (0.76); memory settles close calls (0.41 vs 0.35 + boost).
4. `confidence` and the shown strength (Likely / Possible / Maybe) stay the
   recognizer's own — memory re-orders, it never makes a guess look more certain.
   Remembered suggestions say "you chose this before".
5. Storage is bounded: choices older than 365 days are pruned on write; at most 200
   per label.
6. "Forget photo choices" (History ⋯ menu) deletes all corrections; meals, favorites and
   templates stay.

## Favorites, recent foods, templates

- Log screen (no search text): Templates, Favorites, Recent (distinct foods from the
  latest meals, current records only), then common foods.
- Star on the amount screen toggles a favorite.
- History ⋯ → "Save meals as a template" → select meals → name. Logging a template is
  all-or-nothing: if any food is gone, nothing is logged and the user is told which.

## Not in this step

- Sync of memory across devices (sync capability).
- Per-meal-time suggestions ("breakfast usually idli") and portion memory (Capability 6).
- Editing a template's items (delete and re-create for now).
