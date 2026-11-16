# ADR-003 — Persistent Meal History via SQLite/GRDB

- **Status:** Accepted
- **Date:** 2026-11-15

## Decision

Implement meal history persistence using SQLite accessed through GRDB 7.12.0, stored at
`Application Support/CalorieVision/meals.sqlite` with file protection
`NSFileProtectionCompleteUntilFirstUserAuthentication`.

## Context

PRD requires that "meal history survives closing the app." The existing architecture has:

- `MealEntry` — stored in `MealStore.meals` as an in-memory array
- `MealRepository` — a protocol in `CVDomain` with `allMeals()` and `add(meal:)` methods
- `InMemoryMealRepository` — test double for UI tests and fall-backs

## Options considered

| Option | Pros | Cons |
|--------|------|------|
| SQLite/GRDB | ACID transactions, indexed queries, cross-platform | Additional dependency |
| Core Data | Integrated with iOS | Overkill, heavy weight |
| UserDefaults | Built-in | No proper queries, not designed for model storage |
| CloudKit | Sync across devices | Requires network, Apple servers |

## Chosen solution

GRDB provides a lightweight, type-safe wrapper around SQLite that integrates well with Swift code. The database stores meals in a single table with JSON-encoded columns for complex objects.

## Storage schema

```sql
CREATE TABLE meal_entry (
    id             TEXT PRIMARY KEY NOT NULL, -- MealEntry UUID string
    food_id        TEXT NOT NULL,             -- FoodID raw value (plain text)
    food_snapshot  TEXT NOT NULL,             -- JSON-encoded FoodRecord (per-100g facts)
    amount         TEXT NOT NULL,             -- JSON-encoded NutritionAmount
    result         TEXT NOT NULL,             -- JSON-encoded NutritionResult
    created_at     INTEGER NOT NULL,          -- milliseconds since 1970 UTC
    schema_version INTEGER NOT NULL           -- row format version (currently 1)
);
CREATE INDEX meal_entry_created_at ON meal_entry(created_at);
```

### Data types

- `created_at` is stored as INTEGER milliseconds (not REAL) to preserve exact
  timestamps without floating-point drift. `MealLogger` rounds new timestamps to
  whole milliseconds (`Date.roundedToMilliseconds`), so a meal reloads exactly
  equal to the one that was saved.
- A row that cannot be decoded throws `SQLiteMealRepositoryError.corruptRow`
  instead of crashing the app.
- Complex objects (`FoodRecord`, `NutritionAmount`, `NutritionResult`) are JSON-
  encoded in TEXT columns. This ensures `Decimal` values round-trip exactly through
  the database without passing through `Double`/`REAL`.
- Primary key is the meal UUID, enabling stable lookups.

### Ordering

Query results are sorted by `created_at DESC, rowid DESC` to return meals newest-first
with stable insertion-order tiebreaking. SQLite's `rowid` provides an implicit
auto-incrementing insertion order, avoiding the need for UUID comparisons.

## File protection

The database file is created with `.completeUntilFirstUserAuthentication` protection,
ensuring:

- Data is encrypted on disk
- App can access the file immediately after device unlock (no user interaction needed)
- File is protected even if the device is compromised before first unlock

## Error handling

The app attempts to open SQLite on launch. If it fails (e.g., file permissions,
corrupted database), it falls back to `InMemoryMealRepository`. Persistence errors
are surfaced through `MealStore.storeError` for UI display.

## Migration strategy

Version 1 migration creates the table. Future migrations can be added by registering
new migrator versions. The `schema_version` column in each row allows tracking which
schema version produced a given row (useful for analytics/debugging).

## Alternatives rejected

- **Core Data:** Overkill for simple key-value storage. GRDB is lighter and more
  predictable.
- **Realm:** Additional dependency with commercial licensing options; SQLite is
  standard on iOS.
- **Key-value store:** No ability to query or filter meals efficiently.