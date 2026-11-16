# ADR-023 — Custom household measures

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

The user can save their own measure for a food ("my katori = 180 g", "my thick roti = 45 g"): a name and a
weight, 1–5,000 g, from the "My measures" section of the amount screen. It becomes an ordinary serving of that
food (id `custom:<uuid>`), listed after the built-in measures (ADR-013), so the calculation is unchanged:
grams × per-100 g in `Decimal`.

- **Rules** live in `CustomMeasureRules` (CVDomain): name trimmed and single-spaced, 1–40 characters; grams 1–5,000;
  no duplicate name for the same food (case-insensitive), including built-in measure names.
- **Storage:** migration `v5` adds `custom_measure` (append-only). Grams are a decimal string, never `REAL`, so
  they round-trip exactly. Keyed by food id, so they survive reference-data updates.
- **Catalog:** `CombinedFoodRepository` appends custom measures to a food from `food(id:)`, search and barcode
  lookup. A storage failure there never hides the food (it falls back to the built-in measures).
- **Delete-all** includes the table (the drift test in `SQLiteUserDataEraser` guards this).
- **History is safe:** a logged meal stores a snapshot with its own result. Deleting a measure never changes past
  meals or totals. "Relog" of a meal that used a deleted measure shows the existing "Could not relog" error
  (nothing is guessed); re-adding the measure with the same name does not restore the old id.
- Not in the export file (`formatVersion` 1 is unchanged); a later version can add them.

## Limits and notes

- No editing in place: delete and add again. (Swipe to delete on the measure row.)
- ADR-022 note: kJ shown on the amount screen is derived from the saved whole-kcal result (for example 135 kcal →
  565 kJ), so it can differ by a couple of kJ from the energy of the unrounded value. Saved numbers are unaffected.
