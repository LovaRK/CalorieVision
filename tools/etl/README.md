# Nutrition data ETL

Builds `App/Resources/nutrition.sqlite` from USDA FoodData Central. Runs on a Mac,
never in the app. Python 3 standard library only. Rules: `docs/adr/ADR-009-nutrition-reference-data.md`.

## Rebuild

1. Download these three files from https://fdc.nal.usda.gov/download-datasets/ into
   `tools/etl/data/raw/` and unzip each into a folder of the same name
   (the folder is git-ignored):
   - `FoodData_Central_survey_food_json_2024-10-31.zip`
   - `FoodData_Central_foundation_food_json_2026-10-29.zip`
   - `FoodData_Central_sr_legacy_food_json_2018-04.zip`
2. `python3 tools/etl/build_nutrition_db.py` — prints a summary (foods, servings,
   skipped, size, `database_version`).
3. Commit the new `App/Resources/nutrition.sqlite`.

## Add or change an Indian/everyday food

Edit `tools/etl/indian_seed.json`: point `fdc_id` at an existing USDA record and add
`display_name` + `aliases`. Never add nutrition numbers there. The build fails if the
record is missing or lacks energy/protein/fat/carbohydrate/fiber.

## Tests

```
python3 -m unittest discover -s tools/etl/tests
```

The Swift test database is built from the same fixtures:

```
python3 tools/etl/build_nutrition_db.py --raw tools/etl/tests/fixtures/raw \
  --seed tools/etl/tests/fixtures/seed.json \
  --out Tests/CVPersistenceTests/Fixtures/nutrition-fixture.sqlite
```
