# ADR-025 — One damaged meal must not hide the history

- **Status:** Accepted
- **Date:** 2026-11-16

## Decision

`MealRepository.loadMeals()` returns the readable meals plus the ids of rows that could not be read. The app uses it
everywhere meals are loaded (launch, every refresh, after an import). `allMeals()` stays strict (it still throws on
a damaged row) for callers and tests that must not skip anything.

- A damaged row (bad id, broken JSON) is **skipped, not deleted**. Its data stays in the database for repair or
  export by a developer; the app never destroys what it cannot read.
- The user sees a banner: "1 saved meal could not be read and is not shown. The rest of your history is safe. (id: …)".
  It returns after every reload while the row exists, so the user is never left believing the totals are complete.
- Before this change one damaged row made the whole load fail, so Today, History, the trend and the widget all
  showed an empty app (found by accident with a hand-made test row).
- Totals, the trend, the widget and export use the readable meals only; they do not guess at the hidden one.

## Not done

- Repair or delete of a damaged row from the app.
- The same treatment for templates, favorites and custom measures (they fail loudly and are not on the main screens).
