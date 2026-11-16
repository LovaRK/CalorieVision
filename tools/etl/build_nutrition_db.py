#!/usr/bin/env python3
"""Build CalorieVision's offline nutrition reference database.

Runs on a developer Mac, never inside the app (PRD section 13: "Run ETL outside
the app. Ship a compact, versioned SQLite reference database").

Inputs  : USDA FoodData Central JSON downloads (CC0) in --raw, plus a curated
          seed file that maps Indian/everyday names onto real USDA records.
Output  : one SQLite file with tables food, serving, food_alias, data_source,
          db_meta and an FTS5 index food_fts.

Rules (see docs/adr/ADR-009-nutrition-reference-data.md):
- Values are per 100 g, copied from USDA as exact decimal text (no float math).
- Energy: USDA "Energy" (208, kcal); else Atwater specific (958); else Atwater
  general (957). The basis used is stored per food.
- A food is skipped unless it has energy, protein, fat, carbohydrate AND fiber.
  Missing values are never filled with zero.
- Portions with no weight, "Quantity not specified", "Guideline amount ..." or
  "surface inch" are dropped.
- Every seed fdc_id must exist and pass the rules, or the build fails.

Standard library only. Usage:
    python3 tools/etl/build_nutrition_db.py                    # real build
    python3 tools/etl/build_nutrition_db.py --raw R --seed S --out O
"""
from __future__ import annotations

import argparse
import glob
import hashlib
import json
import os
import re
import sqlite3
import sys
from dataclasses import dataclass, field
from decimal import Decimal

ETL_VERSION = "1.0.0"

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))

# (source id prefix, glob under --raw, top-level JSON key, display name, rank for ordering)
DATASETS = [
    ("usda-fndds", "*survey_food_json*/*.json", "SurveyFoods", "USDA FoodData Central - Survey (FNDDS)", 0),
    ("usda-foundation", "*foundation_food_json*/*.json", "FoundationFoods", "USDA FoodData Central - Foundation Foods", 1),
    ("usda-sr-legacy", "*sr_legacy_food_json*/*.json", "SRLegacyFoods", "USDA FoodData Central - SR Legacy", 2),
]

ENERGY_NUMBERS = ("208", "958", "957")  # preference order
MACRO_NUMBERS = {"203": "protein", "204": "fat", "205": "carbohydrate", "291": "fiber"}

SKIP_PORTION = re.compile(r"quantity not specified|guideline amount|surface inch", re.I)

SCHEMA = """
CREATE TABLE db_meta (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL);
CREATE TABLE data_source (
    id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, release TEXT NOT NULL,
    license TEXT NOT NULL, url TEXT NOT NULL, file_sha256 TEXT NOT NULL,
    food_count INTEGER NOT NULL
);
CREATE TABLE food (
    id TEXT PRIMARY KEY NOT NULL,          -- "fdc:<fdcId>"
    fdc_id INTEGER NOT NULL,
    name TEXT NOT NULL,                    -- display name (curated) or USDA description
    source_name TEXT NOT NULL,             -- USDA description, unchanged
    category TEXT NOT NULL,
    source_id TEXT NOT NULL REFERENCES data_source(id),
    dataset_rank INTEGER NOT NULL,         -- 0 FNDDS, 1 Foundation, 2 SR Legacy
    curated_rank INTEGER,                  -- seed order (0-based) or NULL
    kcal_per_100g TEXT NOT NULL,           -- decimal text, never REAL
    protein_per_100g TEXT NOT NULL,
    carbohydrate_per_100g TEXT NOT NULL,
    fat_per_100g TEXT NOT NULL,
    fiber_per_100g TEXT NOT NULL,
    energy_basis TEXT NOT NULL             -- "208", "958" or "957"
);
CREATE TABLE serving (
    food_id TEXT NOT NULL REFERENCES food(id),
    id TEXT NOT NULL,                      -- "p<portion id>"
    name TEXT NOT NULL,
    grams TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    PRIMARY KEY (food_id, id)
);
CREATE TABLE food_alias (
    food_id TEXT NOT NULL REFERENCES food(id),
    alias TEXT NOT NULL,
    PRIMARY KEY (food_id, alias)
);
CREATE INDEX food_curated ON food(curated_rank) WHERE curated_rank IS NOT NULL;
CREATE VIRTUAL TABLE food_fts USING fts5(
    food_id UNINDEXED, name, aliases, source_name,
    tokenize = 'unicode61 remove_diacritics 2'
);
"""


