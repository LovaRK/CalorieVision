#!/usr/bin/env python3
"""Export valid calculator fixtures as platform-neutral decimal-string vectors."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "Tests/CVNutritionTests/Fixtures/golden_cases.json"
DESTINATION = ROOT / "docs/golden/nutrition-vectors.json"

def main() -> None:
    source = json.loads(SOURCE.read_text(), parse_int=str, parse_float=str)
    vectors = [
        {"id": case_["food"]["id"]["rawValue"], "food": case_["food"],
         "amount": case_["amount"], "expected": case_["expected"]}
        for case_ in source["cases"] if "expected" in case_
    ]
    DESTINATION.parent.mkdir(parents=True, exist_ok=True)
    DESTINATION.write_text(json.dumps({"formatVersion": 1, "vectors": vectors}, indent=2) + "\n")

if __name__ == "__main__":
    main()
