# Additional reporting audit

These are additional processing and saved-model checks for the Indian Journal of Surgery manuscript preparation. They do not refit the 101 candidate configurations or replace the original locked results. The existing public reference is commit 0f69c67090b054688089224c056c5da5c0c0e2c0. The referenced commit predates these additional checks; cite the new commit after uploading this update.

The stage mapping audit replays retained case-list eligibility and compares modelling rows with the original inputs. The saved-fold audit checks nested membership and assessment denominators. The metric audit uses the existing locked model to reproduce temporal and exploratory external point estimates within 1e-12. Original paired-bootstrap intervals are retained, not recomputed here.

To run locally with authorised inputs and the original fitted model, place the scripts under work/reporting_audit and create work/ijs_strengthening for their output. Required paths are the original work/stomach_2010_2023.csv, work/seer_model_data, work/formal outer objects and locked_model_restricted.rds, work/external/tcga_matched_restricted.csv, and the original modelling scripts/packages. No patient-level inputs or model objects are included in this update.

python3 work/reporting_audit/audit_mapping.py
Rscript work/reporting_audit/audit_cv.R
Rscript work/reporting_audit/audit_locked_metrics.R

The scripts currently write output under work/ijs_strengthening. The checked public outputs are copied under aggregate. The manuscript/SI and author signature or ethics documents should not be added as part of this code-only update.
