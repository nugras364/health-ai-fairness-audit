# Refactoring Guide: Notebook → Production Code

## Question 1: Rewrite notebooks into 5 files under `src/`?

**YES, exactly this. Here's the breakdown:**

### Current State (Notebooks):
```
June/01_eda_icu.ipynb          ← All EDA logic in 30+ cells (Phases 1-6)
June/02_modeling_icu.ipynb     ← All model training in 15+ cells (Phases 1-8)
June/03_shap_audit.ipynb       ← All fairness audit in 12+ cells (Phases 1-6)
```

### Target State (Production Code):
```
src/
├── __init__.py                 ← Make src/ a package
├── data_profiler.py            ← Extract from 01_eda_icu: Phases 1-6
├── stratified_cv.py            ← Extract from 02_modeling_icu: Phases 1-4
├── model_evaluation.py         ← Extract from 02_modeling_icu: Phases 5-7
├── shap_audit.py              ← Extract from 03_shap_audit: Phases 1-5
└── cli.py                      ← Extract orchestration from all 3
```

### Mapping: Notebook Phases → Python Modules

```
01_eda_icu.ipynb:
  Phase 1 (Data Ingestion)        → data_profiler.py: DataProfiler.ingest_data()
  Phase 2 (Validation)            → data_profiler.py: DataProfiler.validate()
  Phase 3 (Leakage Audit)         → data_profiler.py: DataProfiler.audit_leakage()
  Phase 4 (Demographics)          → data_profiler.py: DataProfiler.extract_demographics()
  Phase 5 (Missingness Audit)     → data_profiler.py: DataProfiler.handle_missingness()
  Phase 6 (Feature Selection)     → data_profiler.py: DataProfiler.select_clinical_features()

02_modeling_icu.ipynb:
  Phase 1 (Load Data)             → stratified_cv.py: StratifiedTrainer.__init__()
  Phase 2 (Pipeline Definition)   → model_evaluation.py: build_models()
  Phase 3 (Fold Stratification)   → stratified_cv.py: StratifiedTrainer.validate_stratification()
  Phase 4 (CV Loop)               → stratified_cv.py: StratifiedTrainer.train()
  Phase 5 (Fairness Analysis)     → model_evaluation.py: FairnessEvaluator.compute_disparities()
  Phase 6 (Calibration)           → model_evaluation.py: FairnessEvaluator.plot_calibration()
  Phase 7 (Summary)               → model_evaluation.py: FairnessEvaluator.summary()
  Phase 8 (Serialization)         → stratified_cv.py: StratifiedTrainer.save_artifacts()

03_shap_audit.ipynb:
  Phase 1 (TreeSHAP)              → shap_audit.py: TreeSHAPAuditor.compute_shap()
  Phase 2 (RBO Analysis)          → shap_audit.py: TreeSHAPAuditor.compute_rbo()
  Phase 3 (KL Divergence)         → shap_audit.py: TreeSHAPAuditor.compute_kl_divergence()
  Phase 4 (Visualization)         → shap_audit.py: TreeSHAPAuditor.plot_shap_summary()
  Phase 5 (Summary)               → shap_audit.py: TreeSHAPAuditor.fairness_report()
```

---

## Question 2: What are "wrapper files"?

**Wrapper = A thin interface that orchestrates the modules above.**

Not every module function should be called directly in `__main__`. Instead:
- Create `cli.py` that glues modules together
- Makes modules reusable (can import into other code)
- Makes pipeline reproducible (single entry point)

### Example: Wrapper vs. Direct Use

**BAD (Tight Coupling):**
```python
# Some script.py
from src.data_profiler import DataProfiler
from src.stratified_cv import StratifiedTrainer
from src.model_evaluation import FairnessEvaluator
from src.shap_audit import TreeSHAPAuditor

# ... manually call 20+ functions with hardcoded paths
profiler = DataProfiler()
df = profiler.ingest_data('training_v2.csv')  # Where? How do I know?
df = profiler.audit_leakage(df)
df = profiler.handle_missingness(df)
# ... 50 more lines of manual orchestration
```

