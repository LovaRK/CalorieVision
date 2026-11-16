# ADR-015 — Weekly calorie trend

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

The Today screen shows "Last 7 days": calories per local calendar day, today and
the six days before it, oldest first. `WeeklyTrend` (CVDomain) is derived on demand
from saved `MealEntry.result` values, the same way daily totals are (ADR-014).

## Rules

- **Time zone:** a meal belongs to the day of its `createdAt` in the device's
  current calendar and time zone. Days are built with `Calendar.date(byAdding: .day)`
  from `startOfDay`, not 24-hour blocks, so daylight-saving weeks still have seven
  distinct days (tested with America/New_York, 1 Nov 2026). If the user travels,
  past meals are regrouped by the new time zone; this is accepted for v1.
- **Unlogged ≠ 0 kcal:** a day with no meals is "Not logged" and draws no bar.
  It is never shown or counted as eating 0 kcal.
- **Average:** total kcal of logged days ÷ number of logged days, rounded half-up
  to whole kcal (`Decimal`). An empty week has no average (`nil`), not 0.
- **Numbers vs drawing:** every number shown as text comes from `Decimal`. Swift
  Charts needs `Double`, so values are converted only to position bars and the
  goal line.
- **Goal line:** shown only when a calorie goal is set, as a neutral gray dashed
  line; its value is written in the caption, not as a label inside the chart.
- **Selection:** tapping a bar shows that day's kcal and meal count; tapping it
  again (or an empty day) clears it. A tap gesture is used because
  `.chartXSelection` on iOS only holds the selection while the finger is down.
- **Accessibility:** the per-day list under the chart repeats every value, so
  the chart is never the only way to read the data; bars carry accessibility
  labels and values.

## Consequences

- Trends follow logging, editing and deleting immediately (tested).
- Totals never change when the food catalog changes, because saved results are used.
- No macro trends, no longer ranges (30 days, months), and no streaks yet.
