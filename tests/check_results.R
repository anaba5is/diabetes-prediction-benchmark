# Cross-check the generated tables without assuming platform-specific scores.
args <- commandArgs(trailingOnly = TRUE)
path <- if (length(args)) args[[1L]] else "results"
read_table <- function(name) utils::read.csv(file.path(path, name))
metrics <- read_table("test-metrics.csv")
models <- read_table("paired-bootstrap.csv")
features <- read_table("paired-features.csv")
split <- read_table("split-summary.csv")
holdout <- split[split$partition == "test", ]
stopifnot(nrow(holdout) == 1L, nrow(metrics) == 6L)
stopifnot(all(metrics$tp + metrics$fn == holdout$positives))
stopifnot(all(metrics$tn + metrics$fp == holdout$rows - holdout$positives))

score <- function(features, model, metric) {
  value <- metrics[metrics$feature_set == features & metrics$model == model, metric]
  stopifnot(length(value) == 1L, is.finite(value))
  value
}
check_intervals <- function(table, difference) {
  stopifnot(nrow(table) == 4L, !anyDuplicated(table[1:2]))
  stopifnot(setequal(table$metric, c("average_precision", "log_loss")))
  stopifnot(all(is.finite(as.matrix(table[3:5]))), all(table$lower_95 <= table$upper_95))
  expected <- mapply(difference, table[[1L]], table$metric, USE.NAMES = FALSE)
  stopifnot(isTRUE(all.equal(table[[3L]], expected, tolerance = 1e-10)))
}
check_intervals(models, function(features, metric) {
  score(features, "neural_network", metric) - score(features, "logistic", metric)
})
stopifnot(setequal(features$model, c("logistic", "neural_network")))
check_intervals(features, function(model, metric) {
  score("all_predictors", model, metric) - score("without_tolerance_test", model, metric)
})
for (image in c("holdout-evaluation.png", "paired-features.png")) {
  stopifnot(file.size(file.path(path, image)) > 0L)
}
cat("Held-out counts and paired differences agree across the result tables.\n")
