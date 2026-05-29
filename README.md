# Health AI Fairness Audit

A comprehensive machine learning project for auditing bias and fairness in healthcare AI models.

## Project Description

This project provides an end-to-end pipeline for:
- Training healthcare prediction models
- Auditing models for fairness across demographic groups
- Generating SHAP-based explainability reports
- Visualizing fairness metrics and model performance

## Reproduction Steps

### 1. Environment Setup
```bash
make install
```

### 2. Prepare Data
```bash
make data
```
Downloads and processes raw healthcare datasets into train/test splits.

### 3. Train Models
```bash
make train
```
Trains XGBoost models with hyperparameters from `params.yaml`.

### 4. Audit for Fairness
```bash
make audit
```
Generates fairness metrics and SHAP values for bias analysis.

### 5. Generate Figures
```bash
make figures
```
Creates visualizations for fairness metrics and model performance.

### 6. Complete Pipeline
```bash
make all
```
Runs data preparation → training → auditing → figure generation.

### 7. Clean
```bash
make clean
```
Removes outputs while preserving raw data.

## Project Structure

```
health-ai-fairness-audit/
├── data/
│   ├── raw/                    # Original datasets (excluded from git)
│   └── processed/              # Cleaned and split datasets
├── src/
│   ├── __init__.py
│   ├── data_loader.py          # Data loading and preprocessing
│   ├── model_trainer.py        # Model training pipeline
│   ├── fairness_auditor.py     # Fairness metrics calculation
│   └── visualizer.py           # Plotting and visualization
├── notebooks/
│   ├── 01_data_exploration.ipynb
│   └── 02_fairness_analysis.ipynb
├── outputs/
│   ├── models/                 # Trained model artifacts (excluded from git)
│   ├── shap_values/            # SHAP explanation files
│   └── figures/                # Generated plots and reports
├── params.yaml                 # Hyperparameter configuration
├── Makefile                    # Build automation
├── requirements.txt            # Python dependencies with pinned versions
├── .gitignore                  # Git ignore rules
├── .pre-commit-config.yaml     # Code quality hooks
└── README.md                   # This file
```

## Key Files

- **params.yaml**: Contains all model hyperparameters, feature configurations, and audit settings
- **requirements.txt**: Pinned versions for reproducible environments
- **.gitignore**: Excludes large data/model files and artifacts
- **.pre-commit-config.yaml**: Enforces code quality with black and ruff

## Dependencies

- pandas, numpy: Data manipulation
- scikit-learn: ML utilities and metrics
- xgboost: Gradient boosting models
- shap: Model explainability
- mlflow: Experiment tracking
- matplotlib, seaborn: Visualization
- scipy: Statistical analysis
- dvc: Data version control

## Installation

```bash
pip install -r requirements.txt
pre-commit install
```

## License

MIT
