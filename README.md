# FAST-ICU: Health AI Fairness Audit — Reproducibility & Audit Transparency

Project Summary
---------------
This repository contains the FAST-ICU fairness audit pipeline developed to investigate two related but distinct scientific questions in clinical predictive modeling:

- Outcome-level mortality disparity: do predicted risk scores and resulting clinical actions produce systematically different mortality outcomes across demographic or clinically defined subgroups?
- Attribution-level algorithmic stability: are the *explanations* and feature attributions produced by the model (here, path-dependent SHAP values) stable across cross-validation folds and robust to sampling perturbations?

Our scientific motivation is to separate differences in downstream outcomes (which reflect both model behavior and context) from instability in the attributions that justify model decisions. Evaluating both is essential for trustworthy, auditable clinical AI.

FAST-ICU Pipeline (high-level)
------------------------------
A compact, audit-friendly pipeline structures data and calculations to enforce zero-leakage and make every step reproducible:

Ingress (data acquisition & validation)  ->  Stratified isolation (fold-cloning, subgroup-preserving CV)  ->  TreeSHAP audit (path-dependent attributions per fold)  ->  Threshold derivation (Youden's J per subgroup & calibration)

Visual (ASCII) overview:

  [Ingress: data/raw/ + data/README.md]
            |
            v
  [Stratified Isolation]
    - fold-cloning ensures every fold is a self-contained unit; no leakage across folds
    - subgroup-preserving splits maintain the class and demographic distributions
            |
            v
  [TreeSHAP Audit]
    - compute path-dependent SHAP attributions per fold
    - store per-sample, per-path attributions for rank-stability analysis
            |
            v
  [Threshold Derivation]
    - derive subgroup-specific operating thresholds (Youden's J)
    - evaluate calibration and density shifts vs held-out data

Reproducibility & Audit Integrity
---------------------------------
We designed the pipeline for verifiable, forensics-ready audits. Key guarantees and mechanisms:

- Zero-leakage via fold-cloning: every CV fold is cloned into an independent directory so that preprocessing, imputation, and feature engineering are executed per-fold and cannot leak information across train/validation/test splits.

- Path-dependent SHAP attributions: we compute TreeSHAP values tied to the model decision path (not only marginal feature contributions) and persist them with full provenance (fold id, seed, model version) so attributions are reproducible and traceable.

- Subgroup-specific calibration thresholds: thresholds are derived per subgroup (Youden’s J by protected attribute and clinically relevant strata) and stored alongside calibration curves and decision-rule artifacts. This enables auditors to reproduce the exact decision rule used in each analysis.

- Deterministic workflows: Make targets and params.yaml control random seeds, CV folds, and model hyperparameters. Running `make all` on a machine with the same environment and data yields the artifacts referenced in the manuscript.

Fairness Audit Methodology
--------------------------
Our audit is structured around three complementary pillars:

1) RBO (Rank Biased Overlap) Rank Stability
- Purpose: quantify how stable feature attribution rankings are across folds and bootstrap resamples.
- Use: compare ranked lists of features (by mean absolute SHAP) between folds; RBO provides a robust measure that discounts tail differences and handles top-weighted importance.

2) KL Divergence Density Audits
- Purpose: detect distributional shifts in model score densities and attribution distributions between subgroups and folds.
- Use: compute KL divergence on binned score/attribution distributions (with smoothing) to flag regions where density shifts could explain performance disparities.

3) Youden’s J - Calibration Thresholding
- Purpose: derive operating points that balance sensitivity and specificity per subgroup while preserving clinical utility.
- Use: compute Youden's J for each subgroup on held-out fold data, report subgroup thresholds, and evaluate whether a single pooled threshold is appropriate or if subgroup-specific thresholds materially reduce outcome disparities.

Repository Hygiene & Structure (recommended)
--------------------------------------------
We separate production-ready code from research artifacts so reviewers can quickly find the "Proof" (production code + exact run commands) while exploring notebooks and exploratory outputs independently.

Suggested top-level layout (annotated):

