# Three-year mortality prediction from diagnosis in resected gastric adenocarcinoma: SEER temporal validation and exploratory TCGA evaluation

**Hao Zhang and Tao Li** · Research software · Manuscript snapshot V3.3

We evaluated three-year all-cause mortality from diagnosis among people with recorded gastrectomy. The SEER development cohort included 11,639 patients from 2010–2019. The 2020 temporal cohort included 942. The separate TCGA-STAD assessment included 107 cases, with only 10 at risk immediately before day 1,095.

In temporal validation, the Brier score was 0.1938 for gradient boosting and 0.1949 for four-variable Cox. The paired difference was −0.0011 (95% CI −0.0027 to 0.0007). Both models overpredicted average mortality at age 75 or older. These findings do not establish clinical superiority. Surgery was an inclusion criterion and follow-up began at diagnosis.

![Prediction contributions and age-specific calibration in the 2020 cohort](figures/Fig3.svg)

[All six figures](figures/README.md) · [Full analysis](docs/REPRODUCTION.md) · [Data access](DATA_ACCESS.md) · [Provenance](PROVENANCE.md)

## Check the supplied numerical results

Run in the repository root with Python 3.9 or later. This step uses only the standard library and requires no registry access.

```sh
python3 verify.py
```

The checks compare the legacy fit log with the reported counts, reconcile paired losses and age-specific error bounds, and reconstruct TCGA within-stage pair totals. The checks validate the archived summary files. Re-estimating models or confidence intervals requires authorized inputs.

## Render three main and three supplementary figures

Use Python 3.12 and the [tested versions](requirements.txt) in a separate environment.

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
python render_figures.py
```

On macOS the renderer looks in /System/Library/Fonts/Supplemental. Elsewhere set `FIG_FONTS` to a directory containing licensed copies of `Arial.ttf` and `Arial Bold.ttf`. Fonts are not distributed. On Windows use the Python executable in .venv/Scripts. The renderer writes editable SVG, PDF and JPEG previews to build/figures/. It compares SVG output with the six reference files. Font versions can affect rendering.

## Analysis map

| Component | Implementation | Selected summaries |
|---|---|---|
| SEER projection, eligibility and folds | work/prepare_seer_export.py, work/audit_expanded_years.py, work/prepare_folds.R | docs/seer_export_header.csv and aggregate/cv_partition_audit.csv |
| 101 candidate configurations and locked evaluation | work/formal/run.R and finish.R | aggregate/summary.json, ranking_development.csv and temporal_performance.csv |
| TCGA-STAD screen and evaluation | work/external/ | aggregate/tcga_flow.csv and tcga_exploratory_metrics.csv |
| Individual risk gaps and within-stage comparisons | extensions/A.R | extensions/expected/paired.csv, quantiles.csv and staging.csv |
| Age calibration and censoring bounds | extensions/ages.R and bounds.R | extensions/expected/age.csv, bounds.csv and loss.csv |
| Molecular overlap | extensions/biology.R | extensions/expected/markers.csv and overlap.csv |
| Prediction density grids | Artwork/aggregate.R | Artwork/A/data/contributions.csv and density.csv |
| V3.3 graphics | Artwork/draw.py | Artwork/A/data/ |

The [restricted workflow](docs/REPRODUCTION.md) is separate from the public check. It requires R and independently obtained data. Frozen figure labels include study-specific numerical constants. If changing inputs, review the labels, data snapshots and resampling series before interpreting new figures.

## Citation

Use the authors and software title in [CITATION.cff](CITATION.cff) and the exact tag or commit you used. This snapshot carries no claim of article publication or acceptance.