**GOOD (Wrapper Orchestration):**
```python
# src/cli.py
import click

@click.command()
@click.argument('data_path', type=click.Path(exists=True))
@click.option('--output-dir', default='outputs', help='Output directory')
@click.option('--seed', default=42, help='Random seed')
def run_full_pipeline(data_path, output_dir, seed):
    """Run complete FAST-ICU pipeline: profile → train → audit."""
    from src.data_profiler import DataProfiler
    from src.stratified_cv import StratifiedTrainer
    from src.shap_audit import TreeSHAPAuditor
    
    # Phase 1: Profile
    profiler = DataProfiler(output_dir=output_dir, random_state=seed)
    df = profiler.run()  # Returns: df_clean, demo_df, y_target
    
    # Phase 2: Train
    trainer = StratifiedTrainer(output_dir=output_dir, random_state=seed)
    trainer.run(df_clean, demo_df, y_target)
    
    # Phase 3: Audit
    auditor = TreeSHAPAuditor(output_dir=output_dir)
    auditor.run()
    
    click.echo("✓ Pipeline complete")

if __name__ == '__main__':
    run_full_pipeline()
```

**Usage:**
```bash
python -m src.cli /path/to/training_v2.csv --output-dir outputs
```

The `.run()` methods encapsulate all the tedious Phase 1, 2, 3... logic.

---

## Question 3: API Tests — What test cases for our repo?

### Current Notebook Testing (BAD):
- Run notebook, eyeball the outputs
- If it doesn't crash, assume it's correct
- "Did the data shape change as expected?" Unclear

### Unit Tests (GOOD):
- Test each class method independently
- Verify **invariants** (things that must always be true)
- Catch bugs before they propagate downstream

### Test Case Examples for YOUR Repository

#### Test Set 1: `test_data_profiler.py`

**Test Case 1.1: Leakage Audit Removes All Proxies**
```python
def test_audit_leakage_removes_patient_id():
    """Verify patient_id is removed (data leakage prevention)."""
    profiler = DataProfiler()
    
    # Input: DataFrame with patient_id
    df = pd.DataFrame({
        'patient_id': [1, 2, 3],  # ← Must be removed
        'age': [45, 50, 55],
        'target': [0, 1, 0]
    })
    
    # Action: Audit leakage
    df_clean = profiler.audit_leakage(df)
    
    # Assertion: patient_id is gone
    assert 'patient_id' not in df_clean.columns
    assert 'age' in df_clean.columns  # But age stays
    assert len(df_clean) == 3  # Rows unchanged
```

**Test Case 1.2: Missingness Removal Respects Threshold**
```python
def test_handle_missingness_removes_high_miss_columns():
    """Verify columns with >30% missingness are removed."""
    profiler = DataProfiler()
    
    # Input: DataFrame with one high-missingness column
    df = pd.DataFrame({
        'feature_1': [1.0, 2.0, np.nan, np.nan, np.nan],  # 60% missing
        'feature_2': [1.0, 2.0, 3.0, np.nan, 5.0],        # 20% missing
        'target': [0, 1, 0, 1, 0]
    })
    
    # Action: Apply threshold=0.30
    df_clean = profiler.handle_missingness(df, threshold=0.30)
    
    # Assertion: feature_1 removed, feature_2 kept
    assert 'feature_1' not in df_clean.columns
    assert 'feature_2' in df_clean.columns
    assert 'target' in df_clean.columns
```

**Test Case 1.3: Demographics Extraction Creates Correct Categories**
```python
def test_extract_demographics_creates_age_groups():
    """Verify age binning produces Adult, Middle_Aged, Geriatric."""
    profiler = DataProfiler()
    
    # Input: Different ages
    df = pd.DataFrame({
        'age': [25, 50, 70],  # Adult, Middle_Aged, Geriatric
        'gender': ['M', 'F', 'M'],
        'ethnicity': ['A', 'B', 'C']
    })
    
    # Action: Extract demographics
    demo_df = profiler.extract_demographics(df)
    
    # Assertion: Correct age group assignment
    assert demo_df.loc[0, 'age_group'] == 'Adult'
    assert demo_df.loc[1, 'age_group'] == 'Middle_Aged'
    assert demo_df.loc[2, 'age_group'] == 'Geriatric'
    
    # Assertion: Demographics separated from features
    assert set(demo_df.columns) == {'gender', 'ethnicity', 'age_group'}
```

---

#### Test Set 2: `test_stratified_cv.py`