def dec_text(value) -> str:
    """Exact decimal text with no exponent ("1E+2" -> "100", "3.330" kept)."""
    d = value if isinstance(value, Decimal) else Decimal(str(value))
    text = format(d, "f")
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return text or "0"


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


@dataclass
class Food:
    fdc_id: int
    source_name: str
    category: str
    source_id: str
    dataset_rank: int
    values: dict
    energy_basis: str
    servings: list = field(default_factory=list)


def nutrient_map(food: dict) -> dict:
    out = {}
    for fn in food.get("foodNutrients") or []:
        n = fn.get("nutrient") or {}
        number, amount = n.get("number"), fn.get("amount")
        if number and amount is not None and number not in out:
            out[number] = amount
    return out


def portion_name(p: dict) -> str | None:
    if p.get("portionDescription"):  # FNDDS style
        return p["portionDescription"].strip()
    amount = p.get("amount", p.get("value"))
    unit = ((p.get("measureUnit") or {}).get("name") or "").strip()
    modifier = (p.get("modifier") or "").strip()
    parts = []
    if amount is not None:
        parts.append(dec_text(amount))
    if unit and unit != "undetermined":
        parts.append(unit)
    if modifier and not modifier.isdigit():
        parts.append(modifier)
    name = " ".join(parts).strip()
    return name or None


def parse_food(raw: dict, source_id: str, rank: int, stats: dict) -> Food | None:
    nutrients = nutrient_map(raw)
    energy_basis = next((n for n in ENERGY_NUMBERS if n in nutrients), None)
    missing = [k for k in MACRO_NUMBERS if k not in nutrients]
    if energy_basis is None or missing:
        stats["skipped_missing_nutrients"] += 1
        return None
    values = {"kcal": dec_text(nutrients[energy_basis])}
    for number, key in MACRO_NUMBERS.items():
        values[key] = dec_text(nutrients[number])
    if any(Decimal(v) < 0 for v in values.values()):
        stats["skipped_negative"] += 1
        return None

    category = (
        (raw.get("wweiaFoodCategory") or {}).get("wweiaFoodCategoryDescription")
        or (raw.get("foodCategory") or {}).get("description")
        or ""
    )
    food = Food(
        fdc_id=int(raw["fdcId"]), source_name=raw["description"].strip(), category=category,
        source_id=source_id, dataset_rank=rank, values=values, energy_basis=energy_basis,
    )
    seen = set()
    portions = sorted(raw.get("foodPortions") or [], key=lambda p: (p.get("sequenceNumber") or 0, p.get("id") or 0))
    for p in portions:
        grams = p.get("gramWeight")
        name = portion_name(p)
        if not name or grams is None or Decimal(str(grams)) <= 0 or SKIP_PORTION.search(name):
            continue
        key = name.lower()
        if key in seen:
            continue
        seen.add(key)
        food.servings.append((f"p{p.get('id')}", name, dec_text(grams)))
    return food