```
health-ai-fairness-audit/
├── data/                     # Access-controlled: raw/ (not included), processed/ (DVC-tracked or local)
│   ├── raw/                  # Raw clinical files — DO NOT COMMIT patient data
│   └── processed/            # Per-fold clones are created here during `make data`
├── src/                      # Production code: reusable, tested functions and CLI entrypoints
│   ├── cli.py                # Lightweight CLI that drives the pipeline (make all → src entrypoints)
│   ├── data/                 # Deterministic preprocessing and fold-cloning code
│   ├── models/               # Model training, evaluation, and artifact saving (no heavy notebooks)
│   └── audit/                # Audit primitives: SHAP writers, RBO, KL audit tools, thresholding
├── notebooks/                # Research artifacts: exploratory analysis, figure prototyping
├── experiments/              # Reproducible experiment recipes (params, run logs, seed configs)
├── outputs/                  # Locally generated artifacts (models, shap, figures) — NOT IN GIT
├── docs/                     # Audit report, methodology, and reproduction notes (static)
├── params.yaml               # Global configuration for reproducibility (seeds, folds, hyperparams)
├── requirements.txt          # Pinned environment for exact reproducibility
├── Makefile                  # Orchestration (make all, make data, make train, make audit)
└── README.md                 # This file (research + reproducibility guidance)
```

How it fits together: `make data` stages per-fold clones into data/processed/<fold-id>, `make train` calls src.models to train and write models to outputs/models/<fold-id>, and `make audit` runs src.audit to compute SHAP, RBO, KL, and thresholds. Notebooks read outputs/ locally for figure generation; production code in `src/` is the canonical implementation judges should inspect.

Git Hygiene & Immediate Actions
-------------------------------
- The outputs/ folder contains fitted model artifacts and fairness metrics (including fitted_xgb.pkl and evaluation results). These are the research "answer key" and must not be committed to the public repository.

What I changed in this commit:
- Updated README.md to emphasize reproducibility, audit transparency, and the scientific narrative.
- Added a repository-level `.gitignore` entry for `outputs/` so that model artifacts are not accidentally committed.

Please run the following locally to remove the existing outputs/ from the repository history (if outputs/ is already tracked):

```bash
# remove outputs/ from index (keeps local files)
git rm -r --cached outputs/ || true
# commit the removal
git commit -m "Remove outputs/ from git tracking and prevent re-adding via .gitignore"
# push the commit
git push
```

Note: if outputs/ has already been pushed and contains sensitive evaluation keys, consider using BFG Repo-Cleaner or git-filter-repo to purge the files from history and coordinate with the challenge organizers regarding disclosure.

Reproducibility statement (Professional Move)
-------------------------------------------
Trained model artifacts and audit results are reproducible by running `make all`. For the specific artifacts referenced in our manuscript, see the outputs/ directory (locally generated).

Licensing & GOSSIS Dataset Access (Call to Action)
--------------------------------------------------
The GOSSIS dataset used in our experiments is controlled-access and governed by a Data Use Agreement (DUA). We do not publish or include identifiable patient data in this repository.

Recommended compliance statement to include in the paper and README:

"The GOSSIS dataset is available under a controlled-access agreement. Researchers must obtain institutional approval (IRB or equivalent), sign the GOSSIS Data Use Agreement, and follow any data provider requirements prior to accessing patient-level data. This repository contains code and instructions to reproduce our analyses; it does not include the raw GOSSIS patient data. To reproduce our results, request access from the GOSSIS data steward and place the approved files in data/raw/ as described in data/README.md. All processing, analysis, and outputs comply with applicable privacy regulations and our institution's data governance policies."

Next steps I recommend
---------------------
1. Run locally: apply the `.gitignore` change and run `git rm -r --cached outputs/` then commit and push.
2. If outputs/ was pushed, consider history purging tools (BFG/git-filter-repo) and inform the challenge organizers.
3. Add a short data/README.md with exact steps to request GOSSIS access and the expected filenames and formats.
4. Move production-ready code from notebooks into `src/` modules and add small unit tests for core audit primitives (RBO, KL audit, thresholding).

Contact
-------
If you want, I can:
- produce a small data/README.md template for GOSSIS access instructions,
- add unit tests and CI for the audit primitives,
- or create a simple diagram (SVG) for the FAST-ICU pipeline and add it to docs/.

---

(Automated change: README updated to emphasize audit transparency and reproducibility.)
