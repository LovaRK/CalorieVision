# ADR-024 — Import / restore from an export file

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

Settings › Your data › "Import from a file…" restores a file written by Export (ADR-017). It is a two-step flow:
a **preview** that changes nothing ("Will add 12 meals, 2 templates, 1 favorite, your goal. 3 meals are already
here and stay unchanged."), then **Import** after the user confirms.

- **Version check:** only `formatVersion` 1 is accepted. A newer file gets "from a newer version, update the app";
  garbage, truncated or wrongly typed JSON gets "not a CalorieVision export or damaged". Nothing is imported in
  either case.
- **Merge rules:** meals with an id already in the app are left untouched (never duplicated, never overwritten);
  templates and favorites likewise; a goal is imported only if the user has none and it passes the normal goal
  rules (500–10,000 kcal, macros 1–1,000 g). Repeats inside the file are added once.
- **Saved numbers are used as they are.** Nothing is recalculated, so a restore never changes history. Meals whose
  numbers are unusable (negative values, no weight, no food name) are skipped and named in the preview.
- **All or nothing:** one SQLite transaction (`SQLiteUserDataImporter`) with plain INSERTs, so an id that appeared
  after the preview aborts everything. Tested by forcing a failure part-way and checking nothing remained.
- **Idempotent:** importing the same file twice adds nothing the second time (tested).
- Meals are inserted oldest first so meals with identical timestamps keep their order.
- Disabled, with the reason, when storage could not be opened (in-memory fallback), like Delete all.

## Not included

- Custom household measures and remembered photo choices (not in format 1).
- Merging by content (a meal re-logged by hand is a different meal); replacing instead of merging.
- Health re-export: restored meals older than the Health sync start are not written to Health (ADR-016).
