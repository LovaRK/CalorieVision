# ADR-017 — Data export and delete-all

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Settings (gear on Today) offers two data-ownership actions, both local.

**Export.** One JSON file (`CalorieVision-export-YYYY-MM-DD.json`) with meals (food snapshot,
amount, saved result), templates, favorite food IDs and the daily goal, `formatVersion: 1`.
- Times are written with milliseconds, *rounded* (a first fix used the formatter's default, which truncated and let about half of all times drift by 1 ms; a test now checks all 1,000 millisecond values).
- Numbers are the saved results, not recalculated. Dates are ISO 8601 with milliseconds (the
  precision meals are stored with); a first draft used whole seconds and lost time.
- The file is written to the temporary folder with complete file protection, shared through the
  system share sheet, and deleted when Settings closes or data is erased.
- Not included: remembered photo choices and barcode links (not user-facing records), and the
  bundled USDA data. A future format version can add them.

**Delete all.** `UserDataEraser` empties every user table in one transaction (all or nothing),
then vacuums so deleted rows are not left in free pages. The bundled reference foods are untouched.
- Table order matters: `barcode_link` before `user_food` (foreign key). A test fails if a
  migration adds a user table the eraser does not know about.
- After erase: the store resets, the widget snapshot is rewritten (empty), Health sync state is
  cleared and turned off. Entries already in Apple Health are **not** removed (the screen says so).
- The button is disabled with an explanation when storage could not be opened (in-memory fallback).
- Confirmation: a destructive dialog stating it cannot be undone.

## Not done (C1b)

- Energy (kcal/kJ) and weight (g/oz) display preferences: they touch ~15 display sites and
  need a single formatter; tracked separately.
- Importing an export file (restore). Format is versioned so it can be added.
