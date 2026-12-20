# Reproduction

Run from the repository root. Use Python 3 and R. Consult the study package versions in software_versions.txt. The R packages required for a complete run are survival, glmnet, randomForestSRC, gbm, CoxBoost, plsRcox, superpc, survivalsvm, ggplot2, patchwork, jsonlite, digest, readxl, ragg and scales. A Cairo-enabled R installation is needed for vector plots. Scripts accept an optional project R library in work/r-library/. Parallel or library differences can affect stochastic model fits.

## SEER

Obtain the SEER Research Data, 17 Registries, November 2025 submission (2000–2023) through the National Cancer Institute. Export a case listing as CSV with the SEER*Stat fields in seer_export_header.csv, preserving the registry labels and numeric Primary Site codes (160–169). An export restricted to cases in the stomach already suffices if it retains all stomach records in the requested years and all required columns. The original work began with a digestive-organ export. Inputs stay local.

```sh
umask 077
python3 work/prepare_seer_export.py /path/to/your/local_export.csv
python3 work/audit_expanded_years.py
python3 work/audit_expanded_years.py --prepare
Rscript work/prepare_folds.R
for fold in 1 2 3 4 5; do Rscript work/formal/run.R "$fold" || exit 1; done
Rscript work/formal/finish.R
Rscript work/formal/table1.R
python3 work/formal/audit_complete_cases.py
Rscript work/formal/audit_cox_assumption.R
Rscript work/plot_seer_figure1.R
Rscript work/formal/figures.R
```

The first audit writes candidate counts and follow-up summaries. The second prepares development and validation inputs. The five outer-fold runs are independent and can take substantial time. The final analysis saves the locked model before evaluating the temporal holdout. The main analysis compares four models at 1,095 days. The sensitivity script fits an additional fixed-horizon logistic model as a post hoc check. Figure 3 shows aggregated SHAP magnitudes and quantiles. The CSV files in aggregate/ are study outputs. New runs write technical results and private intermediates under work/.

## TCGA-STAD

Download and save these sources locally.

| Destination | Source |
|---|---|
| work/external/TCGA_Reports.csv | [TCGA-Reports archive](https://github.com/tatonetti-lab/tcga-path-reports/blob/main/TCGA_Reports.csv.zip) |
| work/tcga_stad_cbio_full.tsv | [cBioPortal PanCancer STAD patient table](https://github.com/cBioPortal/datahub/blob/master/public/stad_tcga_pan_can_atlas_2018/data_clinical_patient.txt) |
| work/external/tcga_pub_data_clinical_patient.txt | [cBioPortal original STAD patient table](https://github.com/cBioPortal/datahub/blob/master/public/stad_tcga_pub/data_clinical_patient.txt) |
| work/tcga_cdr.xlsx | [GDC Pan-Cancer Clinical Data Resource](https://gdc.cancer.gov/about-data/publications/PanCan-Clinical-2018) |

The screen checks the pathology CSV SHA-256 recorded in aggregate/complete_report_integrity.json. Use the case identifier across the TCGA sources only. The 295-case staging table is the eligibility base. Select M0 and FUNDUS_BODY or ANTRUM. Screen report text and review the context for an explicit gastrectomy procedure or specimen. Generic gastric resection with unspecified extent, historical mentions alone, biopsy alone, uncertain wording and unspecified excision are insufficient. Save a local TSV, work/external/complete_verified_procedures_private.tsv, with `id` and `evidence_grade` columns and the value `direct wording` for qualifying cases. The published counts were 212 after site/M0 filtering, 168 with reports, 120 shortlisted, 116 accepted after text review and 107 eligible with staging and follow-up. Use TCGA-CDR diagnosis-based OS and time. Single-reviewer decisions must be reconstructed from the source reports to rerun from the beginning.

```sh
python3 work/external/audit_complete_tcga.py
# Adjudicate the shortlisted cases locally before building the cohort.
Rscript work/external/build_tcga_cohort.R
Rscript work/external/evaluate_tcga.R
```

The evaluation uses the locally fitted SEER model and writes the aggregate exploratory performance CSV. SEER and TCGA patients are evaluated in separate cohorts. Review the size of the three-year risk set and calibration intervals when interpreting the TCGA estimates.

The public complete-case audit omits detailed cell counts for the excluded groups. The local audit script computes them with the authorised input.

## Historical diagnostic figures and cohort description

These routines reproduce earlier figures. Use the root-level render_figures.py for V3.3. To reconstruct the SEER race and ethnicity distribution after preparing the projected case listing, run the command below with the same authorised full export. The export also needs the field `Race and origin recode (NHW, NHB, NHAIAN, NHAPI, Hispanic)`. Selected cases are matched back to the full local export. The script only writes grouped counts.

```sh
python3 work/summarize_race.py /path/to/your/local_export.csv work/seer_race_ethnicity.csv
```


## Updated analyses for V3.3

Use an isolated, authorized copy of the source tree. Preserve the order of the original exports. In addition to the four sources above, place the [STAD sample file](https://github.com/cBioPortal/datahub/blob/master/public/stad_tcga_pub/data_clinical_sample.txt) at `work/external/tcga_pub_data_clinical_sample.txt`. The legacy candidate list in outputs/ is an input to the original pipeline. Its dated pilot notes describe the design stage. The completed results are in aggregate/.

After the primary SEER run and TCGA adjudication, execute from the root.

```sh
umask 077
mkdir -p local/extension local/densities
Rscript extensions/A.R work local/extension
Rscript extensions/ages.R work local/extension
Rscript extensions/bounds.R work local/extension
Rscript extensions/biology.R work local/extension
Rscript Artwork/aggregate.R work local/densities
```

Ages and bounds can be run with the SEER inputs alone. A.R and biology.R require TCGA inputs. See [extension notes](../extensions/README.md) for exact variables. Compare local results with extensions/expected/ and density grids with Artwork/A/data/. The baseline summary, fold choices and temporal performance in expected/ originate in the primary analysis. Recorded development checks are described in [the historical audit](REPORTING_AUDIT_2026-11-20.md). Do not replace the primary paired intervals with intervals from the separate extension bootstrap.
