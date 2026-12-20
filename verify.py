"""Check the distributed summaries without access to any patient records."""
import csv
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

if not __debug__:
    raise SystemExit("Run without -O so the scientific assertions are active.")
root = Path(__file__).resolve().parent
for line in (root / "SHA256SUMS.txt").read_text(encoding="utf-8").splitlines():
    digest, name = line.split("  ", 1)
    if hashlib.sha256((root / name).read_bytes()).hexdigest() != digest:
        raise SystemExit("Release file differs: " + name)
print("Snapshot hashes verified.", flush=True)


def rows(name, folder=None):
    with ((folder or data) / (name + ".csv")).open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def get(table, **criteria):
    match = [r for r in table if all(r[k] == value for k, value in criteria.items())]
    assert len(match) == 1, criteria
    return match[0]


def close(a, b):
    assert math.isclose(float(a), float(b), rel_tol=1e-9, abs_tol=1e-10), (a, b)

subprocess.run([sys.executable, str(root / "verify_results.py")], check=True)
expected = root / "extensions/expected"
data = root / "Artwork/A/data"
for directory in (expected, root / "aggregate"):
    for path in directory.glob("*.csv"):
        if (data / path.name).exists():
            assert rows(path.stem, directory) == rows(path.stem), path.name
assert sum(int(r["n"]) for r in rows("annual")) == 15159
assert sum(int(r["held_n"]) for r in rows("cv_partition_audit")) == 11639
assert len({r["prediction_group"] for r in rows("ranking_development")}) == 52
brier = {r["metric"]: float(r["estimate"]) for r in rows("temporal_performance")}
paired = {r["metric"]: float(r["estimate"]) for r in rows("paired", expected)}
for model in ("KM", "TN_Cox", "Cox", "ML"):
    close(paired[model], brier["Brier_" + model])
close(paired["ML"] - paired["TN_Cox"], paired["GBM_vs_TN"])
age = rows("age")
for period, n in [("OOF", 11639), ("Temporal", 942)]:
    for model in ("Cox", "TN_Cox", "ML"):
        part = [r for r in age if r["period"] == period and r["model"] == model]
        assert len(part) == 3 and sum(int(r["N"]) for r in part) == n
        for r in part:
            close(float(r["mean"]) - float(r["km"]), r["delta"])
            if period == "Temporal":
                b = get(rows("bounds", expected), group=r["gr"], model=model)
                close(float(b["risk_min"]), int(r["deaths"]) / int(r["N"]))
                close(float(b["risk_max"]), (int(r["deaths"]) + int(r["early"])) / int(r["N"]))
                close(float(b["error_min"]), float(r["mean"]) - float(b["risk_max"]))
                close(float(b["error_max"]), float(r["mean"]) - float(b["risk_min"]))
assert round(100 * float(get(age, period="Temporal", gr="75+", model="ML")["delta"]), 1) == 11.1
n = pairs = same = 0
for r in rows("staging"):
    counts = [int(r[s]) for s in ("CIN", "EBV", "GS", "MSI")]
    n += sum(counts)
    pairs += math.comb(sum(counts), 2)
    same += sum(math.comb(c, 2) for c in counts)
check = rows("within_stage", expected)[0]
assert (n, pairs, pairs - same) == (107, int(check["pairs"]), int(check["discord"])) == (107, 601, 418)
assert [int(r["n"]) for r in rows("markers", expected)[:2]] == [27, 80]
print("PASS: selection, scores, age calibration, censoring bounds and TCGA summaries.")
labels = [s.split(chr(96))[1] for s in (root / "outputs/胃癌生存模型_101候选配置清单.md").read_text(encoding="utf-8").splitlines() if s.startswith("| ") and s.split("|")[1].strip().isdigit()]
assert len(set(labels)) == len(labels) == 101
assert all(labels[int(r["id"])-1] == r["configuration"] for r in rows("ranking_development"))
print("PASS: the 101 input labels match the ranking by configuration ID.")
