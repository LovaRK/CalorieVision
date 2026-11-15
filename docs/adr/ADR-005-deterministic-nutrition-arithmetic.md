# ADR-005 — Deterministic Nutrition Arithmetic

- **Status:** Accepted
- **Date:** 2026-11-15

## Decision

Implement nutrition calculation in a pure, dependency-light Swift package
(`CVNutrition`) using `Decimal` arithmetic exclusively (never `Double`/`Float`).
Every result is versioned and carries `sourceProvenance`, `databaseVersion`, and `calculationVersion` as separate fields. Outputs are rounded half-up:
kilocalories to whole numbers, macronutrients (protein/carbohydrates/fat/fiber)
and `gramsUsed` to 0.1 g.

## Why

Nutrition numbers are the product's single source of truth. Recognition and
portion estimates must never become calorie truth; they must always be converted
through one deterministic calculator so the same inputs always produce the same
numbers, reproducible in tests and across platforms.

## Rounding policy

- Kilocalories: round half-up to 0 decimal places.
- Protein, carbohydrates, fat, fiber grams: round half-up to 1 decimal place.
- `gramsUsed`: round half-up to 1 decimal place.
- Implemented with `NSDecimalRound(_:_:_: .plain)`. `.plain` is
  round-half-away-from-zero, which equals round-half-up for the non-negative
  values produced by this calculator.

## Signature change from PRD v3.2 §11.1

The PRD shows `NutritionCalculating.calculate` as non-throwing. This
implementation adds `throws` so negative amounts, zero/negative serving counts,
unknown serving IDs, and invalid food records are rejected deterministically
rather than producing garbage results. This is a deliberate, documented
deviation.

## Rejected options

- `Double`/`Float` arithmetic: binary floating point cannot represent values
  like 0.1 or 0.15 exactly and would make calorie results non-deterministic.
- Deriving calorie truth directly from model outputs: violates the
  "AI proposes, deterministic code calculates, user confirms" principle.
- No versioning/provenance on results: would make historical numbers
  unreproducible after data or formula updates.