def build(raw_dir: str, seed_path: str, out_path: str) -> dict:
    with open(seed_path, encoding="utf-8") as f:
        seed = json.load(f)["foods"]
    stats = {"skipped_missing_nutrients": 0, "skipped_negative": 0, "duplicates": 0}
    foods: dict[int, Food] = {}
    sources = []

    for source_prefix, pattern, key, name, rank in DATASETS:
        paths = sorted(glob.glob(os.path.join(raw_dir, pattern)))
        if not paths:
            raise SystemExit(f"missing dataset {name} ({pattern}) under {raw_dir}")
        path = paths[-1]
        release_match = re.search(r"(\d{4}-\d{2}(?:-\d{2})?)", os.path.basename(os.path.dirname(path)) + os.path.basename(path))
        release = release_match.group(1) if release_match else "unknown"
        source_id = f"{source_prefix}-{release}"
        with open(path, encoding="utf-8") as f:
            data = json.load(f, parse_float=Decimal)
        count = 0
        for raw in data[key]:
            food = parse_food(raw, source_id, rank, stats)
            if food is None:
                continue
            if food.fdc_id in foods:
                stats["duplicates"] += 1
                continue
            foods[food.fdc_id] = food
            count += 1
        sources.append((source_id, name, release, "CC0 1.0 (public domain)",
                        "https://fdc.nal.usda.gov/download-datasets/", sha256(path), count))

    curated = {}
    for i, entry in enumerate(seed):
        fdc_id = int(entry["fdc_id"])
        if fdc_id not in foods:
            raise SystemExit(f"seed entry {entry['display_name']!r} -> fdc {fdc_id} is missing or lacks required nutrients")
        if fdc_id in curated:
            raise SystemExit(f"seed lists fdc {fdc_id} twice")
        aliases = sorted({a.strip().lower() for a in entry.get("aliases", []) if a.strip()})
        curated[fdc_id] = (i, entry["display_name"].strip(), aliases)

    digest = hashlib.sha256()
    digest.update(ETL_VERSION.encode())
    for s in sources:
        digest.update(s[5].encode())
    for extra in (seed_path, os.path.abspath(__file__)):
        with open(extra, "rb") as f:
            digest.update(f.read())
    version = f"{ETL_VERSION}+{digest.hexdigest()[:12]}"

    if os.path.exists(out_path):
        os.remove(out_path)
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    db = sqlite3.connect(out_path)
    db.executescript(SCHEMA)
    db.executemany("INSERT INTO data_source VALUES (?,?,?,?,?,?,?)", sources)
    meta = {
        "database_version": version,
        "etl_version": ETL_VERSION,
        "nutrient_basis": "per 100 g",
        "citation": "U.S. Department of Agriculture, Agricultural Research Service. FoodData Central. fdc.nal.usda.gov.",
    }
    db.executemany("INSERT INTO db_meta VALUES (?,?)", sorted(meta.items()))

    for fdc_id in sorted(foods):
        f = foods[fdc_id]
        rank_name_aliases = curated.get(fdc_id)
        curated_rank = rank_name_aliases[0] if rank_name_aliases else None
        name = rank_name_aliases[1] if rank_name_aliases else f.source_name
        aliases = rank_name_aliases[2] if rank_name_aliases else []
        food_id = f"fdc:{fdc_id}"
        db.execute(
            "INSERT INTO food VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            (food_id, fdc_id, name, f.source_name, f.category, f.source_id, f.dataset_rank, curated_rank,
             f.values["kcal"], f.values["protein"], f.values["carbohydrate"], f.values["fat"], f.values["fiber"],
             f.energy_basis),
        )
        for order, (sid, sname, grams) in enumerate(f.servings):
            db.execute("INSERT INTO serving VALUES (?,?,?,?,?)", (food_id, sid, sname, grams, order))
        for alias in aliases:
            db.execute("INSERT INTO food_alias VALUES (?,?)", (food_id, alias))
        db.execute("INSERT INTO food_fts (food_id, name, aliases, source_name) VALUES (?,?,?,?)",
                   (food_id, name, " ".join(aliases), f.source_name))

    db.execute("INSERT INTO food_fts(food_fts) VALUES ('optimize')")
    db.commit()
    db.execute("VACUUM")
    db.close()

    summary = {
        "database_version": version,
        "foods": len(foods),
        "curated": len(curated),
        "servings": sum(len(f.servings) for f in foods.values()),
        "size_bytes": os.path.getsize(out_path),
        **stats,
        "sources": {s[0]: s[6] for s in sources},
    }
    return summary


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--raw", default=os.path.join(HERE, "data", "raw"))
    parser.add_argument("--seed", default=os.path.join(HERE, "indian_seed.json"))
    parser.add_argument("--out", default=os.path.join(REPO, "App", "Resources", "nutrition.sqlite"))
    args = parser.parse_args(argv)
    summary = build(args.raw, args.seed, args.out)
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
