# Supplemental analyses

Run the commands below from this directory. The corresponding primary pipeline is in the parent repository. For the submitted figures use the root-level render_figures.py script.

Only aggregate results are included.

Using R 4.5.1, survival 3.8-3, splines and gbm 2.3.1, run the following after reconstructing the original working data and locked fits with authorized access.

    Rscript A.R /path/to/work results
    Rscript FigS2.R results

Required local inputs
- seer_model_data/development.csv and seer_model_data/temporal_2020.csv with age, sex (Female or Male), T (T1 to T4), N (N0 to N3), os in days and event (1 for death). The temporal file also requires a unique row_key.
- formal/locked_model_restricted.rds with the original winner, horizon and fitted risk functions including ML, Cox and TN_Cox.
- external/tcga_matched_restricted.csv with 107 selected cases, id matching PATIENT_ID and the six variables above.
- external/tcga_pub_data_clinical_patient.txt and external/tcga_pub_data_clinical_sample.txt from cBioPortal stad_tcga_pub, using PATIENT_ID, LAUREN_CLASS, MOLECULAR_SUBTYPE and RHOA_MUTATION.

Seed 20261216. A.R checks three locked Brier scores, recomputes censoring weights per patient bootstrap sample (2,000 draws) and summarizes risk gaps. The extra paired comparison is GBM minus T/N Cox. It also reports case mix, exact histology associations, within-stage pair counts and mutation annotations. Missing-histology scenarios are printed to standard output. Pairs are correlated. The molecular analysis does not assess incremental predictive performance. Preserve original row order for exact resampling results.

## Age calibration (Table S12)
Run Rscript ages.R /path/to/work results in an approved environment. Development additionally requires seer_model_data/nested_folds.csv and formal/outer1.rds through outer5.rds. The script checks held-out identities, fold selection and original Brier estimates. It never refits the models. The age analyses condition on predictions and do not propagate fitting variance. Compare results with expected/age.csv. The four-model period comparison uses the original aggregate summary and temporal performance files.

## Assessment of early censoring
Run Rscript bounds.R /path/to/work results using the same restricted temporal inputs as ages.R. Compare bounds.csv and loss.csv to expected/. No model refitting. The ranges bound finite-sample complete binary outcomes and are NOT resampling intervals. ML is the selected GBM and Cox uses all four variables. Only the overall loss bounds are discussed. All age bands are included for transparency.
Run Rscript FigS3.R expected to render the age calibration plot using aggregate estimates only. Replace expected with results to use a new run of ages.R.

## Molecular overlap (Table S14)
Run Rscript biology.R /path/to/work results with the same inputs as A.R. The TCGA sample file also needs MSI_STATUS, MLH1_SILENCING, TMB_NONSYNONYMOUS and ESTIMATED_LEUKOCYTE_PERCENTAGE. Compare markers.csv and overlap.csv to expected/. ML is the locked boosting model. In overlap.csv a cut of 1 removes the risk constraint while retaining identical T and N. The two count columns are unique cases with at least one eligible counterpart, not pair counts. TMB quantiles use the supplied nonsynonymous values. Leukocyte estimates retain the original scale. There is no survival fitting by subtype.
