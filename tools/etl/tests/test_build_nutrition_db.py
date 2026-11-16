"""Tests for build_nutrition_db.py. Run: python3 -m unittest discover -s tools/etl/tests

All numbers in the fixtures are TEST VALUES shaped like USDA FoodData Central JSON.
"""
import json
import os
import sqlite3
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import build_nutrition_db as etl  # noqa: E402

RAW = os.path.join(HERE, "fixtures", "raw")
SEED = os.path.join(HERE, "fixtures", "seed.json")


class BuildTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = os.path.join(cls.tmp.name, "nutrition.sqlite")
        cls.summary = etl.build(RAW, SEED, cls.out)
        cls.db = sqlite3.connect(cls.out)

    @classmethod
    def tearDownClass(cls):
        cls.db.close()
        cls.tmp.cleanup()

    def one(self, sql, *args):
        return self.db.execute(sql, args).fetchone()

    def test_counts_and_skips(self):
        self.assertEqual(self.summary["foods"], 4)  # 1001, 1002, 2001, 3001
        self.assertEqual(self.summary["curated"], 3)
        self.assertEqual(self.summary["skipped_missing_nutrients"], 2)  # no fiber; no nutrients

    def test_food_without_fiber_is_skipped_not_zero_filled(self):
        self.assertIsNone(self.one("SELECT id FROM food WHERE fdc_id = 1003"))

    def test_values_are_exact_decimal_text(self):
        row = self.one("SELECT kcal_per_100g, protein_per_100g, carbohydrate_per_100g, fat_per_100g, fiber_per_100g, "
                       "typeof(protein_per_100g) FROM food WHERE id = 'fdc:1001'")
        self.assertEqual(row, ("299", "7.85", "46.1", "9.2", "9.7", "text"))
        self.assertEqual(self.one("SELECT fat_per_100g FROM food WHERE id = 'fdc:1002'")[0], "4.31")

    def test_energy_falls_back_to_atwater_specific(self):
        self.assertEqual(self.one("SELECT kcal_per_100g, energy_basis FROM food WHERE id = 'fdc:2001'"), ("229", "958"))

    def test_curated_display_name_aliases_and_rank(self):
        self.assertEqual(self.one("SELECT name, source_name, curated_rank FROM food WHERE id = 'fdc:1001'"),
                         ("Roti / Chapati (TEST VALUE)", "Bread, chappatti or roti (TEST VALUE)", 0))
        aliases = [r[0] for r in self.db.execute("SELECT alias FROM food_alias WHERE food_id = 'fdc:1001' ORDER BY alias")]
        self.assertEqual(aliases, ["chapati", "roti"])  # trimmed, lower-cased, de-duplicated
        self.assertIsNone(self.one("SELECT curated_rank FROM food WHERE id = 'fdc:2001'")[0])

    def test_unusable_portions_are_dropped(self):
        rows = self.db.execute("SELECT id, name, grams FROM serving WHERE food_id = 'fdc:1001' ORDER BY sort_order").fetchall()
        self.assertEqual(rows, [("p12", '1 medium chappatti or roti (7")', "40"),
                                ("p14", '1 large chappatti or roti (8")', "52.5")])
        self.assertEqual(self.db.execute("SELECT name, grams FROM serving WHERE food_id = 'fdc:3001'").fetchall(),
                         [("1 cup", "158")])
        self.assertEqual(self.db.execute("SELECT name, grams FROM serving WHERE food_id = 'fdc:2001'").fetchall(),
                         [("2 tablespoon", "33.9")])

    def test_full_text_search_finds_aliases(self):
        hit = self.one("SELECT food_id FROM food_fts WHERE food_fts MATCH 'chawal'")
        self.assertEqual(hit[0], "fdc:3001")
        hit = self.one("SELECT food_id FROM food_fts WHERE food_fts MATCH 'chapat*'")
        self.assertEqual(hit[0], "fdc:1001")

    def test_metadata_and_sources(self):
        version = self.one("SELECT value FROM db_meta WHERE key = 'database_version'")[0]
        self.assertTrue(version.startswith(etl.ETL_VERSION + "+"))
        sources = {r[0]: r[1] for r in self.db.execute("SELECT id, license FROM data_source")}
        self.assertEqual(set(sources), {"usda-fndds-2099-01-01", "usda-foundation-2099-01-01", "usda-sr-legacy-2099-01"})
        self.assertTrue(all("CC0" in lic for lic in sources.values()))

    def test_build_is_deterministic(self):
        again = os.path.join(self.tmp.name, "again.sqlite")
        summary = etl.build(RAW, SEED, again)
        self.assertEqual(summary["database_version"], self.summary["database_version"])
        db2 = sqlite3.connect(again)
        dump = lambda d: list(d.execute("SELECT * FROM food ORDER BY id"))  # noqa: E731
        self.assertEqual(dump(self.db), dump(db2))
        db2.close()


class SeedValidationTests(unittest.TestCase):
    def test_unknown_seed_fdc_id_fails_the_build(self):
        with tempfile.TemporaryDirectory() as tmp:
            seed = os.path.join(tmp, "seed.json")
            with open(seed, "w") as f:
                json.dump({"foods": [{"fdc_id": 999999, "display_name": "Ghost", "aliases": []}]}, f)
            with self.assertRaises(SystemExit):
                etl.build(RAW, seed, os.path.join(tmp, "x.sqlite"))

    def test_seed_entry_without_required_nutrients_fails_the_build(self):
        with tempfile.TemporaryDirectory() as tmp:
            seed = os.path.join(tmp, "seed.json")
            with open(seed, "w") as f:
                json.dump({"foods": [{"fdc_id": 1003, "display_name": "No fiber", "aliases": []}]}, f)
            with self.assertRaises(SystemExit):
                etl.build(RAW, seed, os.path.join(tmp, "x.sqlite"))


class DecimalTextTests(unittest.TestCase):
    def test_dec_text(self):
        from decimal import Decimal
        self.assertEqual(etl.dec_text(Decimal("1E+2")), "100")
        self.assertEqual(etl.dec_text(Decimal("3.330")), "3.33")
        self.assertEqual(etl.dec_text(Decimal("0.0")), "0")
        self.assertEqual(etl.dec_text(52.5), "52.5")


if __name__ == "__main__":
    unittest.main()
