source("R/benchmark.R")
source("R/metrics.R")
source("R/plots.R")

arguments <- commandArgs(trailingOnly = TRUE)
if (length(arguments) > 1L) {
  stop("Usage: Rscript --vanilla run_benchmark.R [output-directory]")
}
if (!requireNamespace("nnet", quietly = TRUE)) {
  stop("Install the recommended R package nnet.")
}
if (!capabilities("cairo")) {
  stop("This benchmark uses an R build with Cairo PNG support.")
}
output <- if (length(arguments) == 1L) arguments[[1L]] else "results"
dir.create(output, showWarnings = FALSE, recursive = TRUE)
if (!dir.exists(output)) {
  stop("Could not create the output directory.")
}

dataset <- load_synthetic_diabetes()
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(3801L)
test_rows <- stratified_test_rows(dataset$outcome)
train_outcome <- dataset$outcome[-test_rows]
test_outcome <- dataset$outcome[test_rows]
set.seed(3802L)
folds <- stratified_folds(train_outcome)

# The primary comparison leaves out measurements from a glucose tolerance test.
feature_sets <- list(
  without_tolerance_test = setdiff(diabetes_predictors, c("glucose", "insulin")),
  all_predictors = diabetes_predictors
)
comparisons <- lapply(feature_sets, function(features) {
  compare_models(dataset$predictors[, features, drop = FALSE], dataset$outcome, test_rows, folds)
})

tables <- c(
  "test-metrics.csv" = "metrics", "training-cv.csv" = "tuning",
  "calibration.csv" = "calibration", "paired-bootstrap.csv" = "bootstrap"
)
for (file in names(tables)) {
  table <- do.call(rbind, lapply(names(comparisons), function(feature_set) {
    cbind(feature_set = feature_set, comparisons[[feature_set]][[tables[[file]]]])
  }))
  utils::write.csv(table, file.path(output, file), row.names = FALSE)
}

# Compare feature sets within each model on the same held-out labels.
set.seed(3805L)
feature_effects <- feature_intervals(test_outcome, comparisons)
utils::write.csv(feature_effects, file.path(output, "paired-features.csv"), row.names = FALSE)

split_summary <- data.frame(
  partition = c("train", "test"),
  rows = c(length(train_outcome), length(test_outcome)),
  positives = c(sum(train_outcome), sum(test_outcome)),
  prevalence = c(mean(train_outcome), mean(test_outcome))
)
utils::write.csv(split_summary, file.path(output, "split-summary.csv"), row.names = FALSE)
dataset_summary <- data.frame(
  source_rows = length(dataset$outcome) + dataset$duplicate_rows,
  exact_duplicate_rows_removed = dataset$duplicate_rows,
  benchmark_rows = length(dataset$outcome)
)
utils::write.csv(dataset_summary, file.path(output, "dataset-summary.csv"), row.names = FALSE)
writeLines(c(
  R.version.string,
  sprintf("nnet %s", utils::packageVersion("nnet")),
  sprintf("mlbench %s", utils::packageVersion("mlbench"))
), file.path(output, "runtime.txt"))

plot_feature_differences(file.path(output, "paired-features.png"), feature_effects)
primary <- comparisons$without_tolerance_test
plot_evaluation(
  file.path(output, "holdout-evaluation.png"), test_outcome, primary$scores, primary$calibration
)
cat(sprintf(
  "Compared three models on %d held-out synthetic rows. Results written to %s.\n",
  length(test_outcome), output
))
print(primary$metrics[c("model", "average_precision", "roc_auc", "log_loss", "brier")], row.names = FALSE)