**Test Case 2.1: Stratified Fold Maintains Demographic Distribution**
```python
def test_stratification_drift_within_tolerance():
    """Verify max demographic drift across folds < 0.008."""
    
    # Input: Synthetic stratified data
    X = pd.DataFrame({
        'feature_1': np.random.randn(1000),
        'feature_2': np.random.randn(1000)
    })
    y = np.random.choice([0, 1], 1000, p=[0.91, 0.09])
    demo_df = pd.DataFrame({
        'gender': np.random.choice(['M', 'F'], 1000),
        'age_group': np.random.choice(['Adult', 'Middle_Aged', 'Geriatric'], 1000)
    })
    
    # Action: Create stratified trainer
    trainer = StratifiedTrainer()
    
    # Assertion: Fold stratification validation passes
    drift = trainer.validate_stratification(X, y, demo_df)
    
    assert drift['max_drift'] < 0.008, f"Drift exceeded: {drift['max_drift']}"
    assert all(v < 0.01 for v in drift['gender_drift'].values())
```

**Test Case 2.2: Pipeline Fit/Transform Boundary Preserved**
```python
def test_preprocessing_boundary_no_leakage():
    """Verify test fold statistics don't influence training."""
    
    X_train = pd.DataFrame({
        'feature_1': [1.0, 2.0, 3.0],
        'feature_2': [10.0, 20.0, 30.0]
    })
    X_test = pd.DataFrame({
        'feature_1': [1.5, 2.5, 3.5],
        'feature_2': [15.0, 25.0, 35.0]
    })
    
    # Action: Create preprocessor on train only
    trainer = StratifiedTrainer()
    preprocessor = trainer.build_preprocessor()
    preprocessor.fit(X_train)  # Fit on TRAIN only
    
    # Get train statistics
    train_means = preprocessor.named_transformers_['num']['scaler'].mean_
    
    # Transform test
    X_test_scaled = preprocessor.transform(X_test)
    
    # Assertion: Test mean != test's own mean (uses train stats)
    test_mean_raw = X_test['feature_1'].mean()
    test_mean_scaled = X_test_scaled[:, 0].mean()
    
    # Test mean is shifted by train's mean, not test's
    assert abs((test_mean_scaled + train_means[0]) - test_mean_raw) < 0.1
```

---

#### Test Set 3: `test_model_evaluation.py`

**Test Case 3.1: Subgroup Disparities Computed for Valid Subgroups**
```python
def test_compute_disparities_computes_only_valid_subgroups():
    """Verify disparity computation skips groups with <30 samples."""
    
    # Setup: Create mock predictions
    y_true = np.array([0, 1, 0, 1, 0] * 20)  # 100 samples
    y_probs = np.array([0.1, 0.9, 0.2, 0.8, 0.3] * 20)
    
    # Group assignments
    demo_df = pd.DataFrame({
        'gender': ['M'] * 80 + ['F'] * 20,  # F has only 20 samples (too few)
    })
    
    # Action: Compute disparities
    evaluator = FairnessEvaluator()
    disparities = evaluator.compute_disparities(
        y_true, y_probs, demo_df, axis='gender', min_samples=30
    )
    
    # Assertion: Only 'M' included (n=80 >= 30), 'F' excluded (n=20 < 30)
    assert 'M' in disparities
    assert 'F' not in disparities
```

**Test Case 3.2: Calibration Curve Produces Valid Probabilities**
```python
def test_calibration_curve_outputs_in_unit_interval():
    """Verify calibration curve outputs stay in [0, 1]."""
    
    y_true = np.array([0, 1, 0, 1, 0, 1] * 50)
    y_probs = np.random.uniform(0, 1, 300)
    
    # Action: Compute calibration
    evaluator = FairnessEvaluator()
    prob_true, prob_pred = evaluator.compute_calibration_curve(y_true, y_probs)
    
    # Assertion: All probabilities in [0, 1]
    assert np.all(prob_true >= 0) and np.all(prob_true <= 1)
    assert np.all(prob_pred >= 0) and np.all(prob_pred <= 1)
```

---

#### Test Set 4: `test_shap_audit.py`

