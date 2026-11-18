#!/usr/bin/env python3
"""Fail fast when the supported Hindi/Telugu catalogs drift out of sync."""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
CATALOGS = [
    ROOT / "App" / "Localizable.xcstrings",
    ROOT / "App" / "InfoPlist.xcstrings",
    ROOT / "Widget" / "Localizable.xcstrings",
]
STRING_TABLES = [
    ROOT / "Sources" / target / "Resources" / language / "Localizable.strings"
    for target in ("CVLogFeature", "CVCapture")
    for language in ("en.lproj", "hi.lproj", "te.lproj")
]

def fail(message: str) -> None:
    print(f"LOCALIZATION CHECK: FAIL: {message}")
    raise SystemExit(1)

for catalog in CATALOGS:
    try:
        strings = json.loads(catalog.read_text())["strings"]
    except (OSError, ValueError, KeyError) as error:
        fail(f"cannot read {catalog.relative_to(ROOT)}: {error}")
    for key, value in strings.items():
        localizations = value.get("localizations", {})
        for language in ("hi", "te"):
            unit = localizations.get(language, {}).get("stringUnit", {})
            if unit.get("state") != "translated" or not unit.get("value", "").strip():
                fail(f"{catalog.relative_to(ROOT)}:{key} lacks {language}")

for table in STRING_TABLES:
    if not table.is_file():
        fail(f"missing package table {table.relative_to(ROOT)}")
    for line in table.read_text().splitlines():
        if line.startswith('"') and '" = ""' in line:
            fail(f"empty value in {table.relative_to(ROOT)}")

print("LOCALIZATION CHECK: PASS (3 catalogs; 2 package targets; hi + te)")
