"""Integrity of the curated seed and the shipped database (ADR-009, X4).

Reads the real `indian_seed.json` and `App/Resources/nutrition.sqlite`. Rebuild the database after editing the seed.
"""
import json
import os
import re
import sqlite3
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SEED = os.path.join(ROOT, "tools", "etl", "indian_seed.json")
DB = os.path.join(ROOT, "App", "Resources", "nutrition.sqlite")


def tokens(query):
    return [t for t in re.split(r"[^0-9a-z]+", query.lower()) if t][:8]


def search(db, query, limit=25):
    """The same query SQLiteFoodRepository.search runs (exact alias first, then curated, prefix, dataset...)."""
    toks = tokens(query)
    match = " ".join(f'"{t}"*' if i == len(toks) - 1 else f'"{t}"' for i, t in enumerate(toks))
    phrase = " ".join(toks)
    prefix = phrase.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
    rows = db.execute(
        """
        SELECT f.id FROM food_fts JOIN food f ON f.id = food_fts.food_id
        WHERE food_fts MATCH :match
        ORDER BY EXISTS (SELECT 1 FROM food_alias a WHERE a.food_id = f.id AND a.alias = :phrase) DESC,
                 f.curated_rank IS NULL,
                 lower(f.name) LIKE :prefix ESCAPE '\\' DESC,
                 f.dataset_rank,
                 bm25(food_fts, 0.0, 10.0, 8.0, 1.0),
                 length(f.name),
                 f.id
        LIMIT :limit
        """,
        {"match": match, "phrase": phrase, "prefix": prefix, "limit": limit},
    ).fetchall()
    return [r[0] for r in rows]


class SeedIntegrityTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(SEED, encoding="utf-8") as handle:
            cls.foods = json.load(handle)["foods"]

    def test_entries_have_only_names_and_notes_never_nutrition_numbers(self):
        allowed = {"fdc_id", "display_name", "aliases", "match", "note"}
        for food in self.foods:
            self.assertLessEqual(set(food), allowed, food["display_name"])
            self.assertIsInstance(food["fdc_id"], int)
            self.assertTrue(food["display_name"].strip())
            self.assertTrue(food["aliases"], f"{food['display_name']} needs at least one alias")

    def test_each_usda_record_is_listed_once(self):
        ids = [food["fdc_id"] for food in self.foods]
        self.assertEqual(len(ids), len(set(ids)))

    def test_aliases_are_unique_across_the_whole_seed(self):
        seen = {}
        for food in self.foods:
            for alias in [food["display_name"], *food["aliases"]]:
                key = alias.lower().strip()
                if key in seen and seen[key] != food["display_name"]:
                    self.fail(f"alias {alias!r} used by {seen[key]!r} and {food['display_name']!r}")
                seen[key] = food["display_name"]

    def test_weak_matches_always_explain_themselves(self):
        for food in self.foods:
            if food.get("match") == "weak":
                self.assertTrue(food.get("note"), f"{food['display_name']} is a proxy and needs a note")
            self.assertIn(food.get("match", "strong"), {"strong", "weak"})

    def test_there_are_at_least_130_curated_foods(self):
        self.assertGreaterEqual(len(self.foods), 130)


@unittest.skipUnless(os.path.exists(DB), "shipped database not present")
class ShippedDatabaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(SEED, encoding="utf-8") as handle:
            cls.foods = json.load(handle)["foods"]
        cls.db = sqlite3.connect(DB)

    def test_every_seed_entry_is_in_the_database_in_seed_order(self):
        rows = dict(self.db.execute("SELECT fdc_id, curated_rank FROM food WHERE curated_rank IS NOT NULL"))
        self.assertEqual(len(rows), len(self.foods))
        for rank, food in enumerate(self.foods):
            self.assertEqual(rows.get(food["fdc_id"]), rank, food["display_name"])

    def test_every_alias_finds_its_food_first(self):
        for food in self.foods:
            expected = f"fdc:{food['fdc_id']}"
            for alias in [food["display_name"], *food["aliases"]]:
                results = search(self.db, alias)
                self.assertTrue(results, alias)
                if tokens(alias):
                    self.assertEqual(results[0], expected, f"searching {alias!r} should find {food['display_name']!r} first")

    def test_curated_foods_have_real_energy_values(self):
        for food in self.foods:
            kcal = self.db.execute("SELECT kcal_per_100g FROM food WHERE fdc_id = ?", (food["fdc_id"],)).fetchone()
            self.assertIsNotNone(kcal, food["display_name"])
            self.assertGreaterEqual(float(kcal[0]), 0)
            self.assertLessEqual(float(kcal[0]), 900)


if __name__ == "__main__":
    unittest.main()
