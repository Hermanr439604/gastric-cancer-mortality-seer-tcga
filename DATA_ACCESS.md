# Data access and handling

The SEER 17 Registries research data (November 2025 submission) are available through [NCI access procedures](https://seer.cancer.gov/data/access.html). Follow the [applicable data agreement](https://seer.cancer.gov/data/agreements.html) and institutional requirements.

This distribution contains code, metadata, aggregate statistical outputs and figure sources. Original exports, individual records and model objects are excluded. The rows of aggregate/synthetic_prediction_checks.csv are artificial profiles from expand.grid in work/formal/finish.R, not cohort records. The TCGA assessment also requires independent pathology review. Keep reports, adjudications, fitted models, individual predictions and SHAP values private. SEER and TCGA are separate cohorts. Molecular annotations cannot explain a particular SEER prediction.

Run analyses involving individual records in a separate authorized environment. Keep inputs outside version control. Never upload a working directory, console dumps, private case reviews, internal cells, credentials or model objects to GitHub. Review all newly derived tables jointly with earlier releases before sharing. The ignore list is a convenience for a clean snapshot and cannot protect files already tracked by Git.

No new software licence is granted by this packaging step. Third-party data, software and fonts retain their respective terms.
