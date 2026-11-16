# ADR-021 — Goal progress on Today

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Each total that has a goal (calories, protein, carbs, fat) shows a progress bar and one plain line:
"1,344 kcal left", "11.6 g left", or "24 kcal over your goal". `GoalProgress` (CVDomain) holds the rule:
- No goal, or a goal of zero or less, means no bar (an unset goal is not a goal of 0; ADR-014).
- `remaining` and `isOver` use exact `Decimal`; only `fraction` is a `Double`, and only to size the bar.
- Over goal: the bar stays full and turns orange; the sentence says by how much. No red, no scolding, and no
  advice: being over is stated, not judged.
- Calories show whole kcal; macros show grams to one decimal (the same precision in the total and the "left" line).
- Fiber has no goal, so it shows no bar.
- Accessibility: the row reads as one element (title, amounts, remaining sentence); the bar itself is hidden from
  VoiceOver because the sentence carries the same information.

## Not done

- Goals for fiber, per-meal goals, weekly goals.
