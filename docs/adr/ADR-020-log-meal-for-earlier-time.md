# ADR-020 — Logging a meal for an earlier time

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

- The save screen has a **When** picker (date + time), defaulting to now. The picker cannot go into the
  future. A meal logged for an earlier time counts toward *that* local day (Today, the 7-day trend, the widget).
- **Edit Meal** has the same picker, so a meal's time can be corrected. Identity (UUID) is kept.
- Rules live in `MealStore`, not the UI:
  - A time more than 60 s in the future is rejected (`timeInFuture`); up to 60 s of clock drift is stored as "now"
    (never in the future).
  - A **newly chosen** time more than 366 days back is rejected (`timeTooOld`), the same horizon the app keeps
    memory for. An old meal whose time is *unchanged* stays editable (amount, food) however old it is.
  - Rejection saves nothing and leaves the existing meal untouched.
- Nutrition is unaffected: the result is calculated from food and amount only; time is just metadata.
- Apple Health: the fingerprint already includes the time, so moving a meal rewrites its Health entry at the
  new time (ADR-016). The widget and trend recompute through `onDataChanged`.

## Not done

- Backfilling many meals at once, time-zone travel handling (days follow the device time zone, ADR-015).
- Changing the time from History's swipe actions (use Edit).