**Test Case 4.1: RBO Computation Handles Identical Rankings**
```python
def test_compute_rbo_identical_lists_returns_one():
    """Verify RBO(['a','b','c'], ['a','b','c']) = 1.0."""
    
    auditor = TreeSHAPAuditor()
    
    # Action: Compute RBO for identical lists
    rbo = auditor.compute_rbo(['a', 'b', 'c'], ['a', 'b', 'c'], p=0.98)
    
    # Assertion: RBO = 1.0 (perfect overlap)
    assert abs(rbo - 1.0) < 1e-6
```

**Test Case 4.2: RBO Computation Handles Disjoint Rankings**
```python
def test_compute_rbo_disjoint_lists_returns_near_zero():
    """Verify RBO(['a','b','c'], ['x','y','z']) ≈ 0.0."""
    
    auditor = TreeSHAPAuditor()
    
    # Action: Compute RBO for completely disjoint lists
    rbo = auditor.compute_rbo(['a', 'b', 'c'], ['x', 'y', 'z'], p=0.98)
    
    # Assertion: RBO ≈ 0.0 (no overlap)
    assert rbo < 0.05
```

**Test Case 4.3: KL Divergence Handles Small Samples Gracefully**
```python
def test_kl_divergence_handles_small_samples():
    """Verify KL divergence returns NaN for n < 10, not crashes."""
    
    auditor = TreeSHAPAuditor()
    
    # Input: Two very small SHAP distributions
    shap_a = np.array([0.1, 0.2, 0.3])  # 3 samples (< 10)
    shap_b = np.array([0.15, 0.25])     # 2 samples (< 10)
    
    # Action: Compute KL divergence
    kl = auditor.estimate_kl_divergence(shap_a, shap_b)
    
    # Assertion: Returns NaN (not crash, not infinity)
    assert np.isnan(kl)
```

---

## Question 4: Add Git Structure First or After?

### Answer: **Git structure FIRST (before any refactoring)**

**Why?**
1. `git` tracks your refactoring progress
2. If you mess up, revert is easy
3. Reviewers see you understand version control

### Step-by-Step Order:

```
1. ADD .gitignore (5 min)              ← FIRST
   └── Prevents outputs/ from cluttering history

2. CREATE src/__init__.py (1 min)      ← SECOND
   └── Makes src/ importable as package

3. REFACTOR notebooks → src/*.py (2-3h) ← THIRD
   └── Commit after each module

4. ADD tests/ (1h)                    ← FOURTH
   └── Write tests as you refactor

5. ADD docs/ (1-2h)                   ← FIFTH
   └── Add technical documentation
```

### Recommended Git Commits:

```bash
# Commit 1: Git hygiene
git add .gitignore src/__init__.py
git commit -m "chore: add .gitignore and make src/ a Python package"

# Commit 2: Data profiler module
git add src/data_profiler.py
git commit -m "refactor: extract data profiling from 01_eda_icu.ipynb"

# Commit 3: Model training modules
git add src/stratified_cv.py src/model_evaluation.py
git commit -m "refactor: extract model training/eval from 02_modeling_icu.ipynb"

# Commit 4: SHAP audit module
git add src/shap_audit.py
git commit -m "refactor: extract fairness audit from 03_shap_audit.ipynb"

# Commit 5: CLI wrapper
git add src/cli.py
git commit -m "feat: add CLI for pipeline orchestration"

# Commit 6: Tests
git add tests/
git commit -m "test: add unit tests for all src modules"

# Commit 7: Documentation
git add docs/
git commit -m "docs: add technical deep dive and API reference"
```

Each commit is clean, focused, and traceable.

---

## TL;DR Action Plan

| Order | Task | Time | File(s) |
|-------|------|------|---------|
| 1 | Add `.gitignore` | 5 min | `.gitignore` |
| 2 | Initialize package | 1 min | `src/__init__.py` |
| 3 | Extract data profiling | 45 min | `src/data_profiler.py` + `tests/test_data_profiler.py` |
| 4 | Extract training/eval | 60 min | `src/stratified_cv.py`, `src/model_evaluation.py` + tests |
| 5 | Extract fairness audit | 45 min | `src/shap_audit.py` + tests |
| 6 | Add CLI wrapper | 30 min | `src/cli.py` |
| 7 | Add technical docs | 90 min | `docs/` (3 markdown files) |
| **TOTAL** | **Full refactor** | **~4.5 hours** | **15 files** |

**Next step:** Should I start creating the actual code files (`.gitignore` first)?
