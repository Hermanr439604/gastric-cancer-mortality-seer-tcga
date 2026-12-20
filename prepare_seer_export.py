"""Project a SEER*Stat case listing into the ordered fields used by this study."""
import argparse
import csv
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("export", type=Path)
args = parser.parse_args()
destination = Path("work/stomach_2010_2023.csv")
if args.export.resolve() == destination.resolve():
    parser.error("the input and destination must be different files")
with Path("docs/seer_export_header.csv").open(newline="", encoding="utf-8") as file:
    fields = next(csv.reader(file))

with args.export.open(newline="", encoding="utf-8-sig") as source:
    reader = csv.reader(source)
    header = next(reader)
    duplicates = [field for field in fields if header.count(field) > 1]
    absent = [field for field in fields if field not in header]
    if duplicates or absent:
        parser.error(f"Duplicate fields: {duplicates}; Missing fields: {absent}")
    columns = [header.index(field) for field in fields]
    years = {str(year) for year in range(2010, 2024)}
    sites = {str(site) for site in range(160, 170)}
    temporary = destination.with_suffix(".tmp")
    try:
        with temporary.open("w", newline="", encoding="utf-8") as file:
            writer = csv.writer(file)
            writer.writerow(fields)
            count = 0
            for line, row in enumerate(reader, 2):
                if len(row) != len(header):
                    raise ValueError(f"Unexpected column count on source line {line}")
                year, site = row[columns[0]], row[columns[1]]
                if year in years and site in sites:
                    writer.writerow([row[index] for index in columns])
                    count += 1
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
print(f"Wrote {count:,} gastric tumour records to the local work directory.")
