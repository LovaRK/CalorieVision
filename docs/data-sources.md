# Data sources and attribution

## USDA FoodData Central

All nutrition values and portion weights in `App/Resources/nutrition.sqlite` come from
USDA FoodData Central, which is in the public domain (CC0 1.0).

> U.S. Department of Agriculture, Agricultural Research Service. FoodData Central.
> https://fdc.nal.usda.gov/

| Dataset | File | SHA-256 (first 16) |
|---|---|---|
| Survey (FNDDS) | `FoodData_Central_survey_food_json_2024-10-31.zip` | `dfb06ae7ddc397cc` |
| Foundation Foods | `FoodData_Central_foundation_food_json_2026-10-29.zip` | `dd414cc9f1a13262` |
| SR Legacy | `FoodData_Central_sr_legacy_food_json_2018-04.zip` | `0fe8ae486a2c8eb4` |

Downloaded from https://fdc.nal.usda.gov/download-datasets/ on 2026-11-15. Full
hashes of the extracted JSON are stored in the database's `data_source` table.

## Curated names and aliases

`tools/etl/indian_seed.json` (display names, search aliases, and Hindi/Telugu/Tamil/Malayalam transliterated
search terms) is original work for this project. It contains no nutrition values: every entry points at a real
USDA record by `fdc_id`. 131 foods are curated (68 at the start, +63 in X4). Each new entry carries `match`:
- `strong`: USDA has this food or ingredient itself (for example "Vada", "Buttermilk", "Tamarind", "Cilantro, raw").
- `weak`: a proxy, always with a `note` saying why it is only approximate (ice cream for kulfi, brown sugar for
  jaggery, plain liquid yogurt for lassi, a US lamb-with-gravy dish for mutton curry, a US potato patty for aloo tikki,
  lemonade for nimbu pani). Proxy names say so ("Ice cream (kulfi proxy)").
Tests (`tools/etl/tests/test_seed_integrity.py`) check that every entry is unique, has a note if weak, and is found
first by each of its aliases using the app's real search query.

## Not used

No commercial, scraped or AI-generated nutrition data is included.
