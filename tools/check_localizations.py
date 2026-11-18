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
UNCHANGED_TRANSLATED_VALUES = {"%@ · %@", "%@ / %@", "%@ / %@ g", "CalorieVision"}
MACHINE_DRAFT_MARKER = "Machine-drafted translation; pending native-speaker review."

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
        english = localizations.get("en", {}).get("stringUnit", {}).get("value", key)
        for language in ("hi", "te"):
            unit = localizations.get(language, {}).get("stringUnit", {})
            state = unit.get("state")
            translated = unit.get("value", "").strip()
            if state == "new":
                continue
            if state != "translated" or not translated:
                fail(f"{catalog.relative_to(ROOT)}:{key} lacks {language}")
            if translated == english and english not in UNCHANGED_TRANSLATED_VALUES:
                fail(f"{catalog.relative_to(ROOT)}:{key} falsely marks English as {language}")

for table in STRING_TABLES:
    if not table.is_file():
        fail(f"missing package table {table.relative_to(ROOT)}")
    if table.parent.name in {"hi.lproj", "te.lproj"} and MACHINE_DRAFT_MARKER not in table.read_text():
        fail(f"{table.relative_to(ROOT)} lacks machine-draft review marker")
    for line in table.read_text().splitlines():
        if line.startswith('"') and '" = ""' in line:
            fail(f"empty value in {table.relative_to(ROOT)}")

print("LOCALIZATION CHECK: PASS (3 catalogs; 2 package targets; hi + te)")
