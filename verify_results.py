"""Verify aggregate files and headline estimates without patient-level data."""
import csv
import json
from math import isclose
from pathlib import Path

root = Path(__file__).resolve().parent / "aggregate"

def records(name, key):
    with (root / name).open(newline="") as file:
        return {row[key]: row for row in csv.DictReader(file)}

def check_metrics(filename, expected_difference):
    values = records(filename, "metric")
    gbm = float(values["Brier_ML"]["estimate"])
    cox = float(values["Brier_Cox"]["estimate"])
    difference = values["Brier_ML_minus_Cox"]
    assert isclose(float(difference["estimate"]), gbm - cox, abs_tol=1e-12)
    assert round(gbm - cox, 4) == expected_difference
    assert float(difference["lower"]) < 0 < float(difference["upper"])

summary = json.loads((root / "summary.json").read_text())
assert (summary["n_dev"], summary["n_validation"], summary["winner"]) == (11639, 942, "GBM")
assert len(records("ranking_development.csv", "id")) == 101
assert summary["pairs"] == 3030 and summary["fit_errors"] == 0
with (root / "candidate_fit_log.csv").open(newline="") as file:
    assert len({(r["split"], r["id"]) for r in csv.DictReader(file)}) == summary["pairs"]
check_metrics("temporal_performance.csv", -0.0011)
check_metrics("tcga_exploratory_metrics.csv", 0.0044)
flow = {item: int(row["count"]) for item, row in records("tcga_flow.csv", "item").items()}
assert (flow["with_outcome"], flow["event_by1095"], flow["early_censor"], flow["at_risk"]) == (107, 38, 60, 10)
assert summary["shap_max_error"] < 1e-8
print("Verified the study counts, candidate log, SHAP reconstruction and paired comparisons.")
