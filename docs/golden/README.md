# Nutrition golden vectors

`nutrition-vectors.json` is generated from the Swift golden fixture with
`python3 tools/export_golden_vectors.py`. Android and Web implementations must
parse every number as an exact decimal string and reproduce each expected result.

## What a vector contains

- `id`, `food` (per-100 g values and servings), `amount` (grams, or a serving id and count).
- Either `expected` (kilocalories, protein, carbohydrates, fat, fiber, gramsUsed) or `expectedError`
  (`negativeAmount`, `nonPositiveServingCount`, `unknownServingID`): inputs a port must reject rather than calculate.
- Rounding rule every port must reproduce: **half-up** (0.5 → 1, never banker's), kilocalories to whole numbers,
  macronutrients and `gramsUsed` to one decimal. The `rounding:` vectors sit exactly on those boundaries
  (for example 2.5 kcal → 3, 0.25 g → 0.3, 0.45 g → 0.5, and 0.14 g → 0.1 just below the boundary).
- There are also a half-serving vector (1.5 servings) and a household-measure vector (`hm:katori-150ml`).
- Every number is a decimal string; parse it with a decimal type, never a binary float.


## Frozen

`nutrition-vectors.sha256` pins the exact file. Changing a vector (or the rounding rule it encodes) is a product decision:
it needs the owner's explicit approval, then the checksum is updated in the same commit (`shasum -a 256 nutrition-vectors.json > nutrition-vectors.sha256`).
`tools/ci-local.sh` and CI both verify it.
