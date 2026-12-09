"""Check design examples. Optional: verify the two original UN files (Python 3)."""
from collections import defaultdict
import csv
from decimal import Decimal
import gzip
import io
import json
from pathlib import Path
import sys
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
BANDS = ((0, 17), (18, 34), (35, 49), (50, 64), (65, 100))
BUNDLE = 10_000


def check(condition, message):
    if not condition:
        raise ValueError(message)


def load_ages(stream):
    ages = defaultdict(dict)
    for row in csv.DictReader(stream):
        if (row["Time"], row["Variant"], row["LocTypeID"]) != ("2026", "Medium", "4"):
            continue
        place = row["LocID"].zfill(3)
        age = int(row["AgeGrpStart"])
        people = Decimal(row["PopTotal"]) * 1000
        check(people >= 0 and people == people.to_integral_value(), (place, age, people))
        check(age not in ages[place], (place, age, "duplicate"))
        ages[place][age] = int(people)
    return ages


def wpp_snapshot(base, update):
    with gzip.open(base, "rt", encoding="utf-8-sig", newline="") as f:
        ages = load_ages(f)
    with zipfile.ZipFile(update) as z, z.open("WPP2024_PopulationBySingleAgeSex_Medium_Update.csv") as data:
        revised = load_ages(io.TextIOWrapper(data, encoding="utf-8-sig", newline=""))
    check(set(revised) == {"768"} and "768" in ages, "Togo update")
    ages.update(revised)
    check(len(ages) == 237, "location count")
    for place, values in ages.items():
        check(set(values) == set(range(101)), (place, "age coverage"))
    rows = {p: [sum(v[a] for a in range(lo, hi + 1)) for lo, hi in BANDS] for p, v in ages.items()}
    return {"areas": len(rows), "world": list(map(sum, zip(*rows.values()))),
            "samples": {p: rows[p] for p in ("336", "410", "768", "798")}}


def main():
    ref = json.loads((HERE / "examples.json").read_text())
    charts = ROOT / "assets/audio"
    for key, expected in ref["songNotes"].items():
        spans = json.loads((charts / (key + ".json")).read_text())["spans"]
        check(sum(pitch > 0 for _, pitch in spans) == expected, key)
    for sent, target, expected in ref["percent"]:
        check(0 <= sent <= target and target > 0, "invalid fixture")
        bp = sent * 10000 // target
        shown = ("100%" if sent == target else "0%" if sent == 0 else "0.01% 미만" if bp == 0
                 else f"{bp // 100}.{bp % 100:02d}%")
        check(shown == expected, (sent, target, expected))
    owned, ready, sent = ref["wallet"]["start"]
    for op, amount, expected in ref["wallet"]["steps"]:
        if op == "punch":
            owned += amount * BUNDLE
        elif op == "delivery":
            owned -= amount * BUNDLE
            ready += amount * BUNDLE
        elif op == "dispatch":
            ready -= amount
            sent += amount
        else:
            check(op == "practice", op)
        check(min(owned, ready, sent) >= 0 and [owned, ready, sent] == expected, op)
    check(ref["population"]["world"][0] > 500 * ref["songNotes"]["jingle"] * BUNDLE, "500-round target")
    if len(sys.argv) == 3:
        check(wpp_snapshot(*sys.argv[1:]) == ref["population"], "UN snapshot differs")
    elif len(sys.argv) != 1:
        sys.exit("Usage: python check_design.py [age.csv.gz update.zip]")
    print("Design examples match" + (" and UN snapshot matches" if len(sys.argv) == 3 else ""))


if __name__ == "__main__":
    main()
