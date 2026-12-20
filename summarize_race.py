import argparse
import csv
import sys
import re
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path("work").resolve()))
from audit_expanded_years import eligible_records

parser = argparse.ArgumentParser(description="Summarize registry-recorded race and ethnicity for the locked SEER cohorts.")
parser.add_argument("raw_export", type=Path)
parser.add_argument("summary_output", type=Path)
args = parser.parse_args()
selected = {(row[16], row[0], row[15]): row for row, t, n in eligible_records(2010, 2020, True)
            if re.fullmatch(r"T[1-4][a-c]?", t) and re.fullmatch(r"N[0-3][ab]?", n)}
assert len(selected) == 12581
observed = {}
with Path("work/stomach_2010_2023.csv").open(newline="") as file:
    fields = next(csv.reader(file))
with args.raw_export.open(newline="", encoding="utf-8-sig") as file:
    reader = csv.reader(file)
    header = next(reader)
    columns = [header.index(field) for field in fields]
    race = header.index("Race and origin recode (NHW, NHB, NHAIAN, NHAPI, Hispanic)")
    for row in reader:
        key = tuple(row[columns[index]] for index in (16, 0, 15))
        if key in selected and [row[index] for index in columns] == selected[key]:
            if key in observed and observed[key] != row[race]:
                raise ValueError("A selected registry record has inconsistent race and ethnicity coding.")
            observed[key] = row[race]
assert observed.keys() == selected.keys()
groups = ("development", "temporal_validation")
counts = {group: Counter() for group in groups}
for (_, year, _), value in observed.items():
    counts["temporal_validation" if year == "2020" else "development"][value] += 1
# Pool unresolved and small categories before public reporting.
labels = {
    "Non-Hispanic White": "Non-Hispanic White",
    "Non-Hispanic Black": "Non-Hispanic Black",
    "Non-Hispanic Asian or Pacific Islander": "Other non-Hispanic or unknown race",
    "Hispanic (All Races)": "Hispanic",
}
output = {group: Counter({label: 0 for label in labels.values()}) for group in groups}
for group, values in counts.items():
    for value, count in values.items():
        if value not in labels and not any(token in value.lower() for token in ("indian", "alaska", "unknown")):
            raise ValueError(f"Unexpected race and ethnicity category: {value!r}")
        output[group][labels.get(value, "Other non-Hispanic or unknown race")] += count
assert all(num >= 16 for group in groups for num in output[group].values())
with args.summary_output.open("w", newline="") as file:
    writer = csv.writer(file)
    writer.writerow(("category", *groups))
    for label in output[groups[0]]:
        writer.writerow((label, *(output[group][label] for group in groups)))
