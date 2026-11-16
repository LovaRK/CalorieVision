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

`tools/etl/indian_seed.json` (display names and search aliases) is original work for
this project. It contains no nutrition values.

## Not used

No commercial, scraped or AI-generated nutrition data is included.
