# ADR-022 — Display units (kcal/kJ, g/oz)

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Two display preferences in Settings › Units, stored locally (UserDefaults, JSON). They change how amounts are
*shown*; storage, calculation, Health export and the export file stay in kcal and grams.
- **Energy kcal / kJ:** applied to Today totals, remaining/over lines, the 7-day chart (axis, bars, goal line),
  the day list and caption, History, Edit, the save screen, food lists ("per 100 g"), template totals, amount entry.
  1 kcal = 4.184 kJ; text shows whole kJ, half-up (`Decimal`). The chart converts the unrounded value.
- **Food weight g / oz:** applied to food amounts only (amount labels, serving weights, "Weight" on the save
  screen). 1 oz = 28.349523125 g exactly; shown to two decimals. **Macro grams are never shown in ounces.**
- Servings ("2 x small chapati") are unaffected.

## Known limits (deliberate, listed so nobody assumes otherwise)

- Goal entry stays kcal and macros stay grams (the Goals field labels say so).
- Siri sentences (ADR-019) and the widget (ADR-016) still say kcal. Making them follow the setting needs the
  preference in the App Group; tracked as a follow-up.
- Nutrition-label review keeps its own kcal/kJ handling (ADR-010).
- No locale-based default; the default is kcal and grams for everyone.

- kJ is derived from the saved *whole-kcal* result (135 kcal → 565 kJ), not from the unrounded energy, so it can
  differ by a couple of kJ from the exact value. Saved numbers are unaffected.

## Consequences

- No saved number changes when units change (tested). Switching back and forth is lossless because nothing
  is converted at rest.
