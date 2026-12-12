# Diabetes classification in R

Does a shallow neural network improve on logistic regression in a synthetic diabetes benchmark? On 154 held-out rows, the two models had similar discrimination and log loss. Giving both models two measurements from a glucose tolerance test improved average precision, with little difference between the models.

*Fall 2025 team coursework, November 11 to December 4, 2025.*

![Two panels comparing logistic regression and a neural network on held-out synthetic data. The precision-recall curves overlap across most of the recall range. A calibration plot shows observed positive fractions against mean model scores.](results/holdout-evaluation.png)

Larger points mark calibration bins with more test rows. The diagonal shows ideal calibration, and the horizontal reference line in the precision-recall panel shows test-set prevalence.

## Held-out results

The primary benchmark excludes plasma glucose and two-hour insulin, which are measurements from a glucose tolerance test. It contains 56 positive and 98 negative synthetic test labels.

| Model | Average precision | ROC AUC | Log loss ↓ | Brier score ↓ |
| --- | ---: | ---: | ---: | ---: |
| Training prevalence | 0.364 | 0.500 | 0.655 | 0.231 |
| Logistic regression | 0.617 | 0.750 | 0.569 | 0.194 |
| Neural network | 0.611 | 0.749 | 0.571 | 0.197 |

The paired neural network minus logistic difference in average precision was **−0.006** (95% bootstrap interval **−0.089 to +0.085**). At the illustrative 0.5 cutoff, the network detected 38 of 56 positive labels and called 35 negatives positive. Logistic regression detected 19 and called 13 negatives positive.

### What changed when we added glucose and insulin?

On the same 154 test rows, average precision rose to **0.755** for logistic regression and **0.756** for the network. The network’s estimated gain was slightly larger, but its 95% interval reached just below zero. Both models had lower log loss with the extra inputs.

![Average precision changed by +0.138 for logistic regression and +0.145 for the neural network. The respective 95% intervals are 0.017 to 0.252 and −0.002 to 0.263. Log loss fell by 0.089 and 0.091, respectively.](results/paired-features.png)

Each difference subtracts the reduced model’s score from the score using all inputs. The network was tuned separately for each feature set, so this comparison includes any change in the selected configuration. The synthetic data do not establish when those measurements would be available before a diagnosis.

[Full metrics](results/test-metrics.csv) · [Model differences](results/paired-bootstrap.csv) · [Feature differences](results/paired-features.csv) · [Calibration bins](results/calibration.csv)

## Run

Use R with Cairo PNG support, the recommended `nnet` package, and `mlbench` 2.1-11 or later. The checked-in tables were generated with R 4.6.1, `nnet` 7.3-20, and `mlbench` 2.1-11. [Recorded runtime](results/runtime.txt)

```sh
Rscript --vanilla -e 'install.packages("mlbench", repos = "https://cloud.r-project.org")'
Rscript --vanilla tests/check_benchmark.R
Rscript --vanilla run_benchmark.R
Rscript --vanilla tests/check_results.R
```

The benchmark regenerates the aggregate tables and figures in `results/`. The final check verifies held-out counts and reconstructs both sets of paired differences from the metrics table. To keep a separate run, pass the same output directory to both commands. [mlbench on CRAN](https://cran.r-project.org/package=mlbench) · [nnet on CRAN](https://cran.r-project.org/package=nnet)

## Evaluation design

1. Remove one exact duplicate. Make a seeded, stratified 80/20 split of the remaining 767 synthetic rows. Both feature sets and all models use the same train and test rows. [Data audit](results/dataset-summary.csv) · [Split counts](results/split-summary.csv)
2. Fit median imputation and z-score scaling within each training fold. Reuse those estimates to transform the validation fold. Use the same transformations for both models in the final comparison and estimate them from the full training partition.
3. Choose hidden-layer size and weight decay by pooled five-fold training-set log loss. For each fit, try three initializations and keep the converged fit with the best training objective. Refit the selected network on the training partition. The logistic model uses the same predictors with main effects. [Tuning grid and selected configurations](results/training-cv.csv)
4. Score the held-out test partition. Average precision weights precision by each increase in recall. Paired percentile intervals use 2,000 class-stratified test resamples and hold the fitted models fixed. Each draw uses the same row indices on both sides of a comparison, whether comparing models within a feature set or feature sets within a model. The intervals reflect test-sample variability under this benchmark.

## Data and scope

This is a 2026 portfolio revision of the Fall 2025 team project *Enhancing Diabetes Prediction Accuracy*. This revision uses code written for the public release and Matthias Templ’s fully synthetic `SynthDiabetes2` data. Its outputs describe the synthetic benchmark and support no inference about clinical performance or real-population risk. [Dataset provenance](DATA_PROVENANCE.md)

## Project timeline

| Date | Milestone |
| --- | --- |
| November 11, 2025 | Date of the original neural-network code file |
| November 20, 2025 | Date of the neural-network report |
| December 4, 2025 | Date of the final team report |
| November 26, 2026 | Published the independent R benchmark and synthetic-data results |
