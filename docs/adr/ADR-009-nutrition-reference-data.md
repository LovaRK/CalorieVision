# ADR-009 — Nutrition reference data: USDA ETL into a bundled, versioned SQLite

- **Status:** Accepted
- **Date:** 2026-11-15

## Decision

Build the food catalog **outside the app** with `tools/etl/build_nutrition_db.py`
(Python standard library only) from USDA FoodData Central JSON downloads, and ship
the result as a **read-only, versioned SQLite file** (`App/Resources/nutrition.sqlite`).
The app never parses USDA files or calls a nutrition API at runtime (PRD §13).

## Sources (all CC0 1.0, public domain)

| Source id | Dataset | Release | Foods kept |
|---|---|---|---|
| `usda-fndds-2024-10-31` | Survey (FNDDS) — everyday dishes with real portion weights | 2024-10-31 | 5,431 |
| `usda-foundation-2026-10-29` | Foundation Foods | 2026-10-29 | 201 |
| `usda-sr-legacy-2018-04` | SR Legacy | 2018-04 | 7,231 |

Totals: 12,863 foods, 30,189 servings, ~7.4 MB. File hashes are recorded in the
`data_source` table; citation in `docs/data-sources.md`.

## Rules

- **Per 100 g, exact decimals.** Values are copied as decimal TEXT (JSON parsed with
  `Decimal`), and the app parses them straight into `Decimal`. Nothing passes through
  floating point.
- **Energy basis:** USDA "Energy" (208, kcal); otherwise Atwater specific (958);
  otherwise Atwater general (957). The basis used is stored per food (`energy_basis`).
- **No invented values.** A food is skipped unless it has energy, protein, fat,
  carbohydrate and fiber (786 skipped). Missing values are never filled with 0.
- **Servings** come only from USDA portions with a real gram weight. "Quantity not
  specified", "Guideline amount …" and "surface inch" portions are dropped.
- **Curated Indian/everyday foods** (`tools/etl/indian_seed.json`, 68 entries) only
  add a display name, search aliases (roti, chawal, dahi, bhindi …) and ordering.
  Every entry must point at a real USDA record that passes the rules, or the build
  fails. Dishes USDA does not have (e.g. dal makhani, rajma masala) are left out
  rather than estimated.
- **Versioning:** `db_meta.database_version` = ETL version + hash of inputs, seed and
  script. Every `FoodRecord` carries it, and every saved meal keeps it (PRD §21).

## Search

SQLite FTS5 over display name, aliases and the USDA description
(`unicode61 remove_diacritics 2`). User text is reduced to letter/digit tokens (no
FTS syntax can be injected); all tokens must match, the last as a prefix. Ranking is
deterministic: exact alias → curated → name prefix → dataset (FNDDS, Foundation,
SR Legacy) → bm25 → shorter name. Empty query → curated list in seed order.
Embeddings/RAG are not used (PRD §13.1).

## Consequences

- Rebuilding: download the three files into `tools/etl/data/raw/` (git-ignored) and
  run the script; commit the new `nutrition.sqlite`.
- Meals saved before this change reference the old `test-*` food IDs; they still show
  in history (snapshots), but relogging them reports "food not found".
- Indian coverage is limited to what USDA publishes. A dedicated Indian food
  composition source (e.g. IFCT) needs a licence review before it can be added.

## Rejected

- Calling the USDA API at runtime — breaks the offline contract and adds a dependency.
- Estimating missing nutrients or Indian dishes — violates "never fabricate".
- Shipping raw JSON — ~270 MB and slow to search.
