# ADR-014 — Daily totals, goals, and editable meal history

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Daily totals are derived on demand from saved `MealEntry.result` values whose
`createdAt` falls in the device's current local calendar day. A single local set
of optional calorie, protein, carbohydrate, and fat goals is stored in the user
database. Editing a meal keeps its UUID and original timestamp, but replaces its
food snapshot, amount, and deterministically recalculated result. Deleting a
meal removes it permanently after an explicit UI confirmation.

## Why

Using the persisted nutrition result preserves historical truth: totals do not
silently change when the food catalog changes. Preserving the timestamp means an
edit stays in the day where the user originally logged it. Goals are intentionally
optional, so an unset goal is never displayed as a misleading zero target.

## Storage

Migration `v4` adds a singleton `daily_goal` row whose JSON payload uses numeric
values; tests verify its `Decimal` values round-trip exactly. Meal replacement and deletion use the existing
`meal_entry` table. The migration is append-only.

## Consequences

- Totals immediately reflect log, edit, and delete actions after the store reloads.
- Calendar-day membership follows the current device calendar and time zone; a
  future weekly-trend feature must state its own time-zone behavior.
- There is no audit trail or undo for edits/deletions yet; those are future
  data-ownership features.
