# Data provenance

The Fall 2025 team project *Enhancing Diabetes Prediction Accuracy* had a final report dated December 4, 2025. This repository is a 2026 portfolio revision with a new implementation, a synthetic dataset, and new results.

The benchmark loads `SynthDiabetes2` from the public R package `mlbench`. Matthias Templ generated the 768-row replacement using sequential synthesis with a random-forest backend. Every value is synthetic. `SynthDiabetes2` represents missing measurements as `NA`. The package maintainers stopped distributing the original participant dataset after learning of consent concerns. [Synthetic dataset documentation](https://cran.r-project.org/web/packages/mlbench/refman/mlbench.html#SynthDiabetes)

| Field | Meaning in the synthetic benchmark | Feature set |
| --- | --- | --- |
| `pregnant` | Number of prior pregnancies | Both |
| `pressure` | Diastolic blood pressure | Both |
| `triceps` | Triceps skinfold thickness | Both |
| `mass` | Body mass index | Both |
| `pedigree` | Diabetes pedigree score | Both |
| `age` | Age in years | Both |
| `glucose` | Plasma glucose from a glucose tolerance test | All predictors only |
| `insulin` | Two-hour serum insulin | All predictors only |
| `diabetes` | Synthetic diabetes-test class, `neg` or `pos` | Target |

The pipeline removes one row that exactly repeats the eight predictors and class of another row. Neither feature set has a repeated predictor vector after this check. The holdout contains 154 of the 767 retained rows. [Deduplication counts](results/dataset-summary.csv) · [Holdout counts](results/split-summary.csv)

CRAN distributes `mlbench` under GPL-2. The package supplies the data at runtime. The repository contains aggregate summaries and a figure. [Upstream package and license](https://cran.r-project.org/package=mlbench)
